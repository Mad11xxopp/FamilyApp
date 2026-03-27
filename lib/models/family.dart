import 'dart:math';

/// Represents a family group that users can create or join.
///
/// Each family has a unique [familyCode] that other users can use
/// to join the family. All shared data (schedule, budget, health)
/// is scoped to a family via [id].
class Family {
  final int? id;
  final String name;
  final String familyCode;
  final String createdBy; // uid of the creator
  final DateTime createdAt;
  final DateTime updatedAt;

  Family({
    this.id,
    required this.name,
    required this.familyCode,
    required this.createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  /// Generates a random 6-character alphanumeric family code.
  static String generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'family_code': familyCode,
        'created_by': createdBy,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Family.fromMap(Map<String, dynamic> m) => Family(
        id: m['id'] as int?,
        name: m['name'] as String,
        familyCode: m['family_code'] as String,
        createdBy: m['created_by'] as String,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );

  Family copyWith({
    int? id,
    String? name,
    String? familyCode,
    String? createdBy,
    DateTime? updatedAt,
  }) =>
      Family(
        id: id ?? this.id,
        name: name ?? this.name,
        familyCode: familyCode ?? this.familyCode,
        createdBy: createdBy ?? this.createdBy,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );
}
