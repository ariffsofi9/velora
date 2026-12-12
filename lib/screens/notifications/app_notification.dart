import 'dart:convert';

enum NotificationPriority { high, medium, low }

enum NotificationKind {
  lowStock,
  outOfStock,
  nearExpiry,
  expired;

  bool get isStock => this == lowStock || this == outOfStock;
}

class AppNotification {
  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final NotificationPriority priority;
  final bool isRead;

  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    required this.priority,
    required this.isRead,
  });

  // The existing ID ends with the JSON condition key used for deduplication.
  ({String itemId, NotificationKind kind, DateTime? expiry})? get condition {
    final prefix = RegExp(r'^-?\d+:\d+:').firstMatch(id);
    if (prefix == null) return null;
    try {
      final key = jsonDecode(id.substring(prefix.end));
      if (key case [final String itemId, 'stock', final String stock]) {
        final kind = switch (stock) {
          'lowStock' => NotificationKind.lowStock,
          'outOfStock' => NotificationKind.outOfStock,
          _ => null,
        };
        if (kind != null) return (itemId: itemId, kind: kind, expiry: null);
      }
      if (key case [
        final String itemId,
        final String type,
        final String date,
      ]) {
        final kind = switch (type) {
          'near-expiry' => NotificationKind.nearExpiry,
          'expired' => NotificationKind.expired,
          _ => null,
        };
        final expiry = DateTime.tryParse(date);
        if (kind != null && expiry != null) {
          return (itemId: itemId, kind: kind, expiry: expiry);
        }
      }
    } on FormatException {
      // Keep the stored description available even if it lacks a usable link.
    }
    return null;
  }

  AppNotification copyWith({
    String? id,
    String? title,
    String? message,
    DateTime? createdAt,
    NotificationPriority? priority,
    bool? isRead,
  }) {
    return AppNotification(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      createdAt: createdAt ?? this.createdAt,
      priority: priority ?? this.priority,
      isRead: isRead ?? this.isRead,
    );
  }
}
