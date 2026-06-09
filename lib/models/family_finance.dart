import 'allowance.dart';
import 'chore.dart';
import 'expense.dart';

const financeExpenseCategories = [
  'school',
  'medicine',
  'food',
  'transport',
  'activities/clubs',
  'other',
];

class FamilyBalance {
  final int? id;
  final int familyId;
  final double amount;
  final String currency;
  final DateTime createdAt;
  final DateTime updatedAt;

  const FamilyBalance({
    this.id,
    required this.familyId,
    required this.amount,
    this.currency = 'KZT',
    required this.createdAt,
    required this.updatedAt,
  });

  factory FamilyBalance.fromMap(Map<String, dynamic> map) => FamilyBalance(
    id: (map['id'] as num?)?.toInt(),
    familyId: (map['family_id'] as num).toInt(),
    amount: (map['amount'] as num).toDouble(),
    currency: map['currency'] as String? ?? 'KZT',
    createdAt: _parseDate(map['created_at']),
    updatedAt: _parseDate(map['updated_at']),
  );
}

class BalanceTransaction {
  final int? id;
  final int familyId;
  final String type;
  final double amount;
  final double balanceAfter;
  final String? description;
  final DateTime createdAt;

  const BalanceTransaction({
    this.id,
    required this.familyId,
    required this.type,
    required this.amount,
    required this.balanceAfter,
    this.description,
    required this.createdAt,
  });

  factory BalanceTransaction.fromMap(Map<String, dynamic> map) =>
      BalanceTransaction(
        id: (map['id'] as num?)?.toInt(),
        familyId: (map['family_id'] as num).toInt(),
        type: map['type'] as String,
        amount: (map['amount'] as num).toDouble(),
        balanceAfter: (map['balance_after'] as num).toDouble(),
        description: map['description'] as String?,
        createdAt: _parseDate(map['created_at']),
      );
}

enum BudgetHealth { safe, risk, notEnough }

class BudgetForecast {
  final double currentBalance;
  final double plannedExpenses;
  final double allowances;
  final double recurringExpenses;
  final double projectedBalance;
  final BudgetHealth health;

  const BudgetForecast({
    required this.currentBalance,
    required this.plannedExpenses,
    required this.allowances,
    required this.recurringExpenses,
    required this.projectedBalance,
    required this.health,
  });

  String get label {
    switch (health) {
      case BudgetHealth.safe:
        return 'Budget is safe';
      case BudgetHealth.risk:
        return 'Budget is at risk';
      case BudgetHealth.notEnough:
        return 'Budget will not be enough';
    }
  }
}

class ChildLimitStatus {
  final int childId;
  final String childName;
  final double limit;
  final double used;

  const ChildLimitStatus({
    required this.childId,
    required this.childName,
    required this.limit,
    required this.used,
  });

  double get remaining => limit - used;
  bool get isExceeded => limit > 0 && used > limit;
  double get usageRatio => limit <= 0 ? 0 : (used / limit).clamp(0.0, 1.0);
}

class AllowanceWhatIfResult {
  final double amountPerChild;
  final int childCount;
  final double totalAllowanceCost;
  final double remainingFamilyBalance;

  const AllowanceWhatIfResult({
    required this.amountPerChild,
    required this.childCount,
    required this.totalAllowanceCost,
    required this.remainingFamilyBalance,
  });

  bool get canAfford => remainingFamilyBalance >= 0;

  String get warningMessage =>
      canAfford
          ? 'Family budget can handle this allowance.'
          : 'Family budget is not enough for this allowance.';
}

class PendingChoreReward {
  final Chore chore;
  final String childName;

  const PendingChoreReward({required this.chore, required this.childName});
}

class FamilyFinanceSummary {
  final FamilyBalance? balance;
  final List<Expense> expenses;
  final List<Allowance> allowances;
  final List<BalanceTransaction> balanceHistory;
  final List<ChildLimitStatus> childLimits;
  final List<PendingChoreReward> pendingChoreRewards;
  final BudgetForecast forecast;

  const FamilyFinanceSummary({
    required this.balance,
    required this.expenses,
    required this.allowances,
    required this.balanceHistory,
    required this.childLimits,
    required this.pendingChoreRewards,
    required this.forecast,
  });

  bool get hasBalance => balance != null;
  double get currentBalance => balance?.amount ?? 0;
}

DateTime _parseDate(Object? value) {
  return DateTime.tryParse(value?.toString() ?? '') ?? DateTime.now();
}
