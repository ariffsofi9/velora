import 'dart:async';

import 'package:velora/core/layout/app_responsive.dart';
import 'widgets_suggestions/discover_recipe_thumbnail.dart'
    show DiscoverRecipePhotoCatalog;
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show listEquals;
import '../../models/inventory_item.dart';
import '../../repositories/workspace_saved_recipe_repository.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/theme/app_tokens.dart';

import '../../services/business_insights_service.dart';
import '../../services/workspace_session.dart';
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

List<BusinessJson> weeklySalesRows(DateTime month, List<BusinessJson> daily) {
  final recorded = <String, int>{
    for (final row in daily)
      if (row['date'] is String &&
          row['revenueSen'] is int &&
          row['status'] != 'unobserved')
        row['date'] as String: row['revenueSen'] as int,
  };
  final end = DateTime.utc(month.year, month.month + 1);
  String date(DateTime day) => day.toIso8601String().substring(0, 10);
  final weeks = <BusinessJson>[];
  var first = DateTime.utc(month.year, month.month);
  while (first.isBefore(end)) {
    final nextMonday = first.add(Duration(days: 8 - first.weekday));
    final next = nextMonday.isBefore(end) ? nextMonday : end;
    var observed = false;
    var total = 0;
    for (
      var day = first;
      day.isBefore(next);
      day = day.add(const Duration(days: 1))
    ) {
      final value = recorded[date(day)];
      if (value != null) {
        observed = true;
        total += value;
      }
    }
    final last = next.subtract(const Duration(days: 1));
    weeks.add({
      'date': '${date(first)} – ${date(last)}',
      'label': '${first.day}–${last.day}',
      'revenueSen': observed ? total : null,
    });
    first = next;
  }
  return weeks;
}

enum BusinessInsightsSection { forecast, salesHistory }

class BusinessInsightsPage extends StatefulWidget {
  final BusinessInsightsService service;
  final BusinessSalesCoordinator? coordinator;
  final WorkspaceSavedRecipeRepository? savedRecipes;
  final Stream<List<InventoryItem>>? inventoryItems;
  final BusinessInsightsSection? initialSection;
  final DateTime? initialReportingMonth;
  final bool mainDestination;
  final SecureAiService? quotaService;
  final Listenable? analyticsRevision;

  const BusinessInsightsPage({
    super.key,
    required this.service,
    this.coordinator,
    this.savedRecipes,
    this.inventoryItems,
    this.initialSection,
    this.initialReportingMonth,
    this.mainDestination = false,
    this.quotaService,
    this.analyticsRevision,
  });

  @override
  State<BusinessInsightsPage> createState() => _BusinessInsightsPageState();
}

class _BusinessInsightsPageState extends State<BusinessInsightsPage> {
  BusinessJson? _data;
  BusinessJson? _forecastPrior;
  late DateTime _month;
  int _salesHistoryPage = 0;
  final _initialSectionKey = GlobalKey();
  bool _positionedSection = false;
  int _selectedSection = 0;
  bool _weeklyForecast = false;
  int _forecastSort = 0;
  int _forecastPage = 0;
  bool _showSlowMoving = false;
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
      builder: (context) => _BusinessRecordSheet(
        menus: menus,
        workspace: service.workspace,
        revision: revision,
      ),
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
          BusinessReversalDialog(menuName: '${event['menuName'] ?? ''}'),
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
    if (!workspace.isActive || service == null) return;
    final revision = workspace.authorityRevision;
    final quota = await service.readDailyQuota(workspace);
    if (mounted &&
        request == _quotaRequest &&
        identical(service, widget.quotaService) &&
        identical(workspace, widget.service.workspace) &&
        workspace.isActive &&
        workspace.authorityRevision == revision) {
      setState(() => _quota = quota);
    }
  }

  Widget _sectionSelector() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Row(
      children: [
        for (final (index, label) in [
          (0, _label('Sales', 'Jualan')),
          (1, _label('Forecast', 'Ramalan')),
          (2, _label('Business AI', 'AI Perniagaan')),
        ])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: ChoiceChip(
                showCheckmark: false,
                side: BorderSide(color: Theme.of(context).colorScheme.outline),
                label: SizedBox(
                  width: double.infinity,
                  child: Text(label, textAlign: TextAlign.center),
                ),
                selected: _selectedSection == index,
                selectedColor: Theme.of(context).colorScheme.primary,
                backgroundColor: Theme.of(context).colorScheme.surface,
                labelStyle: TextStyle(
                  color: _selectedSection == index
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurface,
                ),
                onSelected: (_) {
                  if (_selectedSection == index) return;
                  final wasForecast = _selectedSection == 1;
                  setState(() => _selectedSection = index);
                  final current = malaysiaBusinessDate(
                    DateTime.now(),
                  ).substring(0, 7);
                  if ((wasForecast || index == 1) && _monthKey != current) {
                    _load(shareInitial: true);
                  }
                  if (index != 2) unawaited(_refreshAnalytics());
                  if (index == 2) {
                    _requestRecommendation(recover: false, entryOnly: true);
                  }
                },
              ),
            ),
          ),
      ],
    ),
  );

  Widget _businessRecommendationSection({bool centeredViewport = false}) {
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
    final firstAdviceKey = advice == null
        ? null
        : <String>[
            'situation',
            'outlook',
            'strategy',
            'actions',
            'reason',
          ].where((key) {
            return key == 'actions'
                ? (advice[key] as List).isNotEmpty
                : (advice[key] as String?)?.trim().isNotEmpty == true;
          }).firstOrNull;
    final snapshot = _data;
    final financial =
        widget.service.workspace.isOwner &&
        snapshot?['month'] == (result?['evidenceMonth'] ?? result?['month']) &&
            _map(snapshot?['coverage'])?['salesComplete'] == true
        ? _map(_map(snapshot?['sales'])?['totals'])
        : null;
    String displayDate(String value) {
      final parts = value.split('-');
      if (parts.length != 3) return value;
      return '${parts[2]}/${parts[1]}/${parts[0]}';
    }

    final period = result == null
        ? null
        : _label(
            "Recorded sales: ${displayDate("${result['evidenceMonth'] ?? result['month']}-01")} to ${displayDate("${result['evidenceThrough'] ?? result['businessDay']}")}",
            "Jualan direkodkan: ${displayDate("${result['evidenceMonth'] ?? result['month']}-01")} hingga ${displayDate("${result['evidenceThrough'] ?? result['businessDay']}")}",
          );
    return _section(_label('Business recommendations', 'Cadangan perniagaan'), [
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
      if (_recommendationBusy && !centeredViewport)
        const LinearProgressIndicator(),
      if (widget.mainDestination &&
          !centeredViewport &&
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
      if (widget.mainDestination) ...[
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  fixedSize: const Size.fromHeight(38),
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.standard,
                  tapTargetSize: MaterialTapTargetSize.padded,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed:
                    _recommendationBusy ||
                        (status != 'pending' && _quota?.remaining == 0)
                    ? null
                    : () =>
                          _requestRecommendation(recover: status == 'pending'),
                child: Text(
                  _recommendationBusy
                      ? _label('Generating...', 'Menjana...')
                      : status == 'pending'
                      ? _label(
                          'Check recommendation status',
                          'Semak status cadangan',
                        )
                      : _label('Generate recommendation', 'Jana cadangan'),
                ),
              ),
            ),
          ],
        ),
      ],
      if (result != null) ...[
        const SizedBox(height: AppSpacing.sm),
        Column(
          key: const ValueKey('business-ai-unified-report'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _label('Business Summary', 'Ringkasan Perniagaan'),
              style: theme.textTheme.titleMedium,
            ),
            if (financial != null) ...[
              const SizedBox(height: 8),
              Text(
                _label('Total sales', 'Jumlah jualan'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                _money(financial['revenueSen']),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Text(period!, textAlign: TextAlign.center, style: evidenceStyle),
            if (advice != null) ...[
              Divider(
                thickness: 1,
                height: 17,
                color: theme.brightness == Brightness.light
                    ? const Color(0xFFB5BDBD)
                    : theme.colorScheme.outline,
              ),
              Text(
                _label('Business Analysis', 'Analisis Perniagaan'),
                style: theme.textTheme.titleMedium,
              ),
              for (final (label, key, icon) in [
                (
                  _label(
                    'Current Business Situation',
                    'Keadaan Perniagaan Semasa',
                  ),
                  'situation',
                  Icons.insights_outlined,
                ),
                (
                  switch (result['period']) {
                    'weekly' => _label(
                      'Next 7 Days Outlook',
                      'Tinjauan 7 Hari Akan Datang',
                    ),
                    'monthly' => _label(
                      'Next 30 Days Outlook',
                      'Tinjauan 30 Hari Akan Datang',
                    ),
                    _ => _label('Next Month Outlook', 'Tinjauan Bulan Hadapan'),
                  },
                  'outlook',
                  Icons.calendar_today_outlined,
                ),
                (
                  _label('Recommended Strategy', 'Strategi Disyorkan'),
                  'strategy',
                  Icons.lightbulb_outline,
                ),
                (
                  _label('Suggested Actions', 'Tindakan Dicadangkan'),
                  'actions',
                  Icons.checklist,
                ),
                (_label('Reason', 'Sebab'), 'reason', Icons.info_outline),
              ])
                if (key == 'actions'
                    ? (advice[key] as List).isNotEmpty
                    : (advice[key] as String?)?.trim().isNotEmpty == true) ...[
                  if (key == firstAdviceKey)
                    const SizedBox(height: 8)
                  else
                    Divider(
                      thickness: 1,
                      height: 17,
                      color: theme.brightness == Brightness.light
                          ? const Color(0xFFB5BDBD)
                          : theme.colorScheme.outline,
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, size: 16, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          label,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  _recommendationPoints(
                    key == 'actions'
                        ? (advice[key] as List).cast<String>()
                        : (advice[key] as String).split(
                            RegExp(r'(?:^|\s)•\s+'),
                          ),
                    paragraph,
                    numbered: key == 'actions',
                  ),
                ],
              Divider(
                thickness: 1,
                height: 17,
                color: theme.brightness == Brightness.light
                    ? const Color(0xFFB5BDBD)
                    : theme.colorScheme.outline,
              ),
              Text(
                _label('Supporting Sales Data', 'Data Sokongan Jualan'),
                style: theme.textTheme.titleMedium,
              ),
              Text(period, style: evidenceStyle),
              for (final row in _rows(result['recommendations']))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text("${row['menuName']}", style: paragraph),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          _label(
                            "${row['recordedQuantity']} units sold",
                            "${row['recordedQuantity']} unit terjual",
                          ),
                          textAlign: TextAlign.end,
                          style: paragraph,
                        ),
                      ),
                    ],
                  ),
                ),
            ] else ...[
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

            Text(
              _label(
                'AI-generated business insights',
                'Analisis perniagaan dijana AI',
              ),
              style: evidenceStyle,
            ),
          ],
        ),
      ],
    ]);
  }

  Widget _businessAiViewport() {
    final theme = Theme.of(context);
    final status = _recommendationStatus;
    final stored = _recommendationResult;
    final result =
        stored?['locale'] == null || stored?['locale'] == _label('en', 'ms')
        ? stored
        : null;

    final showEmpty =
        !_recommendationBusy &&
        result == null &&
        (status == null || status == 'ready');

    final showLoading = _recommendationBusy && result == null;
    final centered = showEmpty || showLoading;

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            sliver: SliverToBoxAdapter(
              child: _businessRecommendationSection(centeredViewport: centered),
            ),
          ),
          if (centered)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (showLoading)
                        const CircularProgressIndicator()
                      else
                        Icon(
                          Icons.auto_awesome_outlined,
                          size: 32,
                          color: theme.colorScheme.primary,
                        ),
                      const SizedBox(height: 12),
                      Text(
                        showLoading
                            ? _label(
                                'Generating recommendation',
                                'Menjana cadangan',
                              )
                            : _label(
                                'No recommendations yet',
                                'Belum ada cadangan',
                              ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        showLoading
                            ? _label(
                                'Analysing your recorded sales, menus and inventory.',
                                'Menganalisis rekod jualan, menu dan inventori anda.',
                              )
                            : _label(
                                'Generate a recommendation from your sales, menus and stock.',
                                'Jana cadangan berdasarkan jualan, menu dan stok anda.',
                              ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _recommendationPoints(
    List<String> values,
    TextStyle? style, {
    required bool numbered,
  }) {
    final prefix = RegExp(r'^(?:\d+[.)]|•|[①-⑳])\s+');
    final points = values
        .map((value) => value.trim().replaceFirst(prefix, ''))
        .where((value) => value.isNotEmpty)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, point) in points.indexed) ...[
          if (index > 0) const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(numbered ? '${index + 1}.' : '•', style: style),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(point, style: style)),
            ],
          ),
        ],
      ],
    );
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

    final current = DateTime(now.year, now.month);
    final initial =
        widget.service.workspace.reportingMonth.value ??
        widget.initialReportingMonth;
    _month = initial == null || initial.isAfter(current) ? current : initial;

    widget.service.workspace.addListener(_authorityChanged);
    widget.service.workspace.reportingMonth.addListener(_reportingMonthChanged);
    widget.analyticsRevision?.addListener(_analyticsChanged);

    _load(shareInitial: true);
  }

  @override
  void didUpdateWidget(covariant BusinessInsightsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.analyticsRevision != widget.analyticsRevision) {
      oldWidget.analyticsRevision?.removeListener(_analyticsChanged);
      widget.analyticsRevision?.addListener(_analyticsChanged);
    }

    if (!identical(oldWidget.coordinator, widget.coordinator) ||
        !identical(oldWidget.service, widget.service)) {
      _clearRecommendation();
    }
    if (!identical(oldWidget.service, widget.service)) {
      oldWidget.service.workspace.removeListener(_authorityChanged);
      oldWidget.service.workspace.reportingMonth.removeListener(
        _reportingMonthChanged,
      );

      widget.service.workspace.addListener(_authorityChanged);
      widget.service.workspace.reportingMonth.addListener(
        _reportingMonthChanged,
      );

      final now = DateTime.now().toUtc().add(const Duration(hours: 8));
      _month =
          widget.service.workspace.reportingMonth.value ??
          DateTime(now.year, now.month);
      _salesHistoryPage = 0;
      _request++;
      _data = null;
      _load();
    }
  }

  @override
  void dispose() {
    _request++;

    widget.analyticsRevision?.removeListener(_analyticsChanged);
    widget.service.workspace.removeListener(_authorityChanged);
    widget.service.workspace.reportingMonth.removeListener(
      _reportingMonthChanged,
    );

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
      final now = DateTime.now().toUtc().add(const Duration(hours: 8));
      _month =
          widget.service.workspace.reportingMonth.value ??
          DateTime(now.year, now.month);
      _salesHistoryPage = 0;
      _load();
    }
  }

  bool _analyticsDirty = false;
  bool _refreshingAnalytics = false;
  bool _analyticsVisible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _analyticsVisible = TickerMode.valuesOf(context).enabled;
    if (_analyticsVisible && _analyticsDirty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_refreshAnalytics());
      });
    }
  }

  void _analyticsChanged() {
    _analyticsDirty = true;
    unawaited(_refreshAnalytics());
  }

  Future<void> _refreshAnalytics() async {
    if (!mounted || !_analyticsVisible || !_analyticsDirty || _refreshingAnalytics || _loading ||
        _selectedSection == 2 || !widget.service.workspace.isActive) {
      return;
    }
    _analyticsDirty = false;
    _refreshingAnalytics = true;
    try {
      await _load(shareInitial: true, silent: _data != null);
    } finally {
      _refreshingAnalytics = false;
      if (_analyticsDirty) unawaited(_refreshAnalytics());
    }
  }

  Future<void> _load({bool shareInitial = false, bool silent = false}) async {
    if (!mounted) return;

    final request = ++_request;
    final service = widget.service;
    final current = malaysiaBusinessDate(DateTime.now()).substring(0, 7);
    final month =
        (widget.mainDestination && _selectedSection == 1) ||
            widget.initialSection == BusinessInsightsSection.forecast
        ? current
        : _monthKey;

    if (!silent) {
      setState(() {
        _loading = true;
        _failed = false;
        _data = null;
        _forecastPrior = null;
      });
    }

    try {
      final result = await service.readMonth(month, shareInitial: shareInitial);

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
          final prior = await service.readMonth(previous, shareInitial: shareInitial);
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
        if (!silent) _failed = true;
        _loading = false;
      });
    } finally {
      if (mounted && request == _request && _analyticsDirty) {
        unawaited(_refreshAnalytics());
      }
    }
  }

  void _moveMonth(int offset) {
    final next = DateTime(_month.year, _month.month + offset);

    final now = DateTime.now().toUtc().add(const Duration(hours: 8));

    if (next.year < 2000 || next.isAfter(DateTime(now.year, now.month))) {
      return;
    }

    widget.service.workspace.reportingMonth.value =
        next == DateTime(now.year, now.month) ? null : next;
  }

  void _reportingMonthChanged() {
    if (!mounted || !widget.service.workspace.isActive) return;
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    final selected =
        widget.service.workspace.reportingMonth.value ??
        DateTime(now.year, now.month);
    if (selected == _month) return;
    setState(() {
      _month = selected;
      _salesHistoryPage = 0;
      _forecastPage = 0;
    });
    _load(shareInitial: true);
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

  String _number(Object? value) => value is int
      ? MaterialLocalizations.of(context).formatDecimal(value)
      : value is num
      ? value.toString()
      : '-';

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

  Widget _metric(String label, String value, {bool primary = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        Text(
          value,
          textAlign: TextAlign.center,
          style: primary
              ? Theme.of(context).textTheme.headlineSmall
              : Theme.of(context).textTheme.titleMedium,
        ),
      ],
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
      return BusinessRevenueChart(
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
      return Text(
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

    return _menuList(slow.take(3).toList(growable: false));
  }

  Widget _menuList(List<BusinessJson> menus) {
    if (menus.isEmpty) {
      return Text(_label('No recorded menus.', 'Tiada menu direkodkan.'));
    }

    return Column(
      children: menus
          .map((menu) {
            return Column(
              children: [
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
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
                const Divider(height: 1, thickness: 1),
              ],
            );
          })
          .toList(growable: false),
    );
  }

  Widget _salesHistory(List<BusinessJson> events) {
    if (events.isEmpty) {
      return _notice(_label('No recorded sales.', 'Tiada jualan direkodkan.'));
    }

    const pageSize = 5;
    final pageCount = (events.length + pageSize - 1) ~/ pageSize;
    final page = _salesHistoryPage.clamp(0, pageCount - 1);
    return Column(
      children: [
        ...events.reversed.skip(page * pageSize).take(pageSize).map((event) {
          final reversed = event['type'] == 'reversal';
          final alreadyReversed = events.any(
            (candidate) =>
                candidate['type'] == 'reversal' &&
                candidate['originalEventId'] == event['eventId'],
          );

          final canReverse =
              _canRecord &&
              widget.service.workspace.isOwner &&
              !reversed &&
              !alreadyReversed;
          return Column(
            children: [
              ListTile(
                dense: true,
                leading: _BusinessMenuPhoto(
                  photoId: event['photoId'],
                  title: event['menuName']?.toString() ?? '',
                ),
                title: Text('${event['menuName'] ?? '-'}'),
                subtitle: Text(
                  '${event['businessDate'] ?? '-'}\n'
                  '${reversed ? _label('Reversal', 'Pembalikan') : _label('Sale', 'Jualan')}'
                  ' · ${_label('Quantity', 'Kuantiti')}: ${_number(event['quantity'])}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_money(event['revenueSen'])),
                    if (canReverse)
                      PopupMenuButton<bool>(
                        onSelected: (_) => _reverseSale(event),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: true,
                            child: Text(
                              _label('Reverse sale', 'Balikkan jualan'),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
            ],
          );
        }),
        if (pageCount > 1)
          Wrap(
            spacing: 4,
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: page == 0
                    ? null
                    : () => setState(() => _salesHistoryPage = page - 1),
                child: Text(_label('Previous', 'Sebelumnya')),
              ),
              if (page > 1) const Text('…'),
              for (
                var number = math.max(0, page - 1);
                number < math.min(pageCount, page + 3);
                number++
              )
                ChoiceChip(
                  label: Text('${number + 1}'),
                  selected: number == page,
                  onSelected: (_) => setState(() => _salesHistoryPage = number),
                ),
              if (page + 3 < pageCount) const Text('…'),
              TextButton(
                onPressed: page + 1 >= pageCount
                    ? null
                    : () => setState(() => _salesHistoryPage = page + 1),
                child: Text(_label('Next', 'Seterusnya')),
              ),
            ],
          ),
      ],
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

    final target = forecasts.first.daily.keys.first;
    double estimate(BusinessDemandForecast forecast) =>
        _weeklyForecast ? forecast.total : forecast.daily[target]!;
    final ranked = [...forecasts.indexed]
      ..sort((a, b) {
        final order = switch (_forecastSort) {
          1 => estimate(a.$2).compareTo(estimate(b.$2)),
          2 => a.$2.menuName.toLowerCase().compareTo(
            b.$2.menuName.toLowerCase(),
          ),
          _ => estimate(b.$2).compareTo(estimate(a.$2)),
        };
        return order == 0 ? a.$1.compareTo(b.$1) : order;
      });
    final lead = forecasts.reduce((a, b) => estimate(b) > estimate(a) ? b : a);
    const pageSize = 5;
    final pageCount = (ranked.length + pageSize - 1) ~/ pageSize;
    final page = _forecastPage.clamp(0, pageCount - 1);
    final first = page * pageSize;
    final visible = ranked
        .skip(first)
        .take(pageSize)
        .map((entry) => entry.$2)
        .toList();
    final end = lead.daily.keys.last;
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final period = _weeklyForecast
        ? '${dates.formatCompactDate(DateTime.parse(target))} – ${dates.formatCompactDate(DateTime.parse(end))}'
        : dates.formatFullDate(DateTime.parse(target));
    final demand = _weeklyForecast ? lead.total : lead.daily[target]!;
    final menuSales = {
      for (final menu in _rows(_map(data['sales'])?['menus']))
        menu['menuId']: menu,
    };
    final methodology = _label(
      'The forecast excludes completed days with no recorded workspace sales. This can overestimate demand if the business opened on those days.',
      'Ramalan mengecualikan hari lengkap tanpa rekod jualan ruang kerja. Permintaan mungkin terlebih anggar jika perniagaan dibuka pada hari tersebut.',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.xs,
          children: [
            for (final (weekly, label) in [
              (false, _label('Tomorrow', 'Esok')),
              (true, _label('Weekly', 'Mingguan')),
            ])
              ChoiceChip(
                showCheckmark: false,
                side: BorderSide(color: Theme.of(context).colorScheme.outline),
                label: Text(label),
                selected: _weeklyForecast == weekly,
                selectedColor: colors.primary,
                backgroundColor: colors.surface,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                labelStyle: TextStyle(
                  color: _weeklyForecast == weekly
                      ? colors.onPrimary
                      : colors.onSurface,
                ),
                onSelected: (_) => setState(() {
                  _weeklyForecast = weekly;
                  _forecastPage = 0;
                }),
              ),
          ],
        ),
        Text(
          dates.formatMonthYear(
            DateTime.parse(malaysiaBusinessDate(DateTime.now())),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
            side: BorderSide(
              color: theme.brightness == Brightness.light
                  ? const Color(0xFFB5BDBD)
                  : colors.outline,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _label('Demand Overview', 'Ringkasan Permintaan'),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    SizedBox.square(
                      dimension: 48,
                      child: _BusinessMenuPhoto(
                        photoId: menuSales[lead.menuId]?['photoId'],
                        title: lead.menuName,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lead.menuName,
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            period,
                            key: const ValueKey('forecast-period'),
                            style: theme.textTheme.bodySmall,
                          ),
                          Text(
                            _label(
                              'Highest estimated demand',
                              'Anggaran permintaan tertinggi',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '≈ ${demand.round()}',
                            key: const ValueKey('forecast-serving-estimate'),
                            semanticsLabel: _label(
                              'Approximately ${demand.round()} servings',
                              'Kira-kira ${demand.round()} hidangan',
                            ),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                          Text(
                            _label('servings', 'hidangan'),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Text(
                  _label(
                    '${_forecastModel(lead)} estimates demand from ${lead.observations} observed operating days.',
                    '${_forecastModel(lead)} menganggarkan permintaan daripada ${lead.observations} hari operasi diperhatikan.',
                  ),
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    _label('View sales evidence', 'Lihat bukti jualan'),
                  ),
                  children: [_forecastEvidence(lead)],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Expanded(
              child: Text(
                _label('Menu Forecast', 'Ramalan Menu'),
                style: theme.textTheme.titleMedium,
              ),
            ),
            PopupMenuButton<int>(
              tooltip: _label('Sort forecasts', 'Isih ramalan'),
              icon: const Icon(Icons.filter_list, size: 18),
              initialValue: _forecastSort,
              onSelected: (sort) => setState(() {
                _forecastSort = sort;
                _forecastPage = 0;
              }),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 0,
                  child: Text(_label('Highest demand', 'Permintaan tertinggi')),
                ),
                PopupMenuItem(
                  value: 1,
                  child: Text(_label('Lowest demand', 'Permintaan terendah')),
                ),
                PopupMenuItem(
                  value: 2,
                  child: Text(_label('Name (A-Z)', 'Nama (A-Z)')),
                ),
              ],
            ),
            IconButton(
              tooltip: _label('About this forecast', 'Tentang ramalan ini'),
              icon: const Icon(Icons.info_outline, size: 17),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: Text(
                    _label('About this forecast', 'Tentang ramalan ini'),
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _label(
                          'Based on past sales',
                          'Berdasarkan jualan lalu',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _label(
                          'Moving Average uses recent observed sales. Linear Regression estimates a trend from those observations.',
                          'Purata Bergerak menggunakan jualan terkini yang diperhatikan. Regresi Linear menganggarkan trend daripada pemerhatian tersebut.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(_label('Forecast limitations', 'Had ramalan')),
                      const SizedBox(height: 4),
                      Text(methodology),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text(
                        MaterialLocalizations.of(
                          dialogContext,
                        ).closeButtonLabel,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Text(
          _label(
            'Forecasts are based on recorded sales to help you estimate future menu demand, plan ingredient purchases and prepare sufficient stock.',
            'Ramalan berdasarkan rekod jualan untuk membantu anda menganggarkan permintaan menu, merancang pembelian bahan dan menyediakan stok yang mencukupi.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _weeklyForecast
              ? _label('NEXT 7 DAYS', '7 HARI SETERUSNYA')
              : _label('TOMORROW', 'ESOK'),
          style: theme.textTheme.labelSmall?.copyWith(color: colors.primary),
        ),
        for (final (index, forecast) in visible.indexed) ...[
          if (index > 0) const Divider(height: 1),
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: _BusinessMenuPhoto(
              photoId: menuSales[forecast.menuId]?['photoId'],
              title: forecast.menuName,
            ),
            title: Text(forecast.menuName),
            subtitle: Text(
              _label(
                'Estimated demand: ${estimate(forecast).round()} servings',
                'Anggaran permintaan: ${estimate(forecast).round()} hidangan',
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showForecastDetails(
              forecast,
              target,
              estimate(forecast),
              menuSales[forecast.menuId]?['photoId'],
            ),
          ),
        ],
        if (pageCount > 1)
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                tooltip: _label(
                  'Previous forecast page',
                  'Halaman ramalan sebelumnya',
                ),
                onPressed: page == 0
                    ? null
                    : () => setState(() {
                        _forecastPage = page - 1;
                      }),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(
                _label(
                  '${first + 1}–${first + visible.length} of ${ranked.length} · Page ${page + 1}/$pageCount',
                  '${first + 1}–${first + visible.length} daripada ${ranked.length} · Halaman ${page + 1}/$pageCount',
                ),
              ),
              IconButton(
                tooltip: _label(
                  'Next forecast page',
                  'Halaman ramalan seterusnya',
                ),
                onPressed: page + 1 == pageCount
                    ? null
                    : () => setState(() {
                        _forecastPage = page + 1;
                      }),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
      ],
    );
  }

  String _forecastModel(BusinessDemandForecast forecast) =>
      switch (forecast.model) {
        'moving-average' => _label('Moving Average', 'Purata Bergerak'),
        'linear-regression' => _label('Linear Regression', 'Regresi Linear'),
        _ => _label('Unavailable', 'Tidak tersedia'),
      };

  Widget _forecastEvidence(BusinessDemandForecast forecast) {
    final rows = forecast.historical.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (rows.isEmpty) {
      return Text(_label('No observed sales.', 'Tiada jualan diperhatikan.'));
    }
    final total = rows.fold<double>(0, (sum, row) => sum + row.value);
    final dates = MaterialLocalizations.of(context);
    final period =
        '${dates.formatCompactDate(DateTime.parse(rows.first.key))} – '
        '${dates.formatCompactDate(DateTime.parse(rows.last.key))}';
    final style = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600);
    final values = [
      (
        _label('Total servings sold', 'Jumlah hidangan dijual'),
        _number(total.round()),
      ),
      (
        _label('Average daily sales', 'Purata jualan harian'),
        (total / rows.length).toStringAsFixed(1),
      ),
      (_label('Historical sales period', 'Tempoh jualan sejarah'), period),
      (
        _label('Observed operating days', 'Hari operasi diperhatikan'),
        _number(rows.length),
      ),
    ];
    return Column(
      children: [
        for (var i = 0; i < values.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (label, value) in values.skip(i).take(2))
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label),
                        const SizedBox(height: 4),
                        Text(value, style: style),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  void _showForecastDetails(
    BusinessDemandForecast forecast,
    String target,
    double estimate,
    Object? photoId,
  ) {
    final weekly = _weeklyForecast;
    final session = widget.service.workspace;
    final revision = session.authorityRevision;
    var tab = 0;
    var page = 0;
    final historical = forecast.historical.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final pageCount = (historical.length + 4) ~/ 5;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => ListenableBuilder(
        listenable: Listenable.merge([session, session.invalidated]),
        builder: (context, _) {
          if (!mounted ||
              !identical(session, widget.service.workspace) ||
              !session.isActive ||
              session.authorityRevision != revision) {
            return const CloseButton();
          }
          return StatefulBuilder(
            builder: (context, select) {
              final theme = Theme.of(context);
              final dates = MaterialLocalizations.of(context);
              final model = _forecastModel(forecast);
              final period = weekly
                  ? _label('the next seven days', 'tujuh hari seterusnya')
                  : _label('tomorrow', 'esok');
              final guide = estimate.round();
              final peak = forecast.daily.values.fold<double>(0, math.max);
              return SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _label('Forecast Details', 'Butiran Ramalan'),
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          const CloseButton(),
                        ],
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: SizedBox.square(
                          dimension: 48,
                          child: _BusinessMenuPhoto(
                            photoId: photoId,
                            title: forecast.menuName,
                          ),
                        ),
                        title: Text(forecast.menuName),
                        subtitle: Text(
                          weekly
                              ? '${dates.formatCompactDate(DateTime.parse(target))} – ${dates.formatCompactDate(DateTime.parse(forecast.daily.keys.last))}'
                              : dates.formatFullDate(DateTime.parse(target)),
                        ),
                        trailing: Text(
                          '≈ $guide ${_label("servings", "hidangan")}',
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final (index, label) in [
                            (0, _label('Overview', 'Gambaran keseluruhan')),
                            (1, _label('Sales Data', 'Data Jualan')),
                            (2, _label('Performance', 'Prestasi')),
                          ])
                            ChoiceChip(
                              label: Text(label),
                              selected: tab == index,
                              onSelected: (_) => select(() => tab = index),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (tab == 0) ...[
                        Text(
                          _label('Why this forecast?', 'Mengapa ramalan ini?'),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          _label(
                            '$model used ${forecast.observations} observed operating days to estimate about $guide servings for $period.',
                            '$model menggunakan ${forecast.observations} hari operasi diperhatikan untuk menganggarkan kira-kira $guide hidangan bagi $period.',
                          ),
                        ),
                        const Divider(height: AppSpacing.lg),
                        Text(
                          _label('Preparation Guide', 'Panduan Penyediaan'),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          _label(
                            'Plan around $guide servings for $period and check ingredient availability before preparing.',
                            'Rancang kira-kira $guide hidangan bagi $period dan semak ketersediaan bahan sebelum menyediakan.',
                          ),
                        ),
                        if (weekly) ...[
                          const Divider(height: AppSpacing.lg),
                          Text(
                            _label(
                              'Daily Demand Forecast',
                              'Ramalan Permintaan Harian',
                            ),
                            style: theme.textTheme.titleSmall,
                          ),
                          for (final entry in forecast.daily.entries)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  Text(
                                    dates.formatShortDate(
                                      DateTime.parse(entry.key),
                                    ),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: LinearProgressIndicator(
                                      value: peak == 0 ? 0 : entry.value / peak,
                                      minHeight: 5,
                                      semanticsLabel: entry.key,
                                      semanticsValue: entry.value
                                          .toStringAsFixed(1),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    entry.value.toStringAsFixed(1),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                        ] else
                          Text(
                            '$target · ${forecast.daily[target]!.toStringAsFixed(1)} ${_label('servings', 'hidangan')}',
                          ),
                      ] else if (tab == 1) ...[
                        _forecastEvidence(forecast),
                        if (historical.isNotEmpty) ...[
                          _chart(
                            [
                              for (final row in historical)
                                {'date': row.key, 'quantity': row.value},
                            ],
                            'quantity',
                            label: _label(
                              'Recorded sales',
                              'Jualan direkodkan',
                            ),
                          ),
                          Text(
                            _label(
                              'Recorded daily quantities',
                              'Kuantiti harian direkodkan',
                            ),
                          ),
                          for (final row in historical.skip(page * 5).take(5))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      dates.formatShortDate(
                                        DateTime.parse(row.key),
                                      ),
                                    ),
                                  ),
                                  Text(_number(row.value.round())),
                                ],
                              ),
                            ),
                          if (pageCount > 1)
                            Wrap(
                              alignment: WrapAlignment.center,
                              children: [
                                TextButton(
                                  onPressed: page == 0
                                      ? null
                                      : () => select(() => page--),
                                  child: Text(_label('Previous', 'Sebelumnya')),
                                ),
                                for (
                                  var index = math.max(0, page - 1);
                                  index < math.min(pageCount, page + 2);
                                  index++
                                )
                                  ChoiceChip(
                                    label: Text('${index + 1}'),
                                    selected: page == index,
                                    onSelected: (_) =>
                                        select(() => page = index),
                                  ),
                                TextButton(
                                  onPressed: page + 1 == pageCount
                                      ? null
                                      : () => select(() => page++),
                                  child: Text(_label('Next', 'Seterusnya')),
                                ),
                              ],
                            ),
                        ],
                      ] else ...[
                        Text(
                          _label('Forecast Performance', 'Prestasi Ramalan'),
                          style: theme.textTheme.titleSmall,
                        ),

                        Text(
                          '$model · ${forecast.validationObservations} ${_label('validation observations', 'pemerhatian pengesahan')}',
                        ),
                        Row(
                          children: [
                            for (final (label, value, info) in [
                              (
                                'MAE',
                                forecast.mae,
                                _label(
                                  'Average absolute error in servings.',
                                  'Purata ralat mutlak dalam hidangan.',
                                ),
                              ),
                              (
                                'RMSE',
                                forecast.rmse,
                                _label(
                                  'Error in servings that gives more weight to large misses.',
                                  'Ralat dalam hidangan yang memberi lebih berat kepada kesilapan besar.',
                                ),
                              ),
                            ])
                              Expanded(
                                child: Column(
                                  children: [
                                    Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(label),
                                        Tooltip(
                                          message: info,
                                          triggerMode: TooltipTriggerMode.tap,
                                          child: const Padding(
                                            padding: EdgeInsets.all(8),
                                            child: Icon(
                                              Icons.info_outline,
                                              size: 15,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      value.isFinite
                                          ? value.toStringAsFixed(2)
                                          : _label(
                                              'Unavailable',
                                              'Tidak tersedia',
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        if (forecast.mae.isFinite)
                          Text(
                            _label(
                              'During validation, estimates differed by ${forecast.mae.toStringAsFixed(2)} servings on average.',
                              'Semasa pengesahan, anggaran berbeza sebanyak ${forecast.mae.toStringAsFixed(2)} hidangan secara purata.',
                            ),
                          ),
                        Text(
                          _label(
                            'Use this estimate as a planning guide.',
                            'Gunakan anggaran ini sebagai panduan perancangan.',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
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

    final owner = widget.service.workspace.isOwner;
    final totals = _map(sales['totals']) ?? const {};
    final revenue = totals['revenueSen'];
    final profit = totals['grossProfitSen'];

    final cost = revenue is int && profit is int ? revenue - profit : null;
    final change = completedDayRevenueChange(
      _rows(sales['daily']),
      today: malaysiaBusinessDate(DateTime.now()),
    );
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final outline = theme.brightness == Brightness.light
        ? const Color(0xFFAEB7B7)
        : colors.outline;
    String moneyOrDash(Object? value) =>
        value is int ? businessMoneyLabel(value) : '-';

    return [
      Card(
        key: const ValueKey('sales-financial-overview'),
        margin: const EdgeInsets.only(bottom: 20),
        elevation: 0,
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: outline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _label('Financial overview', 'Ringkasan kewangan'),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              _metric(
                _label('Total sales', 'Jumlah jualan'),
                moneyOrDash(revenue),
                primary: true,
              ),
              const Divider(height: 16, thickness: 1),
              IntrinsicHeight(
                child: Row(
                  children: [
                    if (owner) ...[
                      Expanded(
                        child: _metric(
                          _label('Cost', 'Kos'),
                          moneyOrDash(cost),
                        ),
                      ),
                      const VerticalDivider(width: 8, thickness: 1),
                      Expanded(
                        child: _metric(
                          _label('Gross profit', 'Untung kasar'),
                          moneyOrDash(profit),
                        ),
                      ),
                      const VerticalDivider(width: 8, thickness: 1),
                    ],
                    Expanded(
                      child: _metric(
                        _label('Quantity sold', 'Kuantiti dijual'),
                        totals['quantity']?.toString() ?? '-',
                      ),
                    ),
                  ],
                ),
              ),
              if (change != null) ...[
                const Divider(height: 16, thickness: 1),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _label('Revenue change', 'Perubahan hasil'),
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            _label(
                              '${change.prior} to ${change.latest}',
                              '${change.prior} hingga ${change.latest}',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      switch (change.deltaSen.sign) {
                        -1 => Icons.trending_down,
                        0 => Icons.trending_flat,
                        _ => Icons.trending_up,
                      },
                      color: change.deltaSen < 0
                          ? colors.error
                          : colors.primary,
                      size: 18,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        businessMoneyLabel(change.deltaSen),
                        textAlign: TextAlign.end,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              ],
              const Divider(height: 20, thickness: 1),
              Text(
                _label('Monthly Sales', 'Jualan bulanan'),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (_businessAllSalesReversed(_rows(data['salesHistory'])))
                Text(
                  _label(
                    'No net sales for this month. All recorded sales were reversed.',
                    'Tiada jualan bersih bulan ini. Semua jualan direkodkan telah dibalikkan.',
                  ),
                ),
              BusinessRevenueChart(
                rows: weeklySalesRows(_month, _rows(sales['daily'])),
                ms: _label('en', 'ms') == 'ms',
                weekly: true,
                framed: false,
                salesAxis: true,
              ),
            ],
          ),
        ),
      ),
      _section(_label('Menu performance', 'Prestasi menu'), [
        Row(
          children: [
            for (final (slow, label) in [
              (false, _label('Best-selling', 'Paling laris')),
              (true, _label('Slow-moving', 'Kurang laris')),
            ])
              Expanded(
                child: Semantics(
                  selected: _showSlowMoving == slow,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _showSlowMoving == slow
                              ? colors.primary
                              : colors.outlineVariant,
                          width: _showSlowMoving == slow ? 2 : 1,
                        ),
                      ),
                    ),
                    child: TextButton(
                      onPressed: () => setState(() => _showSlowMoving = slow),
                      child: Text(label, textAlign: TextAlign.center),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (_showSlowMoving)
          _businessSlowMoving(sales)
        else
          _menuList(
            _rows(sales['bestSelling']).take(3).toList(growable: false),
          ),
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
          if (!widget.mainDestination || _selectedSection != 2)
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
                child: AdaptivePageWidth(
                  portraitMaxWidth: 1100,
                  child: Column(
                    children: [
                      if (widget.mainDestination) _sectionSelector(),
                      if (!widget.mainDestination) _monthSelector(),
                      if (widget.coordinator != null && !widget.mainDestination)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                onPressed: _canRecord ? _openRecordSale : null,
                                child: Text(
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
                            : widget.mainDestination &&
                                  _selectedSection == 2 &&
                                  workspace.isActive &&
                                  widget.coordinator != null
                            ? _businessAiViewport()
                            : RefreshIndicator(
                                onRefresh: _load,
                                child: ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.all(16),
                                  children: [
                                    if (widget.mainDestination) ...[
                                      if (_selectedSection == 0) ...[
                                        _monthSelector(),
                                        if (widget.coordinator != null &&
                                            (!widget.mainDestination ||
                                                _selectedSection == 0))
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 8,
                                            ),
                                            child: Wrap(
                                              alignment: WrapAlignment.end,
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                FilledButton(
                                                  style: FilledButton.styleFrom(
                                                    minimumSize: const Size(
                                                      48,
                                                      48,
                                                    ),
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 12,
                                                        ),
                                                  ),
                                                  onPressed: _canRecord
                                                      ? _openRecordSale
                                                      : null,
                                                  child: Text(
                                                    _label(
                                                      'Record sale',
                                                      'Rekod jualan',
                                                    ),
                                                  ),
                                                ),
                                                _businessReceiptAction(),
                                              ],
                                            ),
                                          ),
                                        ..._salesSections(data),
                                      ] else if (_selectedSection == 1)
                                        _section(
                                          _label(
                                            'Demand forecast',
                                            'Ramalan permintaan',
                                          ),
                                          [_demandForecastSection(data)],
                                        )
                                      else if (workspace.isActive &&
                                          widget.coordinator != null)
                                        _businessRecommendationSection()
                                      else
                                        _notice(
                                          _label(
                                            'Business AI is unavailable.',
                                            'AI Perniagaan tidak tersedia.',
                                          ),
                                        ),
                                    ] else ...[
                                      if (workspace.isActive &&
                                          widget.coordinator != null)
                                        _businessRecommendationSection(),
                                      if (widget.initialSection == null) ...[
                                        _monthSelector(),
                                        if (widget.coordinator != null &&
                                            (!widget.mainDestination ||
                                                _selectedSection == 0))
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 8,
                                            ),
                                            child: Wrap(
                                              alignment: WrapAlignment.end,
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                FilledButton(
                                                  style: FilledButton.styleFrom(
                                                    minimumSize: const Size(
                                                      48,
                                                      48,
                                                    ),
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 12,
                                                        ),
                                                  ),
                                                  onPressed: _canRecord
                                                      ? _openRecordSale
                                                      : null,
                                                  child: Text(
                                                    _label(
                                                      'Record sale',
                                                      'Rekod jualan',
                                                    ),
                                                  ),
                                                ),
                                                _businessReceiptAction(),
                                              ],
                                            ),
                                          ),
                                        ..._salesSections(data),
                                        _inventorySection(data),
                                      ] else
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            _monthSelector(),
                                            if (widget.coordinator != null &&
                                                (!widget.mainDestination ||
                                                    _selectedSection == 0))
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 16,
                                                      vertical: 8,
                                                    ),
                                                child: Wrap(
                                                  alignment: WrapAlignment.end,
                                                  spacing: 8,
                                                  runSpacing: 8,
                                                  children: [
                                                    FilledButton(
                                                      style: FilledButton.styleFrom(
                                                        minimumSize: const Size(
                                                          48,
                                                          48,
                                                        ),
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 12,
                                                            ),
                                                      ),
                                                      onPressed: _canRecord
                                                          ? _openRecordSale
                                                          : null,
                                                      child: Text(
                                                        _label(
                                                          'Record sale',
                                                          'Rekod jualan',
                                                        ),
                                                      ),
                                                    ),
                                                    _businessReceiptAction(),
                                                  ],
                                                ),
                                              ),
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

  final WorkspaceSession workspace;
  final int revision;

  const _BusinessRecordSheet({
    required this.menus,
    required this.workspace,
    required this.revision,
  });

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
      'unitCost': !widget.workspace.isOwner || _cost.text.trim().isEmpty
          ? null
          : _cost.text.trim(),
      'businessDate': _date,
      'menuId': _selected?['menuId'],
      'savedRecipeId': _selected?['savedRecipeId'],
      'photoId': _selected?['photoId'],
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.workspace,
      builder: (context, _) {
        if (!widget.workspace.isActive ||
            widget.workspace.authorityRevision != widget.revision) {
          return const SizedBox.shrink();
        }
        return _content(context);
      },
    );
  }

  Widget _content(BuildContext context) {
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
                  if (widget.workspace.isOwner)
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

class BusinessReversalDialog extends StatefulWidget {
  final String menuName;

  const BusinessReversalDialog({super.key, required this.menuName});

  @override
  State<BusinessReversalDialog> createState() => BusinessReversalDialogState();
}

class BusinessReversalDialogState extends State<BusinessReversalDialog> {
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

class BusinessRevenueChart extends StatefulWidget {
  final List<BusinessJson> rows;
  final bool ms;

  final bool weekly;
  final bool compact;
  final bool framed;
  final bool salesAxis;
  final bool compactSalesPlot;

  const BusinessRevenueChart({
    super.key,
    required this.rows,
    required this.ms,
    this.weekly = false,
    this.compact = false,
    this.framed = true,
    this.salesAxis = false,
    this.compactSalesPlot = false,
  });

  @override
  State<BusinessRevenueChart> createState() => _BusinessRevenueChartState();
}

class _BusinessRevenueChartState extends State<BusinessRevenueChart> {
  int? _selected;

  @override
  void didUpdateWidget(covariant BusinessRevenueChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(
      oldWidget.rows.map((row) => (row['date'], row['revenueSen'])).toList(),
      widget.rows.map((row) => (row['date'], row['revenueSen'])).toList(),
    )) {
      _selected = null;
    }
  }

  Widget _frame(ThemeData theme, Widget child) {
    if (!widget.framed) return child;
    final colors = theme.colorScheme;
    return Card(
      elevation: 0,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(
          color: theme.brightness == Brightness.light
              ? const Color(0xFFB5BDBD)
              : colors.outline,
        ),
      ),
      child: child,
    );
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
      if (!widget.framed) {
        return Text(widget.ms ? 'Tiada data direkodkan.' : 'No recorded data.');
      }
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

    var divisions = 4;
    if (widget.salesAxis) {
      // Choose a readable 1/2/5 interval in integer sen. Include zero as a tick.
      final minSen = (low * 100).round();
      final maxSen = (high * 100).round();
      final target = math.max(50000, (maxSen - minSen) / divisions);
      var magnitude = 1;
      while (magnitude * 10 <= target) {
        magnitude *= 10;
      }
      final step = [
        1,
        2,
        5,
        10,
      ].map((factor) => factor * magnitude).firstWhere((sen) => sen >= target);
      final first = (minSen / step).floor();
      final last = math.max(first + 1, (maxSen / step).ceil());
      low = first * step / 100;
      high = last * step / 100;
      divisions = last - first;
    } else {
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
    }

    final selected = _selected;
    final style = theme.textTheme.bodySmall;
    final textScaler = MediaQuery.textScalerOf(context);
    final labels = List.generate(divisions + 1, (index) {
      final tick = high - (high - low) * index / divisions;
      if (!widget.salesAxis) {
        return widget.weekly && index.isOdd
            ? ''
            : tick.toStringAsFixed(
                ((high - low) / 4) % 1 == 0 && low % 1 == 0 ? 0 : 2,
              );
      }
      final sen = (tick * 100).round();
      final absolute = sen.abs();
      final whole = MaterialLocalizations.of(
        context,
      ).formatDecimal(absolute ~/ 100);
      final cents = absolute % 100;
      return '${sen < 0 ? '-' : ''}RM$whole'
          '${cents == 0 ? '' : '.${cents.toString().padLeft(2, '0')}'}';
    });
    var axisWidth = 64.0;
    var axisLabelHeight = 0.0;
    if (widget.salesAxis) {
      for (final label in labels) {
        final painter = TextPainter(
          text: TextSpan(text: label, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        axisWidth = math.max(axisWidth, painter.width.ceilToDouble());
        if (widget.compactSalesPlot) {
          axisLabelHeight = math.max(axisLabelHeight, painter.height.ceilToDouble());
        }
        painter.dispose();
      }
    }
    final chartHeight = widget.salesAxis
        ? math.max(
            widget.compactSalesPlot
                ? math.max(80.0, textScaler.scale(44))
                : 128.0,
            (widget.compactSalesPlot
                ? math.max(textScaler.scale(16), axisLabelHeight)
                : textScaler.scale(18)) * divisions,
          )
        : !widget.framed
        ? 112.0 +
              (MediaQuery.textScalerOf(context).scale(12) - 12).clamp(0.0, 28.0)
        : widget.compact
        ? 96.0
        : 160.0;
    return _frame(
      theme,
      Padding(
        padding: widget.framed ? const EdgeInsets.all(14) : EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!widget.salesAxis)
              Text(
                widget.weekly
                    ? (widget.ms ? 'Jualan bulanan (RM)' : 'Monthly Sales (RM)')
                    : (widget.ms ? 'Hasil harian (RM)' : 'Daily revenue (RM)'),
              ),
            if (!widget.weekly &&
                selected != null &&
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
            SizedBox(
              height: widget.compactSalesPlot
                  ? math.max(8.0, axisLabelHeight / 2)
                  : 14,
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: axisWidth,
                  height: chartHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: List.generate(labels.length, (index) {
                      return Positioned(
                        top: index * chartHeight / divisions,
                        left: 0,
                        right: 0,
                        child: FractionalTranslation(
                          translation: const Offset(0, -0.5),
                          child: Text(
                            labels[index],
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

                      void select(double x) {
                        if (slot <= 0) return;
                        final index = (x / slot).floor().clamp(
                          0,
                          values.length - 1,
                        );
                        setState(
                          () => _selected =
                              values[index] == null || _selected == index
                              ? null
                              : index,
                        );
                      }

                      final selectedValue = selected == null
                          ? null
                          : values[selected];
                      final tooltipWidth = math.min(
                        176.0,
                        constraints.maxWidth,
                      );
                      return GestureDetector(
                        key: const ValueKey('revenue-chart'),
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (details) => select(details.localPosition.dx),
                        onLongPressStart: (details) =>
                            select(details.localPosition.dx),
                        child: SizedBox(
                          height: chartHeight,
                          width: double.infinity,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _BusinessRevenuePainter(
                                    values: values,
                                    bars: widget.weekly,
                                    divisions: divisions,
                                    low: low,
                                    high: high,
                                    selected: selected,
                                    barColor: colors.primary,
                                    gridColor: colors.outlineVariant,
                                  ),
                                ),
                              ),
                              if (widget.weekly &&
                                  selected != null &&
                                  selectedValue != null)
                                Positioned(
                                  left:
                                      ((selected + .5) * slot -
                                              tooltipWidth / 2)
                                          .clamp(
                                            0.0,
                                            constraints.maxWidth - tooltipWidth,
                                          ),
                                  top:
                                      (chartHeight *
                                                  (high -
                                                      math.max(
                                                        0,
                                                        selectedValue,
                                                      )) /
                                                  (high - low) -
                                              44)
                                          .clamp(0.0, chartHeight - 44),
                                  width: tooltipWidth,
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: colors.inverseSurface,
                                        borderRadius: BorderRadius.circular(
                                          AppSpacing.xs,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(
                                          AppSpacing.xs,
                                        ),
                                        child: Text(
                                          "${widget.rows[selected]['date']}\n${businessMoneyLabel(widget.rows[selected]['revenueSen'] as int)}",
                                          key: const ValueKey(
                                            'selected-revenue',
                                          ),
                                          textAlign: TextAlign.center,
                                          style: style?.copyWith(
                                            color: colors.onInverseSurface,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            SizedBox(
              height: widget.compactSalesPlot ? 3 : 8,
            ),
            Padding(
              padding: EdgeInsets.only(left: axisWidth + 8),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final slot = constraints.maxWidth / values.length;
                  final indices = widget.weekly
                      ? List.generate(values.length, (index) => index)
                      : <int>{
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
                                widget.weekly
                                    ? (widget.ms
                                          ? 'M${index + 1}'
                                          : 'W${index + 1}')
                                    : '${widget.rows[index]['date'] ?? ''}'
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
            SizedBox(height: widget.compactSalesPlot ? 4 : 8),
            Text(
              widget.ms
                  ? (widget.weekly
                        ? 'Tekan bar untuk melihat hasil jualan.'
                        : 'Tekan titik untuk melihat hasil jualan.')
                  : (widget.weekly
                        ? 'Tap a bar to view recorded revenue.'
                        : 'Tap a point to view recorded revenue.'),
              style: style,
            ),
            Text(
              widget.ms
                  ? 'Ruang kosong menunjukkan tarikh tanpa pemerhatian.'
                  : 'Gaps indicate weeks with no recorded revenue.',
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

  final bool bars;
  final int divisions;

  const _BusinessRevenuePainter({
    required this.values,
    required this.bars,
    required this.divisions,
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

    for (var i = 0; i <= divisions; i++) {
      final position = size.height * i / divisions;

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

      if (bars) {
        final zero = y(0);
        final top = math.min(size.height - 1, math.min(zero, current.dy));
        final bottom = math.min(
          size.height,
          math.max(top + 1, math.max(zero, current.dy)),
        );
        final width = math.min(slot * .58, 44.0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              current.dx - width / 2,
              top,
              current.dx + width / 2,
              bottom,
            ),
            const Radius.circular(4),
          ),
          point,
        );
        continue;
      }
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
      oldDelegate.divisions != divisions ||
      oldDelegate.low != low ||
      oldDelegate.high != high ||
      oldDelegate.selected != selected ||
      oldDelegate.barColor != barColor ||
      oldDelegate.gridColor != gridColor;
}
