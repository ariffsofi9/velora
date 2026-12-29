import 'widgets_suggestions/discover_recipe_thumbnail.dart'
    show DiscoverRecipePhotoCatalog;
import 'dart:convert';
import 'package:flutter/services.dart';
import '../../models/inventory_item.dart';
import '../../repositories/workspace_saved_recipe_repository.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/theme/app_tokens.dart';

import '../../services/business_insights_service.dart';
import '../../services/secure_ai_service.dart'
    show SecureAiService, SecureAiDailyQuota;

/// Compares the most recent pair of recorded, completed business dates.
({String prior, String latest, int deltaSen})? completedDayRevenueChange(
  Iterable<BusinessJson> daily, {
  required String today,
}) {
  final recorded =
      daily.where((row) {
          final date = row['date'];
          return date is String &&
              date.compareTo(today) < 0 &&
              row['revenueSen'] is int;
        }).toList()
        ..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
  if (recorded.length < 2) return null;
  final latest = recorded[0]['date'] as String;
  final prior = recorded[1]['date'] as String;
  DateTime? calendarDate(String value) {
    final parsed = DateTime.tryParse('${value}T00:00:00Z');
    if (value.length != 10 ||
        parsed == null ||
        !parsed.toIso8601String().startsWith('${value}T')) {
      return null;
    }
    return parsed;
  }

  final latestDay = calendarDate(latest);
  final priorDay = calendarDate(prior);
  if (latestDay == null ||
      priorDay == null ||
      latestDay.difference(priorDay) != const Duration(days: 1)) {
    return null;
  }
  return (
    prior: prior,
    latest: latest,
    deltaSen:
        (recorded[0]['revenueSen'] as int) - (recorded[1]['revenueSen'] as int),
  );
}

enum BusinessInsightsSection { forecast, salesHistory }

class BusinessInsightsPage extends StatefulWidget {
  final BusinessInsightsService service;
  final BusinessSalesCoordinator? coordinator;
  final WorkspaceSavedRecipeRepository? savedRecipes;
  final Stream<List<InventoryItem>>? inventoryItems;
  final BusinessInsightsSection? initialSection;
  final bool mainDestination;
  final SecureAiService? quotaService;

  const BusinessInsightsPage({
    super.key,
    required this.service,
    this.coordinator,
    this.savedRecipes,
    this.inventoryItems,
    this.initialSection,
    this.mainDestination = false,
    this.quotaService,
  });

  @override
  State<BusinessInsightsPage> createState() => _BusinessInsightsPageState();
}

class _BusinessInsightsPageState extends State<BusinessInsightsPage> {
  BusinessJson? _data;
  BusinessJson? _forecastPrior;
  late DateTime _month;
  final _initialSectionKey = GlobalKey();
  bool _positionedSection = false;
  int _selectedSection = 0;
  SecureAiDailyQuota? _quota;
  int _quotaRequest = 0;

  bool _mutationBusy = false;

  Future<List<BusinessJson>> _recordMenuChoices(
    List<BusinessJson> recorded,
  ) async {
    final service = widget.service;
    final revision = service.workspace.authorityRevision;
    final repository = widget.savedRecipes;
    final choices = <BusinessJson>[...recorded];

    service.requireCurrent();

    if (repository == null) return choices;

    final linked = recorded
        .map((entry) => entry['savedRecipeId'])
        .whereType<String>()
        .toSet();

    SessionSavedRecipeCursor? cursor;
    final seen = <String>{};

    // Bounded picker; no unbounded workspace reads.
    for (var page = 0; page < 5; page++) {
      final result = await repository.list(
        mode: 'active',
        limit: 20,
        cursor: cursor,
      );

      service.requireCurrent();

      if (!mounted ||
          !identical(service, widget.service) ||
          !identical(repository, widget.savedRecipes) ||
          revision != service.workspace.authorityRevision) {
        throw const BusinessInsightsFailure('stale-session');
      }

      for (final recipe in result.items) {
        if (recipe.isArchived ||
            linked.contains(recipe.recipeId) ||
            !seen.add(recipe.recipeId)) {
          continue;
        }

        choices.add({
          'menuName': recipe.title,
          'savedRecipeId': recipe.recipeId,
        });
      }

      cursor = result.nextCursor;
      if (cursor == null) break;
    }

    return choices;
  }

  Widget _inventoryName(Object? itemId) {
    final stream = widget.inventoryItems;

    String unavailable() =>
        _label('Ingredient unavailable', 'Bahan tidak tersedia');

    if (stream == null || itemId is! String) {
      return Text(unavailable());
    }

    return StreamBuilder<List<InventoryItem>>(
      stream: stream,
      builder: (context, snapshot) {
        if (!widget.service.workspace.isActive || snapshot.hasError) {
          return Text(unavailable());
        }

        for (final item in snapshot.data ?? const <InventoryItem>[]) {
          if (item.id == itemId) {
            return Text(item.name);
          }
        }

        return Text(unavailable());
      },
    );
  }

  bool get _canRecord =>
      widget.coordinator != null &&
      widget.service.workspace.isActive &&
      !_mutationBusy;

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _executeMutation(
    Future<BusinessJson?> Function() operation,
  ) async {
    if (!_canRecord) return;

    final service = widget.service;
    final revision = service.workspace.authorityRevision;

    setState(() => _mutationBusy = true);

    try {
      service.requireCurrent();

      final receipt = await operation();

      if (!mounted ||
          !identical(service, widget.service) ||
          service.workspace.authorityRevision != revision) {
        return;
      }

      service.requireCurrent();

      _message(
        receipt == null
            ? _label('No pending operation.', 'Tiada operasi tertunda.')
            : _label('Transaction verified.', 'Transaksi disahkan.'),
      );

      setState(_clearRecommendation);
      await _load();
    } on BusinessInsightsFailure catch (error) {
      if (!mounted ||
          !identical(service, widget.service) ||
          !service.workspace.isActive ||
          service.workspace.authorityRevision != revision) {
        return;
      }

      _message(
        error.outcomeUnknown || error.code == 'pending-operation'
            ? _label(
                'Transaction unresolved. Check pending receipt before recording again.',
                'Transaksi belum disahkan. Semak resit tertunda sebelum merekod semula.',
              )
            : _label('Transaction unavailable.', 'Transaksi tidak tersedia.'),
      );
    } catch (_) {
      if (!mounted ||
          !identical(service, widget.service) ||
          !service.workspace.isActive ||
          service.workspace.authorityRevision != revision) {
        return;
      }

      _message(
        _label(
          'Unable to complete the operation.',
          'Operasi tidak dapat diselesaikan.',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _mutationBusy = false);
      }
    }
  }

  Widget _businessReceiptAction() {
    final coordinator = widget.coordinator;
    final service = widget.service;

    if (coordinator == null || !service.workspace.isActive) {
      return const SizedBox.shrink();
    }

    final revision = service.workspace.authorityRevision;

    return FutureBuilder<Object?>(
      future: coordinator.journal.pending(),
      builder: (context, snapshot) {
        if (!identical(service, widget.service) ||
            !identical(coordinator, widget.coordinator) ||
            !service.workspace.isActive ||
            service.workspace.authorityRevision != revision) {
          return const SizedBox.shrink();
        }

        final confirmedEmpty =
            snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError &&
            snapshot.data == null;

        if (confirmedEmpty && !_mutationBusy) {
          return const SizedBox.shrink();
        }

        return TextButton.icon(
          onPressed: _canRecord ? _recoverSale : null,
          icon: const Icon(Icons.receipt_long_outlined),
          label: Text(_label('Check pending receipt', 'Semak resit tertunda')),
        );
      },
    );
  }

  Future<void> _recoverSale() async {
    final coordinator = widget.coordinator;

    if (coordinator == null) return;

    await _executeMutation(coordinator.recoverPending);
  }

  Future<void> _openRecordSale() async {
    final coordinator = widget.coordinator;

    if (!_canRecord || coordinator == null) return;

    final service = widget.service;
    final revision = service.workspace.authorityRevision;

    final sales = _map(_data?['sales']);
    final recordedMenus = _rows(sales?['menus']);
    List<BusinessJson> menus;

    try {
      menus = await _recordMenuChoices(recordedMenus);
    } catch (_) {
      if (!mounted ||
          !identical(service, widget.service) ||
          !service.workspace.isActive ||
          revision != service.workspace.authorityRevision) {
        return;
      }

      _message(
        _label(
          'Saved recipes unavailable. Existing menus remain available.',
          'Resipi disimpan tidak tersedia. Menu sedia ada masih tersedia.',
        ),
      );

      menus = recordedMenus;
    }

    if (!mounted ||
        !identical(service, widget.service) ||
        !service.workspace.isActive ||
        revision != service.workspace.authorityRevision) {
      return;
    }

    final input = await showModalBottomSheet<BusinessJson>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _BusinessRecordSheet(menus: menus),
    );

    if (!mounted ||
        input == null ||
        !identical(service, widget.service) ||
        !identical(coordinator, widget.coordinator) ||
        !service.workspace.isActive ||
        service.workspace.authorityRevision != revision) {
      return;
    }

    await _executeMutation(
      () => coordinator.record(
        menuName: input['menuName'] as String,
        quantity: input['quantity'] as int,
        unitPrice: input['unitPrice'] as String,
        unitCost: input['unitCost'] as String?,
        businessDate: input['businessDate'] as String,
        menuId: input['menuId'] as String?,
        savedRecipeId: input['savedRecipeId'] as String?,
        photoId: input['photoId'] as String?,
      ),
    );
  }

  Future<void> _reverseSale(BusinessJson event) async {
    final coordinator = widget.coordinator;
    final service = widget.service;
    final revision = service.workspace.authorityRevision;

    if (!_canRecord ||
        coordinator == null ||
        !service.workspace.isOwner ||
        event['type'] != 'sale' ||
        event['eventId'] is! String) {
      return;
    }

    final reason = await showDialog<String>(
      context: context,
      builder: (context) =>
          _BusinessReversalDialog(menuName: '${event['menuName'] ?? ''}'),
    );

    if (!mounted ||
        reason == null ||
        !identical(service, widget.service) ||
        !identical(coordinator, widget.coordinator) ||
        !service.workspace.isActive ||
        !service.workspace.isOwner ||
        service.workspace.authorityRevision != revision) {
      return;
    }

    await _executeMutation(
      () => coordinator.correct(
        originalEventId: event['eventId'] as String,
        reason: reason,
      ),
    );
  }

  bool _recommendationBusy = false;
  int _recommendationRequest = 0;
  BusinessJson? _recommendationResult;
  String? _recommendationStatus;

  void _clearRecommendation() {
    _quotaRequest++;
    _quota = null;
    _recommendationRequest++;
    _recommendationBusy = false;
    _recommendationResult = null;
    _recommendationStatus = null;
  }

  Future<void> _requestRecommendation({
    required bool recover,
    bool entryOnly = false,
  }) async {
    final coordinator = widget.coordinator;
    final service = widget.service;
    final workspace = service.workspace;
    if (_recommendationBusy ||
        (!recover && !entryOnly && _quota?.remaining == 0) ||
        coordinator == null ||
        !identical(coordinator.service, service) ||
        !workspace.isOwner ||
        !workspace.isActive) {
      return;
    }
    final locale = _label('en', 'ms');
    final revision = workspace.authorityRevision;
    final request = ++_recommendationRequest;
    bool current() =>
        mounted &&
        request == _recommendationRequest &&
        _label('en', 'ms') == locale &&
        identical(widget.service, service) &&
        identical(widget.coordinator, coordinator) &&
        workspace.isActive &&
        workspace.isOwner &&
        workspace.authorityRevision == revision;
    setState(() {
      _recommendationBusy = true;
      _recommendationStatus = null;
      _recommendationResult = null;
    });
    try {
      var response = await coordinator.businessRecommendation(
        recover: recover,
        entryOnly: entryOnly,
        locale: locale,
        requirePage: () {
          if (!current()) throw const BusinessInsightsFailure('session');
        },
      );
      if (!current()) return;

      if (!recover &&
          response['status'] == 'pending' &&
          response['recovered'] != true) {
        response = await coordinator.businessRecommendation(
          recover: true,
          locale: locale,
          requirePage: () {
            if (!current()) throw const BusinessInsightsFailure('session');
          },
        );
        if (!current()) return;
      }
      setState(() {
        _recommendationStatus = response['status'] as String;
        final result = response['result'];
        _recommendationResult = result == null ? null : businessObject(result);
      });
    } on BusinessInsightsFailure catch (failure) {
      if (!current()) return;
      setState(
        () => _recommendationStatus = failure.code == 'resource-exhausted'
            ? 'quota'
            : failure.outcomeUnknown || failure.code == 'pending-operation'
            ? 'pending'
            : 'failed',
      );
    } catch (_) {
      if (current()) setState(() => _recommendationStatus = 'failed');
    } finally {
      if (mounted && request == _recommendationRequest) {
        try {
          if (widget.mainDestination) await _loadQuota();
        } finally {
          if (mounted && request == _recommendationRequest) {
            setState(() => _recommendationBusy = false);
          }
        }
      }
    }
  }

  Future<void> _loadQuota() async {
    final service = widget.quotaService;
    final workspace = widget.service.workspace;
    final request = ++_quotaRequest;
    if (!workspace.isActive || !workspace.isOwner || service == null) return;
    final revision = workspace.authorityRevision;
    final quota = await service.readDailyQuota(workspace);
    if (mounted &&
        request == _quotaRequest &&
        identical(service, widget.quotaService) &&
        identical(workspace, widget.service.workspace) &&
        workspace.isActive &&
        workspace.isOwner &&
        workspace.authorityRevision == revision) {
      setState(() => _quota = quota);
    }
  }

  Widget _sectionSelector() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final (index, label) in [
          (0, _label('Sales', 'Jualan')),
          (1, _label('Forecast', 'Ramalan')),
          (2, _label('Business AI', 'AI Perniagaan')),
        ])
          ChoiceChip(
            label: Text(label),
            selected: _selectedSection == index,
            onSelected: (_) {
              if (_selectedSection == index) return;
              setState(() => _selectedSection = index);
              if (index == 2) {
                _requestRecommendation(recover: false, entryOnly: true);
              }
            },
          ),
      ],
    ),
  );

  Widget _businessRecommendationSection() {
    final theme = Theme.of(context);
    final paragraph = theme.textTheme.bodyMedium?.copyWith(height: 1.5);
    final evidenceStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final status = _recommendationStatus;
    final stored = _recommendationResult;
    final result =
        stored?['locale'] == null || stored?['locale'] == _label('en', 'ms')
        ? stored
        : null;
    final advice = _map(result?['advice']);
    final period = result == null
        ? null
        : _label(
            "Recorded sales: ${result['month']}-01 to ${result['businessDay']}",
            "Jualan direkodkan: ${result['month']}-01 hingga ${result['businessDay']}",
          );
    return _section(_label('AI business recommendations', 'Cadangan perniagaan AI'), [
      if (!widget.mainDestination)
        Text(
          _label(
            'Open the Business AI tab in Insights for advice.',
            'Buka tab AI Perniagaan dalam Analisis untuk mendapatkan cadangan.',
          ),
        ),
      if (widget.mainDestination && _quota != null)
        Text(
          _label(
            'Workspace AI quota: ${_quota!.remaining}/${_quota!.dailyLimit} remaining',
            'Kuota AI ruang kerja: Baki ${_quota!.remaining}/${_quota!.dailyLimit}',
          ),
        ),
      if (_recommendationBusy) const LinearProgressIndicator(),
      if (widget.mainDestination &&
          !_recommendationBusy &&
          result == null &&
          (status == null || status == 'ready'))
        Text(
          _label(
            'Generate a recommendation from your sales, menus and stock.',
            'Jana cadangan berdasarkan jualan, menu dan stok anda.',
          ),
        ),
      if (status != null && status != 'completed' && status != 'ready')
        Text(switch (status) {
          'pending' => _label(
            'Recommendation pending. Check its status to recover the existing result.',
            'Cadangan masih belum selesai. Semak status untuk mendapatkan hasil sedia ada.',
          ),
          'insufficient-data' => _label(
            'Insufficient qualified evidence.',
            'Bukti yang layak tidak mencukupi.',
          ),
          'quota' => _label(
            'AI quota or provider capacity unavailable.',
            'Kuota AI atau kapasiti penyedia tidak tersedia.',
          ),
          'unavailable' => _label(
            'No recoverable recommendation available.',
            'Tiada cadangan yang boleh dipulihkan.',
          ),
          _ => _label(
            'Recommendation unavailable.',
            'Cadangan tidak tersedia.',
          ),
        }),
      if (advice != null) ...[
        for (final (label, key) in [
          (
            _label('Current Business Situation', 'Keadaan Perniagaan Semasa'),
            'situation',
          ),
          (_label('Next Month Outlook', 'Tinjauan Bulan Hadapan'), 'outlook'),
          (_label('Recommended Strategy', 'Strategi Disyorkan'), 'strategy'),
          (_label('Suggested Actions', 'Tindakan Dicadangkan'), 'actions'),
          (_label('Reason', 'Sebab'), 'reason'),
        ])
          if (key == 'actions'
              ? (advice[key] as List).isNotEmpty
              : (advice[key] as String?)?.trim().isNotEmpty == true) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(label, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            if (key == 'actions')
              for (final action in advice[key] as List)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(child: Text('•', style: paragraph)),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: Text(action as String, style: paragraph)),
                    ],
                  ),
                )
            else
              Text(advice[key] as String, style: paragraph),
          ],
        const Divider(height: AppSpacing.xxl),
        Text(period!, style: evidenceStyle),
        const SizedBox(height: AppSpacing.sm),
        for (final row in _rows(result!['recommendations']))
          Text(
            _label(
              "${row['menuName']} · ${row['recordedQuantity']} units sold",
              "${row['menuName']} · ${row['recordedQuantity']} unit terjual",
            ),
            style: paragraph,
          ),
      ] else if (result != null) ...[
        Text(
          _label(
            "Evidence: ${result['month']} · ${result['recordedDays']} recorded sales days",
            "Bukti: ${result['month']} · ${result['recordedDays']} hari jualan direkodkan",
          ),
          style: evidenceStyle,
        ),
        for (final row in _rows(result['recommendations']))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(row['menuName'] as String),
            subtitle: Text(switch (row['category']) {
              'prepare' => _label(
                "Review preparation for ${row['servings']} servings.",
                "Semak penyediaan untuk ${row['servings']} hidangan.",
              ),
              'promote' => _label(
                "Consider promoting this menu. Recorded sales: ${row['recordedQuantity']} servings.",
                "Pertimbangkan promosi menu ini. Jualan direkodkan: ${row['recordedQuantity']} hidangan.",
              ),
              _ => _label(
                "Review ingredient shortages for ${row['servings']} servings.",
                "Semak kekurangan bahan untuk ${row['servings']} hidangan.",
              ),
            }),
          ),
      ],
      if (widget.mainDestination) ...[
        const SizedBox(height: AppSpacing.lg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            onPressed:
                _recommendationBusy ||
                    (status != 'pending' && _quota?.remaining == 0)
                ? null
                : () => _requestRecommendation(recover: status == 'pending'),
            child: Text(
              status == 'pending'
                  ? _label(
                      'Check recommendation status',
                      'Semak status cadangan',
                    )
                  : result != null
                  ? _label('Generate again', 'Jana semula')
                  : _label('Generate recommendation', 'Jana cadangan'),
            ),
          ),
        ),
      ],
    ]);
  }

  bool _loading = false;
  bool _failed = false;
  int _request = 0;

  String _label(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  String get _monthKey =>
      '${_month.year.toString().padLeft(4, '0')}-'
      '${_month.month.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();

    final now = DateTime.now().toUtc().add(const Duration(hours: 8));

    _month = DateTime(now.year, now.month);

    widget.service.workspace.addListener(_authorityChanged);

    _load();
  }

  @override
  void didUpdateWidget(covariant BusinessInsightsPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!identical(oldWidget.coordinator, widget.coordinator) ||
        !identical(oldWidget.service, widget.service)) {
      _clearRecommendation();
    }
    if (!identical(oldWidget.service, widget.service)) {
      oldWidget.service.workspace.removeListener(_authorityChanged);

      widget.service.workspace.addListener(_authorityChanged);

      _request++;
      _data = null;
      _load();
    }
  }

  @override
  void dispose() {
    _request++;

    widget.service.workspace.removeListener(_authorityChanged);

    super.dispose();
  }

  void _authorityChanged() {
    if (!mounted) return;

    _request++;

    setState(() {
      _clearRecommendation();
      _data = null;
      _loading = false;
      _failed = false;
    });

    if (widget.service.workspace.isActive) {
      _load();
    }
  }

  Future<void> _load() async {
    if (!mounted) return;

    final request = ++_request;
    final service = widget.service;
    final month = _monthKey;

    setState(() {
      _loading = true;
      _failed = false;
      _data = null;
      _forecastPrior = null;
    });

    try {
      final result = await service.readMonth(month);

      if (!mounted ||
          request != _request ||
          !identical(service, widget.service)) {
        return;
      }

      service.requireCurrent();

      setState(() {
        _data = result;
        _loading = false;
      });
      if (!_positionedSection && widget.initialSection != null) {
        _positionedSection = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || request != _request) return;
          final target = _initialSectionKey.currentContext;
          if (target != null) Scrollable.ensureVisible(target, alignment: .04);
        });
      }
      final now = DateTime.now();
      final previous = businessForecastPriorMonth(now);
      if (previous != null &&
          month == malaysiaBusinessDate(now).substring(0, 7)) {
        try {
          final prior = await service.readMonth(previous);
          if (mounted &&
              request == _request &&
              identical(service, widget.service)) {
            service.requireCurrent();
            setState(() => _forecastPrior = prior);
          }
        } catch (_) {
          // Current-month analytics remain available when prior coverage fails.
        }
      }
    } catch (_) {
      if (!mounted || request != _request) return;

      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  void _moveMonth(int offset) {
    final next = DateTime(_month.year, _month.month + offset);

    final now = DateTime.now().toUtc().add(const Duration(hours: 8));

    if (next.year < 2000 || next.isAfter(DateTime(now.year, now.month))) {
      return;
    }

    setState(() => _month = next);

    _load();
  }

  BusinessJson? _map(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    return Map<String, Object?>.from(value);
  }

  List<BusinessJson> _rows(Object? value) {
    if (value is! List) return const [];

    return value.map(_map).whereType<BusinessJson>().toList(growable: false);
  }

  String _money(Object? value) => value is int
      ? businessMoneyLabel(value)
      : _label('Unavailable', 'Tidak tersedia');

  String _number(Object? value) => value is num ? value.toString() : '-';

  Widget _section(String title, List<Widget> children) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _notice(String message) {
    return Card(
      child: Padding(padding: const EdgeInsets.all(16), child: Text(message)),
    );
  }

  Widget _metric(String label, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 6),
            Text(value, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      ),
    );
  }

  Widget _monthSelector() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));

    return Row(
      children: [
        IconButton(
          tooltip: _label('Previous month', 'Bulan sebelumnya'),
          onPressed: _month.year == 2000 && _month.month == 1
              ? null
              : () => _moveMonth(-1),
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            MaterialLocalizations.of(context).formatMonthYear(_month),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          tooltip: _label('Next month', 'Bulan seterusnya'),
          onPressed: _month.isBefore(DateTime(now.year, now.month))
              ? () => _moveMonth(1)
              : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  Widget _chart(
    List<BusinessJson> rows,
    String field, {
    required String label,
  }) {
    if (field == 'revenueSen') {
      return _BusinessRevenueChart(
        rows: rows,
        ms: Localizations.localeOf(context).languageCode == 'ms',
      );
    }
    final values = rows
        .map<num?>((row) {
          final value = row[field];

          if (row['status'] == 'unobserved' || value is! num) {
            return null;
          }

          return value.isFinite ? value : null;
        })
        .toList(growable: false);

    if (!values.any((value) => value != null)) {
      return _notice(_label('No recorded data.', 'Tiada data direkodkan.'));
    }

    final colors = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            const SizedBox(height: 14),
            SizedBox(
              height: 140,
              width: double.infinity,
              child: CustomPaint(
                painter: _BusinessChartPainter(
                  values: values,
                  barColor: colors.primary,
                  axisColor: colors.outlineVariant,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${rows.first['date'] ?? ''}',
                    textAlign: TextAlign.start,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${rows.last['date'] ?? ''}',
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _label(
                'Gaps indicate unobserved dates.',
                'Ruang kosong menunjukkan tarikh tanpa pemerhatian.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _businessSlowMoving(BusinessJson sales) {
    final comparable = _rows(sales['menus'])
        .where((menu) {
          final quantity = menu['quantity'];
          return quantity is int && quantity > 0;
        })
        .toList(growable: false);

    final quantities = comparable
        .map((menu) => menu['quantity'] as int)
        .toSet();

    if (comparable.length < 2 || quantities.length < 2) {
      return _notice(
        _label(
          'Insufficient sales data for comparison.',
          'Data jualan tidak mencukupi untuk perbandingan.',
        ),
      );
    }

    final minimum = quantities.reduce((a, b) => a < b ? a : b);

    final slow = comparable
        .where((menu) => menu['quantity'] == minimum)
        .toList(growable: false);

    return _menuList(slow);
  }

  Widget _menuList(List<BusinessJson> menus) {
    if (menus.isEmpty) {
      return _notice(_label('No recorded menus.', 'Tiada menu direkodkan.'));
    }

    return Column(
      children: menus
          .map((menu) {
            return Card(
              child: ListTile(
                leading: _BusinessMenuPhoto(
                  photoId: menu['photoId'],
                  title: menu['menuName']?.toString() ?? '',
                ),
                title: Text('${menu['menuName'] ?? '-'}'),
                subtitle: Text(
                  '${_label('Quantity', 'Kuantiti')}: '
                  '${_number(menu['quantity'])}',
                ),
                trailing: Text(_money(menu['revenueSen'])),
              ),
            );
          })
          .toList(growable: false),
    );
  }

  Widget _salesHistory(List<BusinessJson> events) {
    if (events.isEmpty) {
      return _notice(_label('No recorded sales.', 'Tiada jualan direkodkan.'));
    }

    return Column(
      children: events.reversed
          .map((event) {
            final reversed = event['type'] == 'reversal';
            final alreadyReversed = events.any(
              (candidate) =>
                  candidate['type'] == 'reversal' &&
                  candidate['originalEventId'] == event['eventId'],
            );

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    leading: _BusinessMenuPhoto(
                      photoId: event['photoId'],
                      title: event['menuName']?.toString() ?? '',
                    ),
                    title: Text('${event['menuName'] ?? '-'}'),
                    subtitle: Text(
                      '${event['businessDate'] ?? '-'}\n'
                      '${reversed ? _label('Reversal', 'Pembalikan') : _label('Sale', 'Jualan')}'
                      ' · ${_label('Quantity', 'Kuantiti')}: '
                      '${_number(event['quantity'])}',
                    ),
                    trailing: Text(_money(event['revenueSen'])),
                    onTap:
                        _canRecord &&
                            widget.service.workspace.isOwner &&
                            !reversed &&
                            !alreadyReversed
                        ? () => _reverseSale(event)
                        : null,
                  ),
                  if (_canRecord &&
                      widget.service.workspace.isOwner &&
                      !reversed &&
                      !alreadyReversed)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: TextButton(
                          onPressed: () => _reverseSale(event),
                          child: Text(
                            _label('Reverse sale', 'Balikkan jualan'),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          })
          .toList(growable: false),
    );
  }

  bool _businessAllSalesReversed(List<BusinessJson> events) {
    final sales = <String, BusinessJson>{};
    final reversed = <String>{};

    for (final event in events) {
      final id = event['eventId'];
      if (id is! String || id.isEmpty) return false;

      if (event['type'] == 'sale') {
        final quantity = event['quantity'];
        if (quantity is! int || quantity <= 0 || sales.containsKey(id)) {
          return false;
        }
        sales[id] = event;
      } else if (event['type'] != 'reversal') {
        return false;
      }
    }

    for (final event in events) {
      if (event['type'] != 'reversal') continue;

      final originalId = event['originalEventId'];
      if (originalId is! String) return false;

      final original = sales[originalId];
      if (original == null || !reversed.add(originalId)) {
        return false;
      }

      final quantity = original['quantity'];
      final revenue = original['revenueSen'];

      if (quantity is! int ||
          revenue is! int ||
          event['quantity'] != -quantity ||
          event['revenueSen'] != -revenue ||
          event['menuId'] != original['menuId'] ||
          event['businessDate'] != original['businessDate']) {
        return false;
      }
    }

    return sales.isNotEmpty && reversed.length == sales.length;
  }

  Widget _demandForecastSection(BusinessJson data) {
    final currentMonth = malaysiaBusinessDate(DateTime.now()).substring(0, 7);

    if (data['month'] != currentMonth) {
      return _notice(
        _label(
          'Demand forecasts are available for the current month only.',
          'Ramalan permintaan tersedia untuk bulan semasa sahaja.',
        ),
      );
    }

    if (widget.mainDestination &&
        _map(data['coverage'])?['salesComplete'] != true) {
      return _notice(
        _label(
          'Sales coverage is incomplete. Forecasts are unavailable.',
          'Liputan jualan tidak lengkap. Ramalan tidak tersedia.',
        ),
      );
    }
    final forecasts = businessDemandForecasts(
      data,
      previousMonth: _forecastPrior,
      useObservedOperatingDays: true,
    );

    if (forecasts.isEmpty) {
      return _notice(
        _label(
          'Insufficient recent sales data. Forecasts need at least 14 observed operating days from a menu’s first recorded sale.',
          'Data jualan terkini tidak mencukupi. Ramalan memerlukan sekurang-kurangnya 14 hari operasi diperhatikan sejak jualan pertama menu direkodkan.',
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _notice(
          _label(
            'Estimated sales for the next 7 days. The forecast excludes completed days with no recorded workspace sales. This can overestimate demand if the business opened on those days.',
            'Anggaran jualan 7 hari seterusnya mengecualikan hari lengkap tanpa rekod jualan ruang kerja. Permintaan mungkin terlebih anggar jika perniagaan dibuka pada hari tersebut.',
          ),
        ),
        const SizedBox(height: 8),
        for (final forecast in forecasts)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ExpansionTile(
              leading: _BusinessMenuPhoto(
                photoId: null,
                title: forecast.menuName,
              ),
              title: Text(forecast.menuName),
              subtitle: Text(
                '${_label('Estimated quantity', 'Anggaran kuantiti')}: '
                '${forecast.total.toStringAsFixed(1)}\n'
                '${forecast.observations} '
                '${_label('recorded days', 'hari direkodkan')}',
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    forecast.model == 'moving-average'
                        ? _label(
                            'Model: Moving Average',
                            'Model: Purata Bergerak',
                          )
                        : _label(
                            'Model: Linear Regression',
                            'Model: Regresi Linear',
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                if (widget.mainDestination && forecast.historical.isNotEmpty)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      _label(
                        'Recorded daily quantities',
                        'Kuantiti harian direkodkan',
                      ),
                    ),
                    children: [
                      for (final entry in forecast.historical.entries)
                        Row(
                          children: [
                            Expanded(child: Text(entry.key)),
                            Text(entry.value.toStringAsFixed(0)),
                          ],
                        ),
                    ],
                  ),
                for (final entry in forecast.daily.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(entry.key)),
                        Text(entry.value.toStringAsFixed(1)),
                      ],
                    ),
                  ),
                const Divider(),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    '${_label('Validation observations', 'Pemerhatian pengesahan')}: '
                    '${forecast.validationObservations}\n'
                    'MAE: ${forecast.mae.toStringAsFixed(2)}\n'
                    'RMSE: ${forecast.rmse.toStringAsFixed(2)}\n'
                    'MAPE: ${forecast.mape == null ? '-' : '${forecast.mape!.toStringAsFixed(1)}%'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _salesSections(BusinessJson data) {
    final coverage = _map(data['coverage']);
    final sales = _map(data['sales']);

    if (coverage?['salesComplete'] != true || sales == null) {
      return [
        _notice(
          _label(
            'Sales coverage is incomplete. Totals and history are withheld.',
            'Liputan jualan tidak lengkap. Jumlah dan sejarah tidak dipaparkan.',
          ),
        ),
      ];
    }

    final totals = _map(sales['totals']) ?? const {};
    final revenue = totals['revenueSen'];
    final profit = totals['grossProfitSen'];

    final cost = revenue is int && profit is int ? revenue - profit : null;
    final change = completedDayRevenueChange(
      _rows(sales['daily']),
      today: malaysiaBusinessDate(DateTime.now()),
    );
    final comparison = change == null
        ? null
        : _label(
            'Recorded revenue change, ${change.prior} to ${change.latest}: ${businessMoneyLabel(change.deltaSen)}.',
            'Perubahan hasil direkodkan, ${change.prior} hingga ${change.latest}: ${businessMoneyLabel(change.deltaSen)}.',
          );

    return [
      _section(_label('Monthly overview', 'Ringkasan bulanan'), [
        if (comparison != null) Text(comparison),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 720 ? 4 : 2;
            final itemWidth = (width - (columns - 1) * 8) / columns;

            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: itemWidth,
                  child: _metric(
                    _label('Revenue', 'Hasil jualan'),
                    _money(revenue),
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _metric(
                    _label('Cost', 'Kos'),
                    cost == null &&
                            totals['unknownCostQuantity'] is int &&
                            (totals['unknownCostQuantity'] as int) > 0
                        ? _label('Not recorded', 'Tidak direkodkan')
                        : _money(cost),
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _metric(
                    _label('Gross profit', 'Untung kasar'),
                    _money(profit),
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _metric(
                    _label('Quantity sold', 'Kuantiti dijual'),
                    _number(totals['quantity']),
                  ),
                ),
              ],
            );
          },
        ),
      ]),
      _section(_label('Monthly sales', 'Jualan bulanan'), [
        if (_businessAllSalesReversed(_rows(data['salesHistory'])))
          _notice(
            _label(
              'No net sales for this month. All recorded sales were reversed.',
              'Tiada jualan bersih bulan ini. Semua jualan direkodkan telah dibalikkan.',
            ),
          )
        else
          _chart(
            _rows(sales['daily']),
            'revenueSen',
            label: _label('Daily revenue (sen)', 'Hasil harian (sen)'),
          ),
      ]),
      _section(_label('Best-selling menus', 'Menu paling laris'), [
        _menuList(_rows(sales['bestSelling'])),
      ]),
      _section(_label('Slow-moving menus', 'Menu kurang laris'), [
        _businessSlowMoving(sales),
      ]),
      KeyedSubtree(
        key: widget.initialSection == BusinessInsightsSection.salesHistory
            ? _initialSectionKey
            : null,
        child: _section(_label('Sales history', 'Sejarah jualan'), [
          _salesHistory(_rows(data['salesHistory'])),
          if (!widget.mainDestination) ...[
            const SizedBox(height: 16),
            Text(
              _label('Demand forecast', 'Ramalan permintaan'),
              key: widget.initialSection == BusinessInsightsSection.forecast
                  ? _initialSectionKey
                  : null,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _demandForecastSection(data),
          ],
        ]),
      ),
    ];
  }

  Widget _inventorySection(BusinessJson data) {
    final inventory = _map(data['inventory']);
    final items = _rows(inventory?['items']);

    return _section(_label('Inventory movements', 'Pergerakan inventori'), [
      if (inventory?['coverage'] != 'query-complete')
        _notice(
          _label(
            'Inventory coverage may be partial.',
            'Liputan inventori mungkin tidak lengkap.',
          ),
        ),
      if (items.isEmpty)
        _notice(
          _label(
            'No recorded inventory movements.',
            'Tiada pergerakan inventori direkodkan.',
          ),
        ),
      ...items.map((item) {
        final totals = _map(item['totals']) ?? const {};
        final unit = '${item['unit'] ?? ''}';

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: ListTileTheme.merge(
            minVerticalPadding: 0,
            horizontalTitleGap: 4,
            minLeadingWidth: 0,
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 8),
              dense: true,
              visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
              minTileHeight: 56,

              title: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DefaultTextStyle.merge(
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    child: _inventoryName(item['itemId']),
                  ),
                  Text(
                    '${_label('In', 'Masuk')}: '
                    '${_number(totals['stockIn'])} $unit · '
                    '${_label('Out', 'Keluar')}: '
                    '${_number(totals['stockOut'])} $unit',
                    style: const TextStyle(fontSize: 12),
                    softWrap: true,
                  ),
                ],
              ),
              children: [
                _chart(
                  _rows(item['daily']),
                  'stockIn',
                  label: '${_label('Stock in', 'Stok masuk')} ($unit)',
                ),
                _chart(
                  _rows(item['daily']),
                  'stockOut',
                  label: '${_label('Stock out', 'Stok keluar')} ($unit)',
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '${_label('Verified Cook Now', 'Cook Now disahkan')}: '
                    '${_number(totals['cookNowStockOut'])} $unit\n'
                    '${_label('Other stock out', 'Stok keluar lain')}: '
                    '${_number(totals['otherStockOut'])} $unit',
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final workspace = widget.service.workspace;
    final data = _data;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.mainDestination
              ? _label('Insights', 'Analisis')
              : _label('Business Insights', 'Analisis Perniagaan'),
        ),
        actions: [
          IconButton(
            tooltip: _label('Refresh', 'Muat semula'),
            onPressed: workspace.isActive && !_loading ? _load : null,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: !workspace.isActive
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _label(
                      'Verified online workspace required.',
                      'Ruang kerja dalam talian yang disahkan diperlukan.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    children: [
                      if (widget.mainDestination) _sectionSelector(),
                      if (!widget.mainDestination || _selectedSection != 2)
                        _monthSelector(),
                      if (widget.coordinator != null &&
                          (!widget.mainDestination || _selectedSection == 0))
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                onPressed: _canRecord ? _openRecordSale : null,
                                icon: const Icon(Icons.add),
                                label: Text(
                                  _label('Record sale', 'Rekod jualan'),
                                ),
                              ),
                              _businessReceiptAction(),
                            ],
                          ),
                        ),
                      if (_mutationBusy) const LinearProgressIndicator(),
                      Expanded(
                        child: _loading
                            ? const Center(child: CircularProgressIndicator())
                            : _failed || data == null
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _label(
                                        'Insights unavailable.',
                                        'Analisis tidak tersedia.',
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _load,
                                      child: Text(_label('Retry', 'Cuba lagi')),
                                    ),
                                  ],
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: _load,
                                child: ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.all(16),
                                  children: [
                                    if (widget.mainDestination) ...[
                                      if (_selectedSection == 0) ...[
                                        ..._salesSections(data),
                                      ] else if (_selectedSection == 1)
                                        _section(
                                          _label(
                                            'Demand forecast',
                                            'Ramalan permintaan',
                                          ),
                                          [_demandForecastSection(data)],
                                        )
                                      else if (workspace.isOwner &&
                                          widget.coordinator != null)
                                        _businessRecommendationSection()
                                      else
                                        _notice(
                                          _label(
                                            workspace.isOwner
                                                ? 'Business AI is unavailable.'
                                                : 'Business AI is available to the workspace Owner.',
                                            workspace.isOwner
                                                ? 'AI Perniagaan tidak tersedia.'
                                                : 'AI Perniagaan tersedia untuk Pemilik ruang kerja.',
                                          ),
                                        ),
                                    ] else ...[
                                      if (workspace.isOwner &&
                                          widget.coordinator != null)
                                        _businessRecommendationSection(),
                                      if (widget.initialSection == null) ...[
                                        ..._salesSections(data),
                                        _inventorySection(data),
                                      ] else
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            ..._salesSections(data),
                                            _inventorySection(data),
                                          ],
                                        ),
                                    ],
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _BusinessChartPainter extends CustomPainter {
  final List<num?> values;
  final Color barColor;
  final Color axisColor;

  const _BusinessChartPainter({
    required this.values,
    required this.barColor,
    required this.axisColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.isEmpty) return;

    var minimum = 0.0;
    var maximum = 0.0;

    for (final value in values.whereType<num>()) {
      minimum = math.min(minimum, value.toDouble());
      maximum = math.max(maximum, value.toDouble());
    }

    final range = maximum - minimum;

    if (range == 0) maximum = 1;

    final span = maximum - minimum;
    final baseline = maximum / span * size.height;
    final step = size.width / values.length;
    final width = math.min(step * 0.65, 18.0);

    canvas.drawLine(
      Offset(0, baseline),
      Offset(size.width, baseline),
      Paint()
        ..color = axisColor
        ..strokeWidth = 1,
    );

    final paint = Paint()..color = barColor;

    for (var i = 0; i < values.length; i++) {
      final value = values[i];

      if (value == null) continue;

      final y = (maximum - value.toDouble()) / span * size.height;

      final x = step * i + (step - width) / 2;

      final top = math.min(y, baseline);
      final bottom = math.max(y, baseline);

      if (value == 0) {
        canvas.drawLine(
          Offset(x, baseline),
          Offset(x + width, baseline),
          paint,
        );
      } else {
        canvas.drawRect(Rect.fromLTRB(x, top, x + width, bottom), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BusinessChartPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.barColor != barColor ||
      oldDelegate.axisColor != axisColor;
}

class _BusinessRecordSheet extends StatefulWidget {
  final List<BusinessJson> menus;

  const _BusinessRecordSheet({required this.menus});

  @override
  State<_BusinessRecordSheet> createState() => _BusinessRecordSheetState();
}

class _BusinessRecordSheetState extends State<_BusinessRecordSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _price = TextEditingController();
  final _cost = TextEditingController();

  BusinessJson? _selected;

  late String _date = malaysiaBusinessDate(DateTime.now());

  String _label(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _price.dispose();
    _cost.dispose();
    super.dispose();
  }

  String? _moneyValidator(String? value, {bool optional = false}) {
    if (optional && (value ?? '').trim().isEmpty) {
      return null;
    }

    try {
      businessMoneySen(value ?? '');
      return null;
    } catch (_) {
      return _label(
        'Enter a valid MYR amount.',
        'Masukkan amaun MYR yang sah.',
      );
    }
  }

  Future<void> _chooseDate() async {
    final today = DateTime.parse(malaysiaBusinessDate(DateTime.now()));

    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(_date),
      firstDate: DateTime(2000),
      lastDate: today,
    );

    if (!mounted || selected == null) return;

    setState(() {
      _date =
          '${selected.year.toString().padLeft(4, '0')}-'
          '${selected.month.toString().padLeft(2, '0')}-'
          '${selected.day.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _submit() async {
    if (_form.currentState?.validate() != true) return;

    final quantity = int.parse(_quantity.text.trim());
    final revenue = quantity * businessMoneySen(_price.text);

    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_label('Confirm sale', 'Sahkan jualan')),
        content: Text(
          '${_name.text.trim()}\n'
          '${_label('Quantity', 'Kuantiti')}: $quantity\n'
          '${_label('Revenue', 'Hasil jualan')}: '
          '${businessMoneyLabel(revenue)}\n'
          '$_date',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_label('Cancel', 'Batal')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_label('Confirm', 'Sahkan')),
          ),
        ],
      ),
    );

    if (!mounted || approved != true) return;

    Navigator.pop<BusinessJson>(context, {
      'menuName': _name.text.trim(),
      'quantity': quantity,
      'unitPrice': _price.text.trim(),
      'unitCost': _cost.text.trim().isEmpty ? null : _cost.text.trim(),
      'businessDate': _date,
      'menuId': _selected?['menuId'],
      'savedRecipeId': _selected?['savedRecipeId'],
      'photoId': _selected?['photoId'],
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _label('Record sale', 'Rekod jualan'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  if (widget.menus.isNotEmpty)
                    DropdownButtonFormField<int>(
                      initialValue: -1,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: _label('Menu', 'Menu'),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: -1,
                          child: Text(_label('New menu', 'Menu baharu')),
                        ),
                        for (var i = 0; i < widget.menus.length; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              '${widget.menus[i]['menuName'] ?? ''}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (index) {
                        setState(() {
                          _selected = index == null || index < 0
                              ? null
                              : widget.menus[index];

                          _name.text = '${_selected?['menuName'] ?? ''}';
                        });
                      },
                    ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _name,
                    readOnly: _selected != null,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: _label('Menu name', 'Nama menu'),
                    ),
                    validator: (value) {
                      if ((value ?? '').trim().isEmpty) {
                        return _label(
                          'Enter a menu name.',
                          'Masukkan nama menu.',
                        );
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _quantity,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: _label('Quantity', 'Kuantiti'),
                    ),
                    validator: (value) {
                      final quantity = int.tryParse((value ?? '').trim());

                      if (quantity == null ||
                          quantity < 1 ||
                          quantity > 100000) {
                        return _label(
                          'Enter a valid quantity.',
                          'Masukkan kuantiti yang sah.',
                        );
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: _label(
                        'Selling price per unit',
                        'Harga jualan seunit',
                      ),
                      prefixText: 'RM ',
                    ),
                    validator: (value) => _moneyValidator(value),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _cost,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: _label(
                        'Unit cost (optional)',
                        'Kos seunit (pilihan)',
                      ),
                      prefixText: 'RM ',
                    ),
                    validator: (value) =>
                        _moneyValidator(value, optional: true),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _chooseDate,
                    child: Text(
                      '${_label('Business date', 'Tarikh jualan')}: '
                      '$_date',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _label(
                      'Recording a sale does not deduct inventory.',
                      'Rekod jualan tidak menolak stok inventori.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _submit,
                    child: Text(_label('Continue', 'Teruskan')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BusinessReversalDialog extends StatefulWidget {
  final String menuName;

  const _BusinessReversalDialog({required this.menuName});

  @override
  State<_BusinessReversalDialog> createState() =>
      _BusinessReversalDialogState();
}

class _BusinessReversalDialogState extends State<_BusinessReversalDialog> {
  final _reason = TextEditingController();
  final _form = GlobalKey<FormState>();

  String _label(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_label('Reverse sale', 'Balikkan jualan')),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.menuName),
              const SizedBox(height: 12),
              Text(
                _label(
                  'A full reversal preserves the original sale in history. Inventory is unchanged.',
                  'Pembalikan penuh mengekalkan jualan asal dalam sejarah. Inventori tidak berubah.',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _reason,
                maxLength: 240,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: _label('Reason', 'Sebab'),
                ),
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) {
                    return _label('Enter a reason.', 'Masukkan sebab.');
                  }

                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_label('Cancel', 'Batal')),
        ),
        FilledButton(
          onPressed: () {
            if (_form.currentState?.validate() == true) {
              Navigator.pop(context, _reason.text.trim());
            }
          },
          child: Text(_label('Reverse sale', 'Balikkan jualan')),
        ),
      ],
    );
  }
}

class _BusinessMenuPhoto extends StatelessWidget {
  final Object? photoId;

  final String title;

  const _BusinessMenuPhoto({required this.photoId, required this.title});

  static Future<Set<String>>? _assets;

  static Future<Set<String>> _loadAssets() async {
    final raw = jsonDecode(
      await rootBundle.loadString('assets/recipe_catalog/recipes.json'),
    );

    if (raw is! Map || raw['schemaVersion'] != 1 || raw['recipes'] is! List) {
      return <String>{};
    }

    final assets = <String>{};

    for (final entry in raw['recipes'] as List) {
      if (entry is! Map) continue;
      final asset = entry['asset'];

      if (asset is String &&
          RegExp(
            r'^assets/recipe_catalog/photos/[a-zA-Z0-9_-]+\.(jpg|jpeg|png|webp)$',
          ).hasMatch(asset)) {
        assets.add(asset);
      }
    }

    return assets;
  }

  String? _asset(Set<String> assets) {
    final id = photoId;

    if (id is! String || id.isEmpty) return null;

    final matches = assets.where((asset) {
      final filename = asset.split('/').last;
      final stem = filename.substring(0, filename.lastIndexOf('.'));

      return id == asset || id == filename || id == stem;
    }).toList();

    return matches.length == 1 ? matches.single : null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    Widget fallback() => ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Icon(
        Icons.restaurant_outlined,
        size: 20,
        color: colors.onSurfaceVariant,
      ),
    );

    return SizedBox(
      width: 44,
      height: 44,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: FutureBuilder<Set<String>>(
          future: _assets ??= _loadAssets(),
          builder: (context, snapshot) {
            final asset = _asset(snapshot.data ?? const <String>{});

            if (asset == null) {
              if (photoId != null || title.trim().isEmpty) {
                return fallback();
              }

              return FutureBuilder<String?>(
                future: DiscoverRecipePhotoCatalog.resolve(title),
                builder: (context, resolved) {
                  final matched = resolved.data;

                  if (matched == null || resolved.hasError) {
                    return fallback();
                  }

                  return Image.asset(
                    matched,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => fallback(),
                  );
                },
              );
            }

            return Image.asset(
              asset,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback(),
            );
          },
        ),
      ),
    );
  }
}

class _BusinessRevenueChart extends StatefulWidget {
  final List<BusinessJson> rows;
  final bool ms;

  const _BusinessRevenueChart({required this.rows, required this.ms});

  @override
  State<_BusinessRevenueChart> createState() => _BusinessRevenueChartState();
}

class _BusinessRevenueChartState extends State<_BusinessRevenueChart> {
  int? _selected;

  @override
  void didUpdateWidget(covariant _BusinessRevenueChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.rows, widget.rows)) {
      _selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final values = widget.rows
        .map<num?>((row) {
          final value = row['revenueSen'];

          if (row['status'] == 'unobserved' ||
              value is! num ||
              !value.isFinite) {
            return null;
          }

          return value / 100;
        })
        .toList(growable: false);

    if (!values.any((value) => value != null)) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            widget.ms ? 'Tiada data direkodkan.' : 'No recorded data.',
          ),
        ),
      );
    }

    var low = 0.0;
    var high = 0.0;

    for (final value in values.whereType<num>()) {
      if (value < low) low = value.toDouble();
      if (value > high) high = value.toDouble();
    }

    // Use one rounded scale for both tick labels and the painter.
    if (low == high) high = low + 1;

    final rawRange = high - low;
    final tickStep = rawRange <= 10
        ? (rawRange * 25).ceil() / 100
        : (rawRange / 4).ceilToDouble();

    low = (low / tickStep).floor() * tickStep;
    high = low + tickStep * 4;

    // Preserve all observed values, including negative revenue.
    final observedHigh = values.whereType<num>().fold<double>(
      0,
      (maximum, value) => value > maximum ? value.toDouble() : maximum,
    );

    if (high < observedHigh) {
      final requiredStep = (observedHigh - low) / 4;
      final adjustedStep = rawRange <= 10
          ? (requiredStep * 100).ceil() / 100
          : requiredStep.ceilToDouble();

      high = low + adjustedStep * 4;
    }

    final selected = _selected;
    final style = theme.textTheme.bodySmall;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.ms ? 'Hasil harian (RM)' : 'Daily revenue (RM)'),
            if (selected != null &&
                selected < values.length &&
                values[selected] != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${widget.rows[selected]['date']} · '
                  '${businessMoneyLabel((values[selected]! * 100).round())}',
                  key: const ValueKey('selected-revenue'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 64,
                  height: 160,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: List.generate(5, (index) {
                      final tick = high - (high - low) * index / 4;

                      return Positioned(
                        top: index * 40.0,
                        left: 0,
                        right: 0,
                        child: FractionalTranslation(
                          translation: const Offset(0, -0.5),
                          child: Text(
                            tick.toStringAsFixed(
                              ((high - low) / 4) % 1 == 0 && low % 1 == 0
                                  ? 0
                                  : 2,
                            ),
                            textAlign: TextAlign.end,
                            style: style,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final slot = constraints.maxWidth / values.length;

                      return GestureDetector(
                        key: const ValueKey('revenue-chart'),
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (details) {
                          if (slot <= 0) return;

                          final index = (details.localPosition.dx / slot)
                              .floor()
                              .clamp(0, values.length - 1)
                              .toInt();

                          setState(() {
                            _selected = values[index] == null ? null : index;
                          });
                        },
                        child: SizedBox(
                          height: 160,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _BusinessRevenuePainter(
                              values: values,
                              low: low,
                              high: high,
                              selected: selected,
                              barColor: colors.primary,
                              gridColor: colors.outlineVariant,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 72),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final slot = constraints.maxWidth / values.length;
                  final indices = <int>{
                    0,
                    (values.length - 1) ~/ 4,
                    (values.length - 1) ~/ 2,
                    (values.length - 1) * 3 ~/ 4,
                    values.length - 1,
                  };

                  return SizedBox(
                    width: constraints.maxWidth,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Opacity(
                          opacity: 0,
                          child: ExcludeSemantics(
                            child: Text('00', style: style),
                          ),
                        ),
                        for (final index in indices)
                          Positioned(
                            left: slot * (index + 0.5),
                            top: 0,
                            child: FractionalTranslation(
                              translation: const Offset(-0.5, 0),
                              child: Text(
                                '${widget.rows[index]['date'] ?? ''}'
                                    .split('-')
                                    .last,
                                key: ValueKey('revenue-axis-$index'),
                                style: style,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.ms
                  ? 'Tekan titik untuk melihat hasil jualan.'
                  : 'Tap a point to view recorded revenue.',
              style: style,
            ),
            Text(
              widget.ms
                  ? 'Ruang kosong menunjukkan tarikh tanpa pemerhatian.'
                  : 'Gaps indicate unobserved dates.',
              style: style,
            ),
          ],
        ),
      ),
    );
  }
}

class _BusinessRevenuePainter extends CustomPainter {
  final List<num?> values;
  final double low;
  final double high;
  final int? selected;
  final Color barColor;
  final Color gridColor;

  const _BusinessRevenuePainter({
    required this.values,
    required this.low,
    required this.high,
    required this.selected,
    required this.barColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0) return;

    final range = high - low;
    if (range <= 0) return;

    double y(double value) => size.height * (high - value) / range;

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 0.7;

    for (var i = 0; i <= 4; i++) {
      final position = size.height * i / 4;

      canvas.drawLine(Offset(0, position), Offset(size.width, position), grid);
    }

    final slot = size.width / values.length;
    final line = Paint()
      ..color = barColor
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final point = Paint()..color = barColor;
    Offset? previous;

    for (var i = 0; i < values.length; i++) {
      final value = values[i];

      if (value == null) {
        previous = null;
        continue;
      }

      final current = Offset(slot * (i + 0.5), y(value.toDouble()));

      if (previous != null) {
        canvas.drawLine(previous, current, line);
      }

      canvas.drawCircle(current, selected == i ? 4.0 : 2.5, point);

      if (selected == i) {
        canvas.drawCircle(
          current,
          6,
          Paint()
            ..color = barColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }

      previous = current;
    }
  }

  @override
  bool shouldRepaint(covariant _BusinessRevenuePainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.low != low ||
      oldDelegate.high != high ||
      oldDelegate.selected != selected ||
      oldDelegate.barColor != barColor ||
      oldDelegate.gridColor != gridColor;
}
