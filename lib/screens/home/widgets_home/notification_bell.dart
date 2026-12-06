import 'package:flutter/material.dart';

/// Safe bell shell. Notification history stays disabled until it is scoped.
class NotificationBell extends StatelessWidget {
  final VoidCallback? onTap;

  final int unreadCount;

  const NotificationBell({super.key, this.onTap, this.unreadCount = 0});

  void _handleTap(BuildContext context) {
    final callback = onTap;
    if (callback != null) {
      callback();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Notification history is unavailable until secure workspace notifications are enabled.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Alerts',
    child: Semantics(
      button: true,
      label: 'Alerts',
      child: InkWell(
        onTap: () => _handleTap(context),
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: 48,
          width: 48,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Center(
            child: Badge(
              key: const ValueKey('notification-unread-badge'),
              isLabelVisible: unreadCount > 0,
              label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
              child: Icon(
                Icons.notifications_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
