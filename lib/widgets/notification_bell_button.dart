import 'package:flutter/material.dart';

import '../core/constants.dart';
import 'notification_center_sheet.dart';
import 'service_scope.dart';

class NotificationBellButton extends StatelessWidget {
  final Color? color;

  const NotificationBellButton({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final locator = ServiceScope.of(context);
    if (!locator.roles.can(Permission.viewNotifications)) {
      return const SizedBox.shrink();
    }

    final manager = locator.notificationManager;
    return AnimatedBuilder(
      animation: manager,
      builder: (context, _) {
        final count = manager.unreadCount;
        return SizedBox(
          width: 52,
          child: Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                tooltip: 'Notifications',
                icon: Icon(Icons.notifications_outlined, color: color),
                onPressed: () => showNotificationCenter(context),
              ),
              if (count > 0)
                Positioned(top: 7, right: 8, child: _Badge(count: count)),
            ],
          ),
        );
      },
    );
  }
}

class _Badge extends StatelessWidget {
  final int count;

  const _Badge({required this.count});

  @override
  Widget build(BuildContext context) {
    final text = count > 99 ? '99+' : '$count';
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: Colors.redAccent,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).colorScheme.surface),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
