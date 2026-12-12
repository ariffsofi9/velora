import 'package:flutter/material.dart';

/// In-app alerts navigation.
class NotificationBell extends StatelessWidget {
  final VoidCallback? onTap;

  final int unreadCount;
  final bool compact;

  const NotificationBell({
    super.key,
    this.onTap,
    this.unreadCount = 0,
    this.compact = false,
  });

  void _handleTap(BuildContext context) {
    final callback = onTap;
    if (callback != null) {
      callback();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          Localizations.localeOf(context).languageCode == 'ms'
              ? 'Pemberitahuan tidak tersedia buat masa ini.'
              : 'Notifications are unavailable right now.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = Localizations.localeOf(context).languageCode == 'ms'
        ? 'Pemberitahuan'
        : 'Notifications';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: () => _handleTap(context),
          borderRadius: BorderRadius.circular(999),
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Container(
                width: compact ? 30 : 48,
                height: compact ? 30 : 48,
                decoration: BoxDecoration(
                  color: compact ? Colors.transparent : colors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: compact && colors.brightness == Brightness.dark
                        ? const Color(0xFF545457)
                        : colors.outlineVariant,
                  ),
                ),
                child: Center(
                  child: Badge(
                    key: const ValueKey('notification-unread-badge'),
                    isLabelVisible: unreadCount > 0,
                    label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
                    child: Icon(
                      compact
                          ? Icons.notifications_none_rounded
                          : Icons.notifications_rounded,
                      size: compact ? 18 : null,
                      color: !compact
                          ? colors.primary
                          : colors.brightness == Brightness.dark
                          ? const Color(0xFFC9C9CC)
                          : const Color(0xFF55555A),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
