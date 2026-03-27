class ShoppingItem {
  final int? id;
  final String name;
  final bool isDone;
  final String? addedBy; // family member UID
  final DateTime createdAt;
  final DateTime updatedAt;

  ShoppingItem({
    this.id,
    required this.name,
    this.isDone = false,
    this.addedBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'is_done': isDone ? 1 : 0,
        'added_by': addedBy,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory ShoppingItem.fromMap(Map<String, dynamic> m) => ShoppingItem(
        id: m['id'] as int?,
        name: m['name'] as String,
        isDone: (m['is_done'] as int) == 1,
        addedBy: m['added_by'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );

  ShoppingItem copyWith({
    int? id,
    String? name,
    bool? isDone,
    String? addedBy,
    DateTime? updatedAt,
  }) =>
      ShoppingItem(
        id: id ?? this.id,
        name: name ?? this.name,
        isDone: isDone ?? this.isDone,
        addedBy: addedBy ?? this.addedBy,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );
}
