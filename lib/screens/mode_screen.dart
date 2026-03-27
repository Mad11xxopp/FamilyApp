import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../settings_notifier.dart';

class ModeScreen extends StatelessWidget {
  const ModeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.selectMode)),
      body: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeNotifier,
        builder: (context, currentTheme, _) {
          return SwitchListTile(
            title: Text(l.darkMode),
            value: currentTheme == ThemeMode.dark,
            onChanged: (val) {
              themeNotifier.value = val ? ThemeMode.dark : ThemeMode.light;
            },
          );
        },
      ),
    );
  }
}
