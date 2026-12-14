import 'package:velora/logic/inventory_quantity_display.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../logic/inventory_expiry_policy.dart';
import '../../logic/low_stock_policy.dart';
import '../../models/inventory_item.dart';
import '../../services/workspace_session.dart';
import 'app_notification.dart';

/// Device-local history. Inventory remains the canonical source of alerts.
/// No global Firestore collection or notification writes are required.
class NotificationService extends ChangeNotifier {
  final WorkspaceSession session;
  final bool Function() isCurrent;
  final Future<SharedPreferences> Function() preferences;
  final DateTime Function() now;
  final Future<void> Function()? deliver;

  NotificationService({
    required this.session,
    required this.isCurrent,
    this.preferences = SharedPreferences.getInstance,
    this.now = DateTime.now,
    this.deliver,
  });

  static const historyLimit = 50;

  Future<void> _tail = Future<void>.value();
  SharedPreferences? _prefs;
  bool _closed = false;
  bool _ready = false;
  bool _error = false;
  bool _stock = true;
  bool _expiry = true;
  Set<String> _active = {};
  List<AppNotification> _history = [];

  bool get canAccess => !_closed && session.isActive && isCurrent();
  bool get ready => _ready;
  bool get hasError => _error;
  bool get stockEnabled => _stock;
  bool get expiryEnabled => _expiry;

  List<AppNotification> get history =>
      canAccess ? List<AppNotification>.unmodifiable(_history) : const [];

  int get unreadCount => history.where((item) => !item.isRead).length;

  String get storageKey =>
      'velora.notifications.v1.${base64Url.encode(utf8.encode(jsonEncode(['velora-73222', session.uid, session.cafeId, session.membershipGeneration])))}';

  Future<void> _enqueue(Future<void> Function() action) {
    final next = _tail.then((_) async {
      if (!canAccess) return;
      try {
        await _load();
        if (!canAccess) return;
        await action();
        _error = false;
      } catch (_) {
        _error = true;
      } finally {
        if (!_closed) notifyListeners();
      }
    });
    _tail = next;
    return next;
  }

  Future<void> load() => _enqueue(() async {});

  Future<void> _load() async {
    if (_ready) return;
    final prefs = await preferences();
    if (!canAccess) return;

    final raw = prefs.getString(storageKey);

    if (raw != null) {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final active = (data['active'] as List).cast<String>().toSet();
      final entries = (data['history'] as List)
          .map((value) {
            final item = value as Map<String, dynamic>;
            return AppNotification(
              id: item['id'] as String,
              title: item['title'] as String,
              message: item['message'] as String,
              createdAt: DateTime.parse(item['createdAt'] as String),
              priority: NotificationPriority.values.byName(
                item['priority'] as String,
              ),
              isRead: item['isRead'] as bool,
            );
          })
          .take(historyLimit)
          .toList();

      final stock = data['stock'] as bool;
      final expiry = data['expiry'] as bool;

      _active = active;
      _history = entries;
      _stock = stock;
      _expiry = expiry;
    }

    _prefs = prefs;
    _ready = true;
  }

  Future<bool> _commit({
    Set<String>? active,
    List<AppNotification>? history,
    bool? stock,
    bool? expiry,
  }) async {
    if (!canAccess || !_ready) return false;

    final nextActive = active ?? _active;
    final nextHistory = history ?? _history;
    final nextStock = stock ?? _stock;
    final nextExpiry = expiry ?? _expiry;

    final saved = await _prefs!.setString(
      storageKey,
      jsonEncode({
        'active': nextActive.toList(),
        'stock': nextStock,
        'expiry': nextExpiry,
        'history': nextHistory
            .map(
              (item) => {
                'id': item.id,
                'title': item.title,
                'message': item.message,
                'createdAt': item.createdAt.toIso8601String(),
                'priority': item.priority.name,
                'isRead': item.isRead,
              },
            )
            .toList(),
      }),
    );

    if (!saved) throw StateError('Local notification storage unavailable.');
    if (!canAccess) return false;

    _active = nextActive;
    _history = nextHistory;
    _stock = nextStock;
    _expiry = nextExpiry;
    return true;
  }

  Future<void> setStockEnabled(bool value) => _enqueue(() async {
    await _commit(stock: value);
  });

  Future<void> setExpiryEnabled(bool value) => _enqueue(() async {
    await _commit(expiry: value);
  });

  Future<bool> markAllRead() => _markRead();

  Future<bool> markRead(String id) => _markRead(id: id);

  Future<bool> _markRead({String? id}) async {
    final revision = session.authorityRevision;
    var saved = false;
    await _enqueue(() async {
      if (session.authorityRevision != revision) return;
      final matching = _history.where((item) => id == null || item.id == id);
      if (id != null && matching.isEmpty) return;
      if (matching.every((item) => item.isRead)) {
        saved = true;
        return;
      }
      saved = await _commit(
        history: [
          for (final item in _history)
            if (!item.isRead && (id == null || item.id == id))
              item.copyWith(isRead: true)
            else
              item,
        ],
      );
    });
    return saved && canAccess && session.authorityRevision == revision;
  }

  Future<void> toggleRead(String id) => _enqueue(() async {
    await _commit(
      history: _history
          .map(
            (item) =>
                item.id == id ? item.copyWith(isRead: !item.isRead) : item,
          )
          .toList(),
    );
  });

  Future<void> clearHistory() => _enqueue(() async {
    // Keep active condition keys so clearing history cannot replay alerts.
    await _commit(history: []);
  });

  Future<void> observe(List<InventoryItem> items, {bool Function()? isFresh}) {
    final captured = List<InventoryItem>.of(items);
    bool current() => canAccess && (isFresh?.call() ?? true);

    return _enqueue(() async {
      if (!current()) return;

      final timestamp = now();
      final active = <String>{};
      final entries = <AppNotification>[];
      var shouldNotify = false;

      void addCondition(
        String key,
        String title,
        String message,
        NotificationPriority priority,
        bool enabled,
      ) {
        if (!active.add(key) || _active.contains(key)) return;

        entries.add(
          AppNotification(
            id: '${timestamp.microsecondsSinceEpoch}:${entries.length}:$key',
            title: title,
            message: message,
            createdAt: timestamp,
            priority: priority,
            isRead: false,
          ),
        );

        shouldNotify = shouldNotify || enabled;
      }

      for (final item in captured) {
        if (item.isArchived) continue;

        final stock = LowStockPolicy.attention(item);

        if (stock != null) {
          final out = stock == StockAttention.outOfStock;
          addCondition(
            jsonEncode([item.id, 'stock', stock.name]),
            stock.label,
            out
                ? '${item.name} is out of stock.'
                : '${item.name}: ${inventoryQuantityDisplay(item.quantity, item.unit)} left.',
            out ? NotificationPriority.high : NotificationPriority.medium,
            _stock,
          );
        }

        final expired = InventoryExpiryPolicy.isExpired(
          item.expiryDate,
          now: timestamp,
        );
        final near = InventoryExpiryPolicy.isNearExpiry(
          item.expiryDate,
          now: timestamp,
        );

        if (expired || near) {
          addCondition(
            jsonEncode([
              item.id,
              expired ? 'expired' : 'near-expiry',
              InventoryExpiryPolicy.calendarDate(
                item.expiryDate,
              ).toIso8601String(),
            ]),
            expired ? 'Expired Item' : 'Near Expiry',
            '${item.name}: ${InventoryExpiryPolicy.label(item.expiryDate, now: timestamp)}.',
            expired ? NotificationPriority.high : NotificationPriority.medium,
            _expiry,
          );
        }
      }

      if (!current()) return;

      if (entries.isEmpty && setEquals(active, _active)) return;

      final saved = await _commit(
        active: active,
        history: [...entries.reversed, ..._history].take(historyLimit).toList(),
      );

      if (!saved || !current() || !shouldNotify) return;

      try {
        // Optional injected observer for regression tests.
        // The application no longer delivers OS notifications.
        if (deliver != null) {
          await deliver!();
        }
      } catch (_) {
        // Optional OS delivery cannot invalidate the stored history.
      }
    });
  }

  @override
  void dispose() {
    _closed = true;
    _history = [];
    _active = {};
    super.dispose();
  }
}
