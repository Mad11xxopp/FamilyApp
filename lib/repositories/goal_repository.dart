import '../database/db_helper.dart';

class Goal {
  final int? id;
  final String name;
  final double target;
  final double saved;
  final DateTime createdAt;
  final DateTime updatedAt;

  Goal({
    this.id,
    required this.name,
    required this.target,
    this.saved = 0,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'target': target,
        'saved': saved,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Goal.fromMap(Map<String, dynamic> m) => Goal(
        id: m['id'] as int?,
        name: m['name'] as String,
        target: (m['target'] as num).toDouble(),
        saved: (m['saved'] as num).toDouble(),
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );

  Goal copyWith({
    int? id,
    String? name,
    double? target,
    double? saved,
    DateTime? updatedAt,
  }) =>
      Goal(
        id: id ?? this.id,
        name: name ?? this.name,
        target: target ?? this.target,
        saved: saved ?? this.saved,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );
}

class GoalRepository {
  final DBHelper _db;
  GoalRepository(this._db);

  Future<int> add(Goal goal) => _db.insert('goals', goal.toMap());

  Future<List<Goal>> getAll() async {
    final rows = await _db.queryAll('goals', orderBy: 'name ASC');
    return rows.map(Goal.fromMap).toList();
  }

  Future<void> update(Goal goal) =>
      _db.update('goals', goal.toMap(), id: goal.id!);

  Future<void> delete(int id) => _db.delete('goals', id: id);
}
