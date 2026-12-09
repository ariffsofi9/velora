import 'package:flutter/material.dart';

import 'notification_history_page.dart';
import 'notification_service.dart';

/// A notification destination must receive its verified workspace service.
class NotificationPage extends StatelessWidget {
  final NotificationService service;
  final VoidCallback? onViewAlerts;

  const NotificationPage({super.key, required this.service, this.onViewAlerts});

  @override
  Widget build(BuildContext context) =>
      NotificationHistoryPage(service: service, onViewAlerts: onViewAlerts);
}
