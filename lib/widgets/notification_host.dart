import 'package:flutter/material.dart';

import '../models/notification_event.dart';
import '../services/notification_manager.dart';
import 'notification_center_sheet.dart';
import 'service_scope.dart';

class NotificationHost extends StatefulWidget {
  final Widget child;

  const NotificationHost({super.key, required this.child});

  @override
  State<NotificationHost> createState() => _NotificationHostState();
}

class _NotificationHostState extends State<NotificationHost> {
  NotificationManager? _manager;
  int? _lastEventId;
  DateTime? _lastEventCreatedAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final manager = ServiceScope.of(context).notificationManager;
    if (_manager == manager) return;
    _manager?.foregroundEvent.removeListener(_onForegroundEvent);
    _manager = manager;
    _manager?.foregroundEvent.addListener(_onForegroundEvent);
  }

  @override
  void dispose() {
    _manager?.foregroundEvent.removeListener(_onForegroundEvent);
    super.dispose();
  }

  void _onForegroundEvent() {
    final event = _manager?.foregroundEvent.value;
    if (event == null || _isDuplicate(event)) return;

    _lastEventId = event.id;
    _lastEventCreatedAt = event.createdAt;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(event.title),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Open',
            onPressed: () => showNotificationCenter(context),
          ),
        ),
      );
    });
  }

  bool _isDuplicate(NotificationEvent event) {
    if (event.id != null && event.id == _lastEventId) return true;
    return event.createdAt == _lastEventCreatedAt;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
