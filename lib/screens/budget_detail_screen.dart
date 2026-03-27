import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

class BudgetDetailScreen extends StatelessWidget {
  final String category;
  final double totalMoney;
  final double spent;

  const BudgetDetailScreen({
    super.key,
    required this.category,
    required this.totalMoney,
    required this.spent,
  });

  @override
  Widget build(BuildContext context) {
    double remaining = totalMoney - spent;
    final l = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(category)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.totalMoney(totalMoney.toString()), style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            Text(l.spentOnCategory(category, spent.toString()), style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            Text(l.remainingAmount(remaining.toString()), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
