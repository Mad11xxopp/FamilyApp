import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../settings_notifier.dart';

class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key});

  static const _languages = [
    _LangOption('English', Locale('en')),
    _LangOption('Русский', Locale('ru')),
    _LangOption('Қазақша', Locale('kk')),
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.selectLanguage),
        backgroundColor: Colors.teal,
      ),
      body: ValueListenableBuilder<Locale>(
        valueListenable: localeNotifier,
        builder: (context, currentLocale, _) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: _languages.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final lang = _languages[index];
              final selected =
                  lang.locale.languageCode == currentLocale.languageCode;

              return ListTile(
                title: Text(lang.label),
                trailing:
                    selected
                        ? const Icon(Icons.check_circle, color: Colors.teal)
                        : const Icon(Icons.circle_outlined),
                onTap: () => setLocale(lang.locale),
              );
            },
          );
        },
      ),
    );
  }
}

class _LangOption {
  final String label;
  final Locale locale;

  const _LangOption(this.label, this.locale);
}
