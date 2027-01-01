import 'package:velora/core/layout/app_responsive.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../inventory/widgets_inventory/catalog_ingredient_text.dart';
import '../../core/theme/app_tokens.dart';
import '../../logic/inventory_expiry_policy.dart';
import '../../logic/low_stock_policy.dart';
import '../../models/inventory_item.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../services/workspace_inventory_https_transport.dart';
import '../../services/workspace_session.dart';
import '../inventory/item_details_page.dart';
import 'app_notification.dart';
import 'notification_service.dart';

enum _NotificationDay { today, yesterday, earlier }

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    this.workspaceSession,
    this.repository,
    this.notifications,
    this.inventoryMutations,
    this.initialStockAttention,
    this.onRetryInventory,
  });

  final WorkspaceSession? workspaceSession;
  final WorkspaceInventoryRepository? repository;
  final NotificationService? notifications;
  final HttpsWorkspaceInventory? inventoryMutations;
  final StockAttention? initialStockAttention;
  final VoidCallback? onRetryInventory;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  StreamSubscription<List<InventoryItem>>? _inventory;
  Map<String, InventoryItem>? _items;
  int _inventoryRevision = 0;
  bool _inventoryFailed = false;
  bool _reading = false;
  bool _readFailed = false;

  bool get _ms => Localizations.localeOf(context).languageCode == 'ms';

  bool get _hasAccess {
    final session = widget.workspaceSession;
    return session != null &&
        identical(widget.repository?.session, session) &&
        identical(widget.notifications?.session, session) &&
        widget.notifications?.canAccess == true;
  }

  @override
  void initState() {
    super.initState();
    widget.workspaceSession?.addListener(_authorityChanged);
    _watchInventory();
  }

  @override
  void didUpdateWidget(covariant NotificationsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession)) {
      oldWidget.workspaceSession?.removeListener(_authorityChanged);
      widget.workspaceSession?.addListener(_authorityChanged);
    }
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(oldWidget.notifications, widget.notifications) ||
        !identical(oldWidget.repository, widget.repository)) {
      _watchInventory();
    }
  }

  void _authorityChanged() => setState(_watchInventory);

  void _watchInventory() {
    final revision = ++_inventoryRevision;
    unawaited(_inventory?.cancel());
    _inventory = null;
    _items = null;
    _inventoryFailed = false;
    _reading = false;
    _readFailed = false;
    if (!_hasAccess) return;

    _inventory = widget.repository!.watchItems().listen(
      (items) {
        if (!mounted || revision != _inventoryRevision || !_hasAccess) return;
        setState(() {
          _inventoryFailed = false;
          _items = {for (final item in items) item.id: item};
        });
      },
      onError: (Object _) {
        if (!mounted || revision != _inventoryRevision) return;
        setState(() {
          _items = null;
          _inventoryFailed = true;
        });
      },
    );
  }

  void _retry() {
    if (!_hasAccess) return;
    widget.onRetryInventory?.call();
    unawaited(widget.notifications!.load());
    setState(_watchInventory);
  }

  Future<void> _read(int revision, {String? id}) async {
    if (!mounted ||
        revision != _inventoryRevision ||
        !_hasAccess ||
        _items == null ||
        _reading ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final service = widget.notifications!;
    final history = service.history;
    final entry = history
        .where((notification) => notification.id == id)
        .firstOrNull;
    if (id != null && entry == null) return;
    if (id == null && service.unreadCount == 0) return;

    setState(() {
      _reading = true;
      _readFailed = false;
    });
    try {
      final saved = id == null
          ? await service.markAllRead()
          : entry!.isRead || await service.markRead(id);
      if (!mounted || revision != _inventoryRevision || !_hasAccess) return;
      if (!saved) {
        setState(() => _readFailed = true);
        return;
      }
      final itemId = entry?.condition?.itemId;
      final item = _items?[itemId];
      if (item == null || ModalRoute.of(context)?.isCurrent == false) return;
      final session = widget.workspaceSession!;
      final repository = widget.repository!;
      final mutations = widget.inventoryMutations;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => ItemDetailsPage(
            item: item,
            workspaceSession: session,
            repository: repository,
            updater: mutations,
            stockAdjuster: mutations,
            lifecycleManager: mutations,
          ),
        ),
      );
    } finally {
      if (mounted && revision == _inventoryRevision) {
        setState(() => _reading = false);
      }
    }
  }

  @override
  void dispose() {
    widget.workspaceSession?.removeListener(_authorityChanged);
    unawaited(_inventory?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = _ms ? 'Pemberitahuan' : 'Notifications';
    final theme = Theme.of(context);
    final background = theme.brightness == Brightness.dark
        ? AppDarkColors.background
        : AppColors.background;
    final titleStyle =
        (theme.appBarTheme.titleTextStyle ?? theme.textTheme.titleLarge)
            ?.copyWith(fontSize: 18, fontWeight: FontWeight.w600);
    final titleWidth = math.max(1.0, MediaQuery.sizeOf(context).width - 144);
    final titleLayout = TextPainter(
      text: TextSpan(text: title, style: titleStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: titleWidth);
    final toolbarHeight = math.max(kToolbarHeight, titleLayout.height + 12);
    titleLayout.dispose();
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: SizedBox(
          width: titleWidth,
          child: Text(title, style: titleStyle, textAlign: TextAlign.center),
        ),
        centerTitle: true,
        toolbarHeight: toolbarHeight,
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: AdaptivePageWidth(
            portraitMaxWidth: 680,
            child: ListenableBuilder(
              listenable: Listenable.merge([widget.notifications]),
              builder: (context, _) => _buildContent(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    final service = widget.notifications;
    final ms = _ms;
    if (!_hasAccess || service == null) {
      return _status(
        ms
            ? 'Pemberitahuan tidak tersedia sehingga akses ruang kerja disahkan.'
            : 'Notifications are unavailable until workspace access is verified.',
      );
    }
    if (_inventoryFailed || (!service.ready && service.hasError)) {
      return _status(
        ms
            ? 'Pemberitahuan tidak dapat dimuatkan.'
            : 'Could not load notifications.',
        retry: true,
      );
    }
    if (_items == null || !service.ready) {
      return Center(
        child: CircularProgressIndicator(
          semanticsLabel: ms
              ? 'Memuatkan pemberitahuan'
              : 'Loading notifications',
        ),
      );
    }

    final revision = _inventoryRevision;
    final unread = service.unreadCount;
    final focus = switch (widget.initialStockAttention) {
      StockAttention.lowStock => NotificationKind.lowStock,
      StockAttention.outOfStock => NotificationKind.outOfStock,
      null => null,
    };
    final entries = service.history.indexed.toList()
      ..sort((left, right) {
        final (leftIndex, first) = left;
        final (rightIndex, second) = right;
        final byTime = second.createdAt.compareTo(first.createdAt);
        if (byTime != 0) return byTime;
        // Keep stock shortcut priority when alerts have the same timestamp.
        if (focus != null) {
          final firstMatches = first.condition?.kind == focus;
          final secondMatches = second.condition?.kind == focus;
          if (firstMatches != secondMatches) return firstMatches ? -1 : 1;
        }
        return leftIndex.compareTo(rightIndex);
      });
    final today = service.now().toLocal();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final groups = {
      for (final day in _NotificationDay.values) day: <AppNotification>[],
    };
    for (final (_, entry) in entries) {
      final local = entry.createdAt.toLocal();
      final day = DateUtils.isSameDay(local, today)
          ? _NotificationDay.today
          : DateUtils.isSameDay(local, yesterday)
          ? _NotificationDay.yesterday
          : _NotificationDay.earlier;
      groups[day]!.add(entry);
    }
    final colors = Theme.of(context).colorScheme;
    final accent = colors.brightness == Brightness.dark
        ? colors.primary
        : AppBrandColors.cinnamon;
    final count = MaterialLocalizations.of(context).formatDecimal(unread);
    final unreadLabel = ms ? '$count belum dibaca' : '$count unread';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                unreadLabel,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(fontSize: 11),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButtonTheme(
                  data: TextButtonThemeData(
                    style: TextButton.styleFrom(
                      textStyle: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontSize: 11, fontWeight: FontWeight.w400),
                    ),
                  ),
                  child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: accent),
                    onPressed: unread == 0 || _reading
                        ? null
                        : () => _read(revision),
                    child: Text(
                      ms ? 'Tandakan semua dibaca' : 'Mark all as read',
                      textAlign: TextAlign.end,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_readFailed || service.hasError)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                ms
                    ? 'Perubahan pemberitahuan tidak dapat disimpan. Cuba lagi.'
                    : 'Notification changes could not be saved. Try again.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ),
          ),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Text(
              ms ? 'Tiada pemberitahuan.' : 'No notifications yet.',
              textAlign: TextAlign.center,
            ),
          ),
        for (final group in groups.entries)
          if (group.value.isNotEmpty) ...[
            _heading(switch (group.key) {
              _NotificationDay.today => ms ? 'Hari ini' : 'Today',
              _NotificationDay.yesterday => ms ? 'Semalam' : 'Yesterday',
              _NotificationDay.earlier => ms ? 'Terdahulu' : 'Earlier',
            }),
            _CompactNotificationGroup(
              key: ValueKey('notification-group-${group.key.name}'),
              count: group.value.length,
              ms: ms,
              accent: accent,
              color: colors.brightness == Brightness.dark
                  ? const Color(0xFF29292B)
                  : AppColors.card,
              rowBuilder: (index) => _notificationRow(
                group.value[index],
                revision,
                accent,
                showDate: group.key == _NotificationDay.earlier,
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _heading(String text) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontSize: 13,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );

  Widget _status(String message, {bool retry = false}) => ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.all(24),
    children: [
      Text(message, textAlign: TextAlign.center),
      if (retry)
        TextButton(
          onPressed: _retry,
          child: Text(_ms ? 'Cuba lagi' : 'Retry notifications'),
        ),
    ],
  );

  Widget _notificationRow(
    AppNotification entry,
    int revision,
    Color accent, {
    required bool showDate,
  }) {
    final local = entry.createdAt.toLocal();
    final localizations = MaterialLocalizations.of(context);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final timestamp = showDate
        ? '${localizations.formatShortDate(local)} · $time'
        : time;
    final condition = entry.condition;
    final item = _items?[condition?.itemId];
    final kind = condition?.kind;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final urgent = entry.priority == NotificationPriority.high;
    final iconColor = urgent
        ? (dark ? AppDarkColors.error : AppColors.danger)
        : (dark ? AppDarkColors.warning : AppColors.warning);
    final iconBackground = urgent
        ? (dark ? AppDarkColors.errorSurface : AppColors.dangerSurface)
        : (dark ? AppDarkColors.warningSurface : AppColors.warningSurface);
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final description = item == null || kind == null
        ? [entry.message]
        : _itemDescription(item, kind, condition?.expiry);
    final title =
        item?.name ??
        switch (kind) {
          NotificationKind.lowStock => _ms ? 'Stok rendah' : 'Low stock',
          NotificationKind.outOfStock => _ms ? 'Stok habis' : 'Out of stock',
          NotificationKind.nearExpiry => _ms ? 'Hampir luput' : 'Near expiry',
          NotificationKind.expired => _ms ? 'Sudah luput' : 'Expired item',
          null => entry.title,
        };

    return Semantics(
      key: ValueKey(entry.id),
      value: entry.isRead
          ? (_ms ? 'Dibaca' : 'Read')
          : (_ms ? 'Belum dibaca' : 'Unread'),
      child: InkWell(
        onTap: _reading || (entry.isRead && item == null)
            ? null
            : () => _read(revision, id: entry.id),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: iconBackground,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  switch (kind) {
                    NotificationKind.lowStock => Icons.inventory_2_outlined,
                    NotificationKind.outOfStock =>
                      Icons.remove_shopping_cart_outlined,
                    NotificationKind.expired => Icons.event_busy_outlined,
                    _ => Icons.event_outlined,
                  },
                  size: 18,
                  color: iconColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CatalogIngredientText(
                      item,
                      fallback: title,
                      style: text.titleSmall?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    for (final line in description)
                      Text(
                        line,
                        style: text.bodySmall?.copyWith(
                          fontSize: 12,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    Text(
                      timestamp,
                      style: text.bodySmall?.copyWith(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 30,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 7,
                      child: entry.isRead
                          ? null
                          : DecoratedBox(
                              key: ValueKey('unread-${entry.id}'),
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                    ),
                    if (item != null)
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _itemDescription(
    InventoryItem item,
    NotificationKind kind,
    DateTime? expiry,
  ) {
    final ms = _ms;
    final now = widget.notifications!.now();
    if (!kind.isStock) {
      final currentDate = InventoryExpiryPolicy.calendarDate(item.expiryDate);
      if (expiry == null || expiry == currentDate) {
        return [_expiryLabel(item.expiryDate, now)];
      }
      final date = MaterialLocalizations.of(context).formatMediumDate(expiry);
      return [ms ? 'Tarikh luput direkodkan: $date' : 'Recorded expiry: $date'];
    }

    final quantity = MaterialLocalizations.of(
      context,
    ).formatDecimal(item.quantity);
    final amount = '$quantity ${item.unit}';
    final stock = LowStockPolicy.attention(item);
    final stockLabel = switch ((kind, stock)) {
      (NotificationKind.lowStock, StockAttention.lowStock) =>
        ms ? 'Stok rendah: baki $amount' : 'Low stock: $amount left',
      (NotificationKind.outOfStock, StockAttention.outOfStock) =>
        ms ? 'Stok habis: $amount' : 'Out of stock: $amount',
      (NotificationKind.outOfStock, _) =>
        ms
            ? 'Amaran stok habis. Stok semasa: $amount'
            : 'Out-of-stock alert. Current stock: $amount',
      _ =>
        ms
            ? 'Amaran stok rendah. Stok semasa: $amount'
            : 'Low-stock alert. Current stock: $amount',
    };
    return [
      stockLabel,
      if (InventoryExpiryPolicy.daysUntil(item.expiryDate, now: now) <=
          InventoryExpiryPolicy.nearExpiryDays)
        _expiryLabel(item.expiryDate, now),
    ];
  }

  String _expiryLabel(DateTime date, DateTime now) {
    if (!_ms) return InventoryExpiryPolicy.label(date, now: now);
    final days = InventoryExpiryPolicy.daysUntil(date, now: now);
    if (days == -1) return 'Luput semalam';
    if (days < 0) return 'Luput ${days.abs()} hari lalu';
    if (days == 0) return 'Luput hari ini';
    if (days == 1) return 'Luput esok';
    return 'Luput dalam $days hari';
  }
}

class _CompactNotificationGroup extends StatefulWidget {
  const _CompactNotificationGroup({
    super.key,
    required this.count,
    required this.ms,
    required this.accent,
    required this.color,
    required this.rowBuilder,
  });

  final int count;
  final bool ms;
  final Color accent;
  final Color color;
  final Widget Function(int) rowBuilder;

  @override
  State<_CompactNotificationGroup> createState() =>
      _CompactNotificationGroupState();
}

class _CompactNotificationGroupState extends State<_CompactNotificationGroup> {
  bool _expanded = false;
  static const int _previewCount = 4;

  @override
  Widget build(BuildContext context) {
    final visible = _expanded || widget.count <= _previewCount
        ? widget.count
        : _previewCount;
    final remaining = widget.count - _previewCount;
    final countLabel = MaterialLocalizations.of(
      context,
    ).formatDecimal(remaining);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < visible; index++) ...[
          if (index > 0) const SizedBox(height: 5),
          Material(
            color: widget.color,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
              side: Theme.of(context).brightness == Brightness.light
                  ? const BorderSide(color: AppColors.cardBorder)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: widget.rowBuilder(index),
          ),
        ],
        if (widget.count > _previewCount)
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: widget.accent,
              minimumSize: const Size(48, 48),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            onPressed: () => setState(() => _expanded = !_expanded),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    _expanded
                        ? (widget.ms ? 'Lihat kurang' : 'Show less')
                        : (widget.ms
                              ? 'Lihat $countLabel lagi'
                              : 'View $countLabel more'),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 16,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
