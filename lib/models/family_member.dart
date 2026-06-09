import '../core/constants.dart';

class FamilyMember {
  final int? id;
  final String uid; // Firebase UID or local identifier
  final String name;
  final String? firstName;
  final String? lastName;
  final int? birthYear;
  final String? phone;
  final FamilyRole role;
  final String? email;
  final String? avatarUrl;
  final int? familyId;
  final DateTime createdAt;
  final DateTime updatedAt;

  FamilyMember({
    this.id,
    required this.uid,
    required this.name,
    this.firstName,
    this.lastName,
    this.birthYear,
    this.phone,
    required this.role,
    this.email,
    this.avatarUrl,
    this.familyId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  bool hasPermission(Permission p) =>
      rolePermissions[role]?.contains(p) ?? false;

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'uid': uid,
    'name': name,
    'first_name': firstName,
    'last_name': lastName,
    'birth_year': birthYear,
    'phone': phone,
    'role': role.name,
    'email': email,
    'avatar_url': avatarUrl,
    'family_id': familyId,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  factory FamilyMember.fromMap(Map<String, dynamic> m) => FamilyMember(
    id: m['id'] as int?,
    uid: m['uid'] as String,
    name: m['name'] as String,
    firstName: m['first_name'] as String?,
    lastName: m['last_name'] as String?,
    birthYear: (m['birth_year'] as num?)?.toInt(),
    phone: m['phone'] as String?,
    role: parseRole(m['role'] as String),
    email: m['email'] as String?,
    avatarUrl: m['avatar_url'] as String?,
    familyId: m['family_id'] as int?,
    createdAt: DateTime.parse(m['created_at'] as String),
    updatedAt: DateTime.parse(m['updated_at'] as String),
  );

  FamilyMember copyWith({
    int? id,
    String? uid,
    String? name,
    String? firstName,
    String? lastName,
    int? birthYear,
    String? phone,
    FamilyRole? role,
    String? email,
    String? avatarUrl,
    int? familyId,
    DateTime? updatedAt,
  }) => FamilyMember(
    id: id ?? this.id,
    uid: uid ?? this.uid,
    name: name ?? this.name,
    firstName: firstName ?? this.firstName,
    lastName: lastName ?? this.lastName,
    birthYear: birthYear ?? this.birthYear,
    phone: phone ?? this.phone,
    role: role ?? this.role,
    email: email ?? this.email,
    avatarUrl: avatarUrl ?? this.avatarUrl,
    familyId: familyId ?? this.familyId,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );
}
