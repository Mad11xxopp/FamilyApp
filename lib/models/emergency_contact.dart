class EmergencyContact {
  final int? id;
  final int? childId;
  final String name;
  final String relation;
  final String phone;
  final String? secondaryPhone;
  final String? notes;
  final bool canPickup;
  final bool isPrimary;
  final int? familyId;
  final DateTime createdAt;
  final DateTime updatedAt;

  EmergencyContact({
    this.id,
    this.childId,
    required this.name,
    required this.relation,
    required this.phone,
    this.secondaryPhone,
    this.notes,
    this.canPickup = false,
    this.isPrimary = false,
    this.familyId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'child_id': childId,
    'name': name,
    'relation': relation,
    'phone': phone,
    'secondary_phone': secondaryPhone,
    'notes': notes,
    'can_pickup': canPickup ? 1 : 0,
    'is_primary': isPrimary ? 1 : 0,
    'family_id': familyId,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  factory EmergencyContact.fromMap(Map<String, dynamic> map) =>
      EmergencyContact(
        id: map['id'] as int?,
        childId: map['child_id'] as int?,
        name: map['name'] as String,
        relation: map['relation'] as String,
        phone: map['phone'] as String,
        secondaryPhone: map['secondary_phone'] as String?,
        notes: map['notes'] as String?,
        canPickup: ((map['can_pickup'] as num?)?.toInt() ?? 0) == 1,
        isPrimary: ((map['is_primary'] as num?)?.toInt() ?? 0) == 1,
        familyId: map['family_id'] as int?,
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );

  EmergencyContact copyWith({
    int? id,
    int? childId,
    String? name,
    String? relation,
    String? phone,
    String? secondaryPhone,
    String? notes,
    bool? canPickup,
    bool? isPrimary,
    int? familyId,
    DateTime? updatedAt,
  }) => EmergencyContact(
    id: id ?? this.id,
    childId: childId ?? this.childId,
    name: name ?? this.name,
    relation: relation ?? this.relation,
    phone: phone ?? this.phone,
    secondaryPhone: secondaryPhone ?? this.secondaryPhone,
    notes: notes ?? this.notes,
    canPickup: canPickup ?? this.canPickup,
    isPrimary: isPrimary ?? this.isPrimary,
    familyId: familyId ?? this.familyId,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );
}
