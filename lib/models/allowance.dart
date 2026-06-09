/// Allowance model: represents pocket money for a child
class Allowance {
  final int id;

  /// Child who receives the allowance
  final int childId;

  /// Parent managing the allowance
  final int parentId;

  /// Weekly allowance amount
  final double weeklyAmount;

  /// Monthly spending cap. 0 means unlimited.
  final double monthlySpendingLimit;

  /// Per-transaction spending cap. 0 means unlimited.
  final double singleTransactionLimit;

  /// Current balance
  final double currentBalance;

  /// Total earned this month (from chores + credits)
  final double monthEarned;

  /// Total spent this month (expenses + debits)
  final double monthSpent;

  /// Last time allowance was automatically credited (ISO string)
  final String? lastCredited;

  final String createdAt;
  final String updatedAt;

  Allowance({
    required this.id,
    required this.childId,
    required this.parentId,
    required this.weeklyAmount,
    this.monthlySpendingLimit = 0,
    this.singleTransactionLimit = 0,
    required this.currentBalance,
    required this.monthEarned,
    required this.monthSpent,
    this.lastCredited,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Spending cap used for month progress. Falls back to weekly allowance.
  double get activeSpendingLimit =>
      monthlySpendingLimit > 0 ? monthlySpendingLimit : weeklyAmount;

  /// Remaining spending room in the current month.
  double get remainingBalance => activeSpendingLimit - monthSpent;

  /// Percentage of the active spending limit used.
  double get budgetUsagePercent {
    if (activeSpendingLimit == 0) return 0;
    return (monthSpent / activeSpendingLimit).clamp(0.0, 1.0);
  }

  /// Is child over the configured spending limit this month.
  bool get isOverBudget =>
      activeSpendingLimit > 0 && monthSpent > activeSpendingLimit;

  bool exceedsSingleTransactionLimit(double amount) =>
      singleTransactionLimit > 0 && amount > singleTransactionLimit;

  bool exceedsMonthlySpendingLimit(double amount) =>
      monthlySpendingLimit > 0 && monthSpent + amount > monthlySpendingLimit;

  /// Convert to a SQLite/API map.
  Map<String, dynamic> toMap({bool includeId = false}) => {
    if (includeId) 'id': id,
    'child_id': childId,
    'parent_id': parentId,
    'weekly_amount': weeklyAmount,
    'monthly_spending_limit': monthlySpendingLimit,
    'single_transaction_limit': singleTransactionLimit,
    'current_balance': currentBalance,
    'month_earned': monthEarned,
    'month_spent': monthSpent,
    'last_credited': lastCredited,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  /// Create from SQLite/API data.
  static Allowance fromMap(Map<String, dynamic> map) => Allowance(
    id: (map['id'] as num).toInt(),
    childId: (map['child_id'] as num).toInt(),
    parentId: (map['parent_id'] as num).toInt(),
    weeklyAmount: (map['weekly_amount'] ?? 0).toDouble(),
    monthlySpendingLimit: (map['monthly_spending_limit'] ?? 0).toDouble(),
    singleTransactionLimit: (map['single_transaction_limit'] ?? 0).toDouble(),
    currentBalance: (map['current_balance'] ?? 0).toDouble(),
    monthEarned: (map['month_earned'] ?? 0).toDouble(),
    monthSpent: (map['month_spent'] ?? 0).toDouble(),
    lastCredited: map['last_credited'],
    createdAt: map['created_at'] ?? DateTime.now().toIso8601String(),
    updatedAt: map['updated_at'] ?? DateTime.now().toIso8601String(),
  );

  Allowance copyWith({
    int? id,
    int? childId,
    int? parentId,
    double? weeklyAmount,
    double? monthlySpendingLimit,
    double? singleTransactionLimit,
    double? currentBalance,
    double? monthEarned,
    double? monthSpent,
    String? lastCredited,
    String? createdAt,
    String? updatedAt,
  }) => Allowance(
    id: id ?? this.id,
    childId: childId ?? this.childId,
    parentId: parentId ?? this.parentId,
    weeklyAmount: weeklyAmount ?? this.weeklyAmount,
    monthlySpendingLimit: monthlySpendingLimit ?? this.monthlySpendingLimit,
    singleTransactionLimit:
        singleTransactionLimit ?? this.singleTransactionLimit,
    currentBalance: currentBalance ?? this.currentBalance,
    monthEarned: monthEarned ?? this.monthEarned,
    monthSpent: monthSpent ?? this.monthSpent,
    lastCredited: lastCredited ?? this.lastCredited,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  @override
  String toString() =>
      'Allowance(id: $id, childId: $childId, balance: $currentBalance, weekly: $weeklyAmount)';
}

/// Transaction model: represents a single allowance credit/debit
class AllowanceTransaction {
  final int id;

  /// Allowance this transaction belongs to
  final int allowanceId;

  /// Type: 'credit', 'debit', 'chore_completion'
  final String type;

  /// Amount changed
  final double amount;

  /// Description of transaction
  final String? description;

  /// Associated chore ID (if type is 'chore_completion')
  final int? choreId;

  /// Transaction date (ISO string)
  final String transactionDate;

  final String createdAt;

  AllowanceTransaction({
    required this.id,
    required this.allowanceId,
    required this.type,
    required this.amount,
    this.description,
    this.choreId,
    required this.transactionDate,
    required this.createdAt,
  });

  /// Convert to a SQLite/API map.
  Map<String, dynamic> toMap({bool includeId = false}) => {
    if (includeId) 'id': id,
    'allowance_id': allowanceId,
    'type': type,
    'amount': amount,
    'description': description,
    'chore_id': choreId,
    'transaction_date': transactionDate,
    'created_at': createdAt,
  };

  /// Create from JSON from API
  static AllowanceTransaction fromMap(Map<String, dynamic> map) =>
      AllowanceTransaction(
        id: (map['id'] as num).toInt(),
        allowanceId: (map['allowance_id'] as num).toInt(),
        type: map['type'],
        amount: (map['amount'] ?? 0).toDouble(),
        description: map['description'],
        choreId: (map['chore_id'] as num?)?.toInt(),
        transactionDate:
            map['transaction_date'] ?? DateTime.now().toIso8601String(),
        createdAt: map['created_at'] ?? DateTime.now().toIso8601String(),
      );

  @override
  String toString() =>
      'AllowanceTransaction(id: $id, type: $type, amount: $amount, date: $transactionDate)';
}
