import 'dart:async';

import 'package:flutter/material.dart';

import 'notification_service.dart';

class NotificationHistoryPage extends StatelessWidget {
  final NotificationService service;
  final VoidCallback? onViewAlerts;

  const NotificationHistoryPage({
    super.key,
    required this.service,
    this.onViewAlerts,
  });

  Future<void> _clear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text(
          'This removes notification history on this device only. '
          'Inventory and current alerts will not change.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted && service.canAccess) {
      await service.clearHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([service, service.session]),
          builder: (context, _) {
            if (!service.canAccess) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Notification history requires verified workspace access.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (!service.ready || service.hasError) {
              return Center(
                child: service.hasError
                    ? TextButton.icon(
                        onPressed: () => unawaited(service.load()),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry notifications'),
                      )
                    : const CircularProgressIndicator(),
              );
            }

            final history = service.history;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                  children: [
                    Text(
                      'Notification preferences',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Control Android alerts on this device. '
                      'Inventory alerts and history remain available.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Column(
                        children: [
                          SwitchListTile(
                            title: const Text('Low Stock & Out of Stock'),
                            secondary: const Icon(Icons.inventory_2_outlined),
                            value: service.stockEnabled,
                            onChanged: (value) =>
                                unawaited(service.setStockEnabled(value)),
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            title: const Text('Near Expiry & Expired'),
                            secondary: const Icon(Icons.event_busy_outlined),
                            value: service.expiryEnabled,
                            onChanged: (value) =>
                                unawaited(service.setExpiryEnabled(value)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Alerts are checked while VELORA is active. '
                      'Android notification permission is required.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Notification history',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text('${service.unreadCount} unread'),
                    if (onViewAlerts != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: service.canAccess ? onViewAlerts : null,
                          icon: const Icon(Icons.warning_amber_rounded),
                          label: const Text('View Active Alerts'),
                        ),
                      ),
                    if (history.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () => unawaited(service.markAllRead()),
                            child: const Text('Read all'),
                          ),
                          TextButton(
                            onPressed: () => unawaited(_clear(context)),
                            child: const Text('Clear history'),
                          ),
                        ],
                      ),
                    if (history.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Column(
                          children: [
                            Icon(Icons.notifications_none, size: 32),
                            SizedBox(height: 12),
                            Text('No notifications yet'),
                            SizedBox(height: 6),
                            Text(
                              'New inventory alerts will appear here.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    for (final item in history)
                      Card(
                        margin: const EdgeInsets.only(top: 12),
                        child: ListTile(
                          leading: Icon(
                            item.isRead
                                ? Icons.notifications_none
                                : Icons.notifications_active_outlined,
                            color: item.isRead
                                ? colors.onSurfaceVariant
                                : colors.primary,
                          ),
                          title: Text(
                            item.title,
                            style: TextStyle(
                              fontWeight: item.isRead
                                  ? FontWeight.w400
                                  : FontWeight.w600,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.message),
                              const SizedBox(height: 6),
                              Text(
                                '${MaterialLocalizations.of(context).formatMediumDate(item.createdAt.toLocal())} '
                                '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(item.createdAt.toLocal()))}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                          trailing: Tooltip(
                            message: item.isRead ? 'Mark unread' : 'Mark read',
                            child: Checkbox(
                              value: item.isRead,
                              semanticLabel: item.isRead
                                  ? 'Mark unread'
                                  : 'Mark read',
                              onChanged: (_) =>
                                  unawaited(service.toggleRead(item.id)),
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
    );
  }
}
