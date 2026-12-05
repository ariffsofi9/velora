import 'package:flutter/material.dart';

import 'notification_history_page.dart';
import 'notification_service.dart';

/// A notification destination must receive its verified workspace service.
class NotificationPage extends StatelessWidget {
  final NotificationService service;

  const NotificationPage({super.key, required this.service});

  @override
  Widget build(BuildContext context) =>
      NotificationHistoryPage(service: service);
}
