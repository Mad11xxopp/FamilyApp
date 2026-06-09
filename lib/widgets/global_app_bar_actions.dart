import 'package:flutter/material.dart';

import '../screens/settings_screen.dart';
import 'notification_bell_button.dart';

class GlobalAppBarActions extends StatelessWidget {
  final Color? color;
  final bool showSettings;

  const GlobalAppBarActions({super.key, this.color, this.showSettings = true});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NotificationBellButton(color: color),
        if (showSettings)
          IconButton(
            tooltip: 'Settings',
            icon: Icon(Icons.settings_outlined, color: color),
            onPressed:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
          ),
      ],
    );
  }
}
