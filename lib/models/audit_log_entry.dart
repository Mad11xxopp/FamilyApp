class AuditLogEntry {
  final int? id;
  final String? actorUid;
  final String? actorName;
  final String action;
  final String targetType;
  final int? targetId;
  final String summary;
  final int? familyId;
  final DateTime createdAt;

  AuditLogEntry({
    this.id,
    this.actorUid,
    this.actorName,
    required this.action,
    required this.targetType,
    this.targetId,
    required this.summary,
    this.familyId,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'actor_uid': actorUid,
    'actor_name': actorName,
    'action': action,
    'target_type': targetType,
    'target_id': targetId,
    'summary': summary,
    'family_id': familyId,
    'created_at': createdAt.toIso8601String(),
  };

  factory AuditLogEntry.fromMap(Map<String, dynamic> map) => AuditLogEntry(
    id: map['id'] as int?,
    actorUid: map['actor_uid'] as String?,
    actorName: map['actor_name'] as String?,
    action: map['action'] as String,
    targetType: map['target_type'] as String,
    targetId: map['target_id'] as int?,
    summary: map['summary'] as String,
    familyId: map['family_id'] as int?,
    createdAt: DateTime.parse(map['created_at'] as String),
  );
}
