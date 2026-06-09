class Expense {
  final int? id;
  final String name;
  final String category;
  final double amount;
  final DateTime date;
  final int? familyId;
  final String syncStatus; // 'synced', 'pending', 'deleted'
  final DateTime createdAt;
  final DateTime updatedAt;

  Expense({
    this.id,
    required this.name,
    required this.category,
    required this.amount,
    DateTime? date,
    this.familyId,
    this.syncStatus = 'pending',
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : date = date ?? DateTime.now(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'name': name,
    'category': category,
    'amount': amount,
    'date': date.toIso8601String(),
    'family_id': familyId,
    'sync_status': syncStatus,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  factory Expense.fromMap(Map<String, dynamic> m) => Expense(
    id: m['id'] as int?,
    name: m['name'] as String,
    category: m['category'] as String,
    amount: (m['amount'] as num).toDouble(),
    date: DateTime.parse(m['date'] as String),
    familyId: (m['family_id'] as num?)?.toInt(),
    syncStatus: m['sync_status'] as String? ?? 'synced',
    createdAt: DateTime.parse(m['created_at'] as String),
    updatedAt: DateTime.parse(m['updated_at'] as String),
  );

  Expense copyWith({
    int? id,
    String? name,
    String? category,
    double? amount,
    DateTime? date,
    int? familyId,
    String? syncStatus,
    DateTime? updatedAt,
  }) => Expense(
    id: id ?? this.id,
    name: name ?? this.name,
    category: category ?? this.category,
    amount: amount ?? this.amount,
    date: date ?? this.date,
    familyId: familyId ?? this.familyId,
    syncStatus: syncStatus ?? this.syncStatus,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );

  bool get isPending => syncStatus == 'pending';
  bool get isDeleted => syncStatus == 'deleted';
  bool get isSynced => syncStatus == 'synced';
}
