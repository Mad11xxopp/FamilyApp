/// Represents a per-category budget allocation.
///
/// Ready for local SQLite storage — includes [toMap] / [fromMap] / [copyWith].
/// Until a dedicated `budget_entries` table is created, entries can be managed
/// in-memory by [BudgetService].
class BudgetEntry {
  final int? id;
  final String title;
  final String category;
  final double allocatedAmount;
  final DateTime date;
  final String notes;
  final int? familyId;
  final DateTime createdAt;
  final DateTime updatedAt;

  BudgetEntry({
    this.id,
    required this.title,
    required this.category,
    required this.allocatedAmount,
    DateTime? date,
    this.notes = '',
    this.familyId,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : date = date ?? DateTime.now(),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'title': title,
        'category': category,
        'allocated_amount': allocatedAmount,
        'date': date.toIso8601String(),
        'notes': notes,
        'family_id': familyId,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory BudgetEntry.fromMap(Map<String, dynamic> m) => BudgetEntry(
        id: m['id'] as int?,
        title: m['title'] as String? ?? '',
        category: m['category'] as String,
        allocatedAmount: (m['allocated_amount'] as num).toDouble(),
        date: m['date'] != null
            ? DateTime.parse(m['date'] as String)
            : DateTime.now(),
        notes: m['notes'] as String? ?? '',
        familyId: m['family_id'] as int?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );

  BudgetEntry copyWith({
    int? id,
    String? title,
    String? category,
    double? allocatedAmount,
    DateTime? date,
    String? notes,
    int? familyId,
    DateTime? updatedAt,
  }) =>
      BudgetEntry(
        id: id ?? this.id,
        title: title ?? this.title,
        category: category ?? this.category,
        allocatedAmount: allocatedAmount ?? this.allocatedAmount,
        date: date ?? this.date,
        notes: notes ?? this.notes,
        familyId: familyId ?? this.familyId,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );
}
