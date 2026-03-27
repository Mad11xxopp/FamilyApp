class Child {
  final int? id;
  final String name;
  final int age;
  final String gender;
  final String photoUrl;
  final List<String> medications;
  final List<String> illnesses;
  final int? familyId;
  final String? linkedUserId; // uid of user if child joined as a user
  final DateTime createdAt;
  final DateTime updatedAt;

  Child({
    this.id,
    required this.name,
    required this.age,
    required this.gender,
    required this.photoUrl,
    required this.medications,
    required this.illnesses,
    this.familyId,
    this.linkedUserId,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'age': age,
        'gender': gender,
        'photo_url': photoUrl,
        'medications': medications.join('|'),
        'illnesses': illnesses.join('|'),
        'family_id': familyId,
        'linked_user_id': linkedUserId,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Child.fromMap(Map<String, dynamic> m) => Child(
        id: m['id'] as int?,
        name: m['name'] as String,
        age: m['age'] as int,
        gender: m['gender'] as String,
        photoUrl: m['photo_url'] as String,
        medications: (m['medications'] as String).isEmpty
            ? []
            : (m['medications'] as String).split('|'),
        illnesses: (m['illnesses'] as String).isEmpty
            ? []
            : (m['illnesses'] as String).split('|'),
        familyId: m['family_id'] as int?,
        linkedUserId: m['linked_user_id'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );

  Child copyWith({
    int? id,
    String? name,
    int? age,
    String? gender,
    String? photoUrl,
    List<String>? medications,
    List<String>? illnesses,
    int? familyId,
    String? linkedUserId,
    DateTime? updatedAt,
  }) =>
      Child(
        id: id ?? this.id,
        name: name ?? this.name,
        age: age ?? this.age,
        gender: gender ?? this.gender,
        photoUrl: photoUrl ?? this.photoUrl,
        medications: medications ?? this.medications,
        illnesses: illnesses ?? this.illnesses,
        familyId: familyId ?? this.familyId,
        linkedUserId: linkedUserId ?? this.linkedUserId,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );
}
