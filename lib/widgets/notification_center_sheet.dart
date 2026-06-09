import 'package:flutter/material.dart';

import '../models/notification_event.dart';
import '../models/notification_reminder.dart';
import '../services/notification_manager.dart';
import 'notification_preferences_sheet.dart';
import 'service_scope.dart';

Future<void> showNotificationCenter(BuildContext context) async {
  final locator = ServiceScope.read(context);
  final manager = locator.notificationManager;
  await locator.pushNotificationService.syncNotificationCenter();
  await manager.refresh();
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _NotificationCenterSheet(manager: manager),
  );
}

class _NotificationCenterSheet extends StatelessWidget {
  final NotificationManager manager;

  const _NotificationCenterSheet({required this.manager});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: AnimatedBuilder(
          animation: manager,
          builder: (context, _) {
            final events = manager.events;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Notification center',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              '${manager.unreadCount} unread',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed:
                            manager.unreadCount == 0
                                ? null
                                : manager.markAllAsRead,
                        child: const Text('Mark read'),
                      ),
                      IconButton(
                        tooltip: 'Notification preferences',
                        icon: const Icon(Icons.tune),
                        onPressed:
                            () => showNotificationPreferencesSheet(
                              context,
                              manager: manager,
                            ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child:
                      events.isEmpty
                          ? const _EmptyNotifications()
                          : ListView.separated(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            itemCount: events.length,
                            separatorBuilder:
                                (_, __) => const Divider(height: 1),
                            itemBuilder:
                                (context, index) => _NotificationTile(
                                  event: events[index],
                                  manager: manager,
                                ),
                          ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationEvent event;
  final NotificationManager manager;

  const _NotificationTile({required this.event, required this.manager});

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(event.category);
    final key = ValueKey('${event.id ?? event.createdAt.toIso8601String()}');
    return Dismissible(
      key: key,
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: Colors.redAccent,
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) => manager.dismiss(event),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(_iconFor(event.category), color: color),
        ),
        title: Text(
          event.title,
          style: TextStyle(
            fontWeight: event.isRead ? FontWeight.w500 : FontWeight.w800,
          ),
        ),
        subtitle: Text(
          [
            if (event.message != null && event.message!.trim().isNotEmpty)
              event.message!.trim(),
            _formatDate(event.createdAt),
          ].join('\n'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing:
            event.isRead
                ? null
                : Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                ),
        onTap: () => manager.markAsRead(event),
      ),
    );
  }

  IconData _iconFor(ReminderType type) {
    switch (type) {
      case ReminderType.event:
        return Icons.event_available;
      case ReminderType.medication:
        return Icons.medication;
      case ReminderType.chore:
        return Icons.check_circle_outline;
      case ReminderType.shopping:
        return Icons.shopping_cart_outlined;
      case ReminderType.document:
        return Icons.folder_shared_outlined;
      case ReminderType.allowance:
        return Icons.savings_outlined;
      case ReminderType.general:
        return Icons.notifications_outlined;
    }
  }

  Color _colorFor(ReminderType type) {
    switch (type) {
      case ReminderType.event:
        return Colors.blue;
      case ReminderType.medication:
        return Colors.red;
      case ReminderType.chore:
        return Colors.indigo;
      case ReminderType.shopping:
        return Colors.orange;
      case ReminderType.document:
        return Colors.purple;
      case ReminderType.allowance:
        return Colors.green;
      case ReminderType.general:
        return Colors.teal;
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes} min ago';
    if (diff.inDays < 1) return '${diff.inHours} h ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}

class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none,
              size: 44,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              'No recent notifications',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}
