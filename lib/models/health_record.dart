/// Types of health record a family can track for a child.
enum HealthRecordType {
  allergy,
  medication,
  illness,
  vaccination,
  doctorNote,
}

/// Sync status for offline-first records.
///
/// Every local write starts as [pending].  After the record is successfully
/// pushed to the remote backend, it transitions to [synced].  If the push
/// fails, it becomes [failed] so the UI can surface a retry affordance.
enum SyncStatus {
  /// Written locally, waiting to be pushed.
  pending,

  /// Successfully synchronised with the remote backend.
  synced,

  /// The last push attempt failed (network error, conflict, etc.).
  failed,
}

/// A single health-related record attached to a [Child].
///
/// Stored in the local `health_records` SQLite table.
/// Each record has a [type] so the UI can bucket entries into tabs
/// (Allergies, Medications, Illnesses, Vaccinations, Doctor Notes).
class HealthRecord {
  final int? id;
  final int childId;
  final HealthRecordType type;
  final String title;
  final String description;
  final DateTime? date;
  final int? familyId;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Tracks whether this record has been pushed to the remote backend.
  final SyncStatus syncStatus;

  /// Server-assigned id (populated after first successful push).
  final String? remoteId;

  HealthRecord({
    this.id,
    required this.childId,
    required this.type,
    required this.title,
    this.description = '',
    this.date,
    this.familyId,
    this.syncStatus = SyncStatus.pending,
    this.remoteId,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  // ── Persistence helpers ────────────────────────────────────────────────────

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'child_id': childId,
        'type': type.name,
        'title': title,
        'description': description,
        'date': date?.toIso8601String(),
        'family_id': familyId,
        'sync_status': syncStatus.name,
        'remote_id': remoteId,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory HealthRecord.fromMap(Map<String, dynamic> m) => HealthRecord(
        id: m['id'] as int?,
        childId: m['child_id'] as int,
        type: HealthRecordType.values.firstWhere(
          (e) => e.name == m['type'],
          orElse: () => HealthRecordType.doctorNote,
        ),
        title: m['title'] as String,
        description: (m['description'] as String?) ?? '',
        date: m['date'] != null ? DateTime.tryParse(m['date'] as String) : null,
        familyId: m['family_id'] as int?,
        syncStatus: SyncStatus.values.firstWhere(
          (e) => e.name == (m['sync_status'] as String?),
          orElse: () => SyncStatus.synced,
        ),
        remoteId: m['remote_id'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );

  /// Whether this record still needs to be pushed to the remote backend.
  bool get needsSync => syncStatus == SyncStatus.pending || syncStatus == SyncStatus.failed;

  HealthRecord copyWith({
    int? id,
    int? childId,
    HealthRecordType? type,
    String? title,
    String? description,
    DateTime? date,
    int? familyId,
    SyncStatus? syncStatus,
    String? remoteId,
    DateTime? updatedAt,
  }) =>
      HealthRecord(
        id: id ?? this.id,
        childId: childId ?? this.childId,
        type: type ?? this.type,
        title: title ?? this.title,
        description: description ?? this.description,
        date: date ?? this.date,
        familyId: familyId ?? this.familyId,
        syncStatus: syncStatus ?? this.syncStatus,
        remoteId: remoteId ?? this.remoteId,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );
}
