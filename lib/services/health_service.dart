import '../database/db_helper.dart';
import '../database/health_record_dao.dart';
import '../models/child.dart';
import '../models/health_record.dart';
import '../repositories/child_repository.dart';

/// Offline-first business-logic layer for the child-health module.
///
/// Every write goes to the local SQLite database **immediately** and marks
/// the record as [SyncStatus.pending].  The UI updates optimistically from
/// local state — no network required.  A separate [SyncService] can later
/// push pending records to a remote backend at its own pace.
///
/// Main API surface (matches the assignment requirements):
///   - [getChildrenWithHealthRecords] → overview of every child + records
///   - [getHealthRecordForChild]      → single child's records
///   - [addHealthRecord]              → insert (offline-safe)
///   - [updateHealthRecord]           → update (offline-safe)
///   - [deleteHealthRecord]           → delete (offline-safe)
///
/// Sync pipeline helpers:
///   - [getPendingRecords]   → records waiting to be pushed
///   - [pendingSyncCount]    → quick count for UI badges
///   - [markRecordSynced]    → called by SyncService after a successful push
///   - [markRecordFailed]    → called by SyncService after a failed push
class HealthService {
  final ChildRepository _childRepo;
  final DBHelper _db;
  final HealthRecordDao _dao;

  HealthService(this._childRepo, this._db, this._dao);

  // ── Children ───────────────────────────────────────────────────────────────

  /// All registered children.
  Future<List<Child>> loadChildren() => _childRepo.getAll();

  /// Children belonging to a specific family.
  Future<List<Child>> loadChildrenByFamily(int familyId) async {
    final rows = await _db.queryAll(
      'children',
      where: 'family_id = ?',
      whereArgs: [familyId],
      orderBy: 'name ASC',
    );
    return rows.map(Child.fromMap).toList();
  }

  /// Single child by primary key, or `null` if not found.
  Future<Child?> getChild(int id) async {
    final rows = await _db.queryAll(
      'children',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Child.fromMap(rows.first);
  }

  // ── Health-record CRUD (offline-first) ─────────────────────────────────────

  /// Insert a new health record locally and return the generated row id.
  ///
  /// The record is saved with [SyncStatus.pending] so the sync pipeline
  /// knows to push it when connectivity is available.
  Future<int> addHealthRecord(HealthRecord record) {
    final pending = record.copyWith(syncStatus: SyncStatus.pending);
    return _dao.insert(pending);
  }

  /// Update an existing health record locally.
  ///
  /// Re-marks the record as [SyncStatus.pending] so the updated version
  /// will be pushed during the next sync cycle.
  Future<void> updateHealthRecord(HealthRecord record) {
    final pending = record.copyWith(
      syncStatus: SyncStatus.pending,
      updatedAt: DateTime.now(),
    );
    return _dao.update(pending);
  }

  /// Delete a health record by its primary key.
  Future<void> deleteHealthRecord(int id) => _dao.delete(id);

  // ── Queries (local-first — always reads from SQLite) ───────────────────────

  /// All records for a given child, newest first.
  Future<List<HealthRecord>> getHealthRecordForChild(int childId) =>
      _dao.fetchByChild(childId);

  /// Records for a child filtered by [type].
  Future<List<HealthRecord>> getRecordsByType(
    int childId,
    HealthRecordType type,
  ) =>
      _dao.fetchByChildAndType(childId, type);

  /// Count of records per type for a child — used on the dashboard cards.
  Future<Map<HealthRecordType, int>> recordCountsByType(int childId) =>
      _dao.countsByType(childId);

  // ── Vaccination-specific helpers ───────────────────────────────────────────

  /// All vaccination records for a child, sorted by date descending.
  Future<List<HealthRecord>> getVaccinationsForChild(int childId) =>
      getRecordsByType(childId, HealthRecordType.vaccination);

  /// Shortcut: insert a vaccination record with the required date.
  Future<int> addVaccination({
    required int childId,
    required String vaccineName,
    required DateTime dateGiven,
    String notes = '',
  }) =>
      addHealthRecord(HealthRecord(
        childId: childId,
        type: HealthRecordType.vaccination,
        title: vaccineName,
        description: notes,
        date: dateGiven,
      ));

  /// Shortcut: update an existing vaccination record.
  Future<void> updateVaccination(HealthRecord vaccination) {
    assert(vaccination.type == HealthRecordType.vaccination);
    return updateHealthRecord(vaccination);
  }

  /// Builds a [VaccinationSummary] for a single child.
  Future<VaccinationSummary> getVaccinationSummary(int childId) async {
    final vaccinations = await getVaccinationsForChild(childId);
    return VaccinationSummary(childId: childId, vaccinations: vaccinations);
  }

  // ── Medication-specific helpers ─────────────────────────────────────────────

  /// All medication records for a child, sorted newest first.
  Future<List<HealthRecord>> getMedicationsForChild(int childId) =>
      getRecordsByType(childId, HealthRecordType.medication);

  /// Shortcut: insert a medication record with structured dosage / frequency.
  Future<int> addMedication({
    required int childId,
    required String name,
    String dosage = '',
    String frequency = '',
    String notes = '',
  }) =>
      addHealthRecord(HealthRecord(
        childId: childId,
        type: HealthRecordType.medication,
        title: name,
        description: MedicationInfo.encode(dosage, frequency, notes),
      ));

  /// Shortcut: update an existing medication record.
  Future<void> updateMedication(HealthRecord medication) {
    assert(medication.type == HealthRecordType.medication);
    return updateHealthRecord(medication);
  }

  /// Builds a [MedicationSummary] for a single child.
  Future<MedicationSummary> getMedicationSummary(int childId) async {
    final meds = await getMedicationsForChild(childId);
    return MedicationSummary(childId: childId, medications: meds);
  }

  // ── Doctor-note-specific helpers ────────────────────────────────────────────

  /// All doctor-note records for a child, sorted by date descending (newest
  /// first).  Notes without a date sort by [updatedAt] instead.
  Future<List<HealthRecord>> getDoctorNotesForChild(int childId) async {
    final notes = await _dao.fetchByChildAndType(
      childId,
      HealthRecordType.doctorNote,
    );
    // Re-sort by date (falling back to updatedAt) since the DAO orders by
    // updated_at by default.
    notes.sort((a, b) {
      final da = a.date ?? a.updatedAt;
      final db = b.date ?? b.updatedAt;
      return db.compareTo(da);
    });
    return notes;
  }

  /// Shortcut: insert a doctor-note record.
  Future<int> addDoctorNote({
    required int childId,
    required String title,
    required DateTime visitDate,
    String description = '',
  }) =>
      addHealthRecord(HealthRecord(
        childId: childId,
        type: HealthRecordType.doctorNote,
        title: title,
        description: description,
        date: visitDate,
      ));

  /// Shortcut: update an existing doctor-note record.
  Future<void> updateDoctorNote(HealthRecord note) {
    assert(note.type == HealthRecordType.doctorNote);
    return updateHealthRecord(note);
  }

  /// Builds a [DoctorNoteSummary] for a single child.
  Future<DoctorNoteSummary> getDoctorNoteSummary(int childId) async {
    final notes = await getDoctorNotesForChild(childId);
    return DoctorNoteSummary(childId: childId, notes: notes);
  }

  // ── Sync pipeline helpers ──────────────────────────────────────────────

  /// Records that have not yet been pushed to the remote backend.
  ///
  /// Includes both [SyncStatus.pending] (never pushed) and
  /// [SyncStatus.failed] (last push failed).  Ordered oldest-first so the
  /// sync service processes them in chronological order.
  Future<List<HealthRecord>> getPendingRecords() => _dao.fetchPending();

  /// Quick count of records still waiting to be synced — useful for a
  /// badge in the UI without loading the full list.
  Future<int> pendingSyncCount() => _dao.pendingCount();

  /// Mark a record as successfully synced, optionally storing the remote id.
  Future<void> markRecordSynced(int localId, {String? remoteId}) =>
      _dao.markSynced(localId, remoteId: remoteId);

  /// Mark a record’s sync attempt as failed so it can be retried later.
  Future<void> markRecordFailed(int localId) => _dao.markFailed(localId);

  /// Bulk-mark a list of local ids as synced (e.g. after a batch push).
  Future<void> markAllSynced(List<int> localIds) =>
      _dao.markAllSynced(localIds);

  // ── Combined data loads ────────────────────────────────────────────────────

  /// Returns every child together with a per-child [ChildHealthSummary]
  /// (records grouped by type).  Seeds sample data on first launch.
  ///
  /// If [familyId] is provided, only children belonging to that family
  /// are returned. Otherwise all children are returned (legacy behavior).
  Future<HealthOverviewData> getChildrenWithHealthRecords({int? familyId}) async {
    await _seedDefaults();

    final children = familyId != null
        ? await loadChildrenByFamily(familyId)
        : await loadChildren();
    final summaries = <int, ChildHealthSummary>{};
    for (final child in children) {
      if (child.id != null) {
        final records = await getHealthRecordForChild(child.id!);
        summaries[child.id!] = ChildHealthSummary.fromRecords(records);
      }
    }
    final pending = await pendingSyncCount();
    return HealthOverviewData(
      children: children,
      summaries: summaries,
      pendingCount: pending,
    );
  }

  /// Convenience alias — the overview / dashboard screen calls this.
  Future<HealthOverviewData> loadOverview() => getChildrenWithHealthRecords();

  /// Loads all children together with their per-type record counts.
  /// Seeds sample data on first launch.
  Future<HealthDashboardData> loadDashboard() async {
    await _seedDefaults();

    final children = await loadChildren();
    final countsMap = <int, Map<HealthRecordType, int>>{};
    for (final child in children) {
      if (child.id != null) {
        countsMap[child.id!] = await recordCountsByType(child.id!);
      }
    }
    return HealthDashboardData(children: children, recordCounts: countsMap);
  }

  /// Loads a single child and all their health records.
  Future<ChildHealthData> loadChildHealth(int childId) async {
    final child = await getChild(childId);
    if (child == null) {
      throw Exception('Child not found');
    }
    final records = await getHealthRecordForChild(childId);
    return ChildHealthData(child: child, records: records);
  }

  // ── Default data seeding (first launch) ────────────────────────────────────

  Future<void> _seedDefaults() async {
    final existing = await _db.queryAll('health_records', limit: 1);
    if (existing.isNotEmpty) return;

    final children = await loadChildren();
    if (children.isEmpty) return;

    final first = children.first;
    if (first.id == null) return;

    // Seed records are marked as [SyncStatus.synced] because they are
    // demo data and don't need to be pushed to any remote backend.
    final seeds = [
      HealthRecord(
        childId: first.id!,
        type: HealthRecordType.allergy,
        title: 'Peanuts',
        description: 'Mild skin reaction. Avoid all peanut products.',
        syncStatus: SyncStatus.synced,
      ),
      HealthRecord(
        childId: first.id!,
        type: HealthRecordType.medication,
        title: 'Vitamin D',
        description: MedicationInfo.encode('400 IU', 'Once daily', 'Daily supplement for bone health.'),
        syncStatus: SyncStatus.synced,
      ),
      HealthRecord(
        childId: first.id!,
        type: HealthRecordType.vaccination,
        title: 'Hepatitis B',
        description: 'Dose 1 completed.',
        date: DateTime(2025, 3, 10),
        syncStatus: SyncStatus.synced,
      ),
      HealthRecord(
        childId: first.id!,
        type: HealthRecordType.vaccination,
        title: 'Polio (IPV)',
        description: 'Dose 1 completed.',
        date: DateTime(2025, 5, 20),
        syncStatus: SyncStatus.synced,
      ),
      HealthRecord(
        childId: first.id!,
        type: HealthRecordType.illness,
        title: 'Seasonal Allergy',
        description: 'Spring pollen. Managed with antihistamines.',
        syncStatus: SyncStatus.synced,
      ),
      HealthRecord(
        childId: first.id!,
        type: HealthRecordType.doctorNote,
        title: 'Annual check-up',
        description: 'All vitals normal. Next visit in 6 months.',
        date: DateTime(2026, 1, 15),
        syncStatus: SyncStatus.synced,
      ),
      HealthRecord(
        childId: first.id!,
        type: HealthRecordType.doctorNote,
        title: '6-month wellness visit',
        description: 'Height and weight on track. No concerns.',
        date: DateTime(2025, 7, 22),
        syncStatus: SyncStatus.synced,
      ),
      HealthRecord(
        childId: first.id!,
        type: HealthRecordType.doctorNote,
        title: 'Ear infection follow-up',
        description: 'Infection cleared. No further antibiotics needed.',
        date: DateTime(2025, 4, 5),
        syncStatus: SyncStatus.synced,
      ),
    ];

    for (final r in seeds) {
      await _dao.insert(r);
    }
  }
}

// ── Immutable data snapshots for the UI ──────────────────────────────────────

/// Per-child health summary used by the overview screen.
/// Groups records by type and provides quick-access helpers for the UI.
class ChildHealthSummary {
  final List<HealthRecord> allergies;
  final List<HealthRecord> medications;
  final List<HealthRecord> illnesses;
  final List<HealthRecord> vaccinations;
  final List<HealthRecord> doctorNotes;

  const ChildHealthSummary({
    this.allergies = const [],
    this.medications = const [],
    this.illnesses = const [],
    this.vaccinations = const [],
    this.doctorNotes = const [],
  });

  factory ChildHealthSummary.fromRecords(List<HealthRecord> records) {
    return ChildHealthSummary(
      allergies: records.where((r) => r.type == HealthRecordType.allergy).toList(),
      medications: records.where((r) => r.type == HealthRecordType.medication).toList(),
      illnesses: records.where((r) => r.type == HealthRecordType.illness).toList(),
      vaccinations: records.where((r) => r.type == HealthRecordType.vaccination).toList(),
      doctorNotes: records.where((r) => r.type == HealthRecordType.doctorNote).toList(),
    );
  }

  int get totalRecords =>
      allergies.length + medications.length + illnesses.length +
      vaccinations.length + doctorNotes.length;

  /// Most recent doctor note, or `null` if none exist.
  HealthRecord? get latestNote => doctorNotes.isEmpty ? null : doctorNotes.first;
}

/// Snapshot of the health overview: all children + their full summaries.
class HealthOverviewData {
  final List<Child> children;
  final Map<int, ChildHealthSummary> summaries;

  /// Number of health records waiting to be synced to the remote backend.
  final int pendingCount;

  const HealthOverviewData({
    required this.children,
    required this.summaries,
    this.pendingCount = 0,
  });

  int get totalRecords => summaries.values.fold<int>(0, (s, v) => s + v.totalRecords);

  /// Whether there are records that haven't been pushed yet.
  bool get hasPendingSync => pendingCount > 0;
}

/// Snapshot of the health dashboard: all children + record counts.
class HealthDashboardData {
  final List<Child> children;
  final Map<int, Map<HealthRecordType, int>> recordCounts;

  const HealthDashboardData({
    required this.children,
    required this.recordCounts,
  });

  /// Total health records across all children.
  int get totalRecords =>
      recordCounts.values.fold<int>(0, (sum, m) => sum + m.values.fold(0, (s, v) => s + v));
}

/// Snapshot of a single child's health data.
class ChildHealthData {
  final Child child;
  final List<HealthRecord> records;

  const ChildHealthData({required this.child, required this.records});

  List<HealthRecord> byType(HealthRecordType type) =>
      records.where((r) => r.type == type).toList();

  /// Convenience getter for just the vaccination records.
  List<HealthRecord> get vaccinations => byType(HealthRecordType.vaccination);

  /// Convenience getter for just the medication records.
  List<HealthRecord> get medications => byType(HealthRecordType.medication);

  /// Convenience getter for doctor notes, sorted by date descending.
  List<HealthRecord> get doctorNotes {
    final notes = byType(HealthRecordType.doctorNote);
    notes.sort((a, b) {
      final da = a.date ?? a.updatedAt;
      final db = b.date ?? b.updatedAt;
      return db.compareTo(da);
    });
    return notes;
  }

  ChildHealthData copyWith({
    Child? child,
    List<HealthRecord>? records,
  }) =>
      ChildHealthData(
        child: child ?? this.child,
        records: records ?? this.records,
      );
}

/// Lightweight vaccination-only snapshot for a single child.
class VaccinationSummary {
  final int childId;
  final List<HealthRecord> vaccinations;

  const VaccinationSummary({
    required this.childId,
    this.vaccinations = const [],
  });
}

/// Structured medication info encoded within [HealthRecord.description].
///
/// Format: `DOSAGE::value\nFREQUENCY::value\nNOTES::value`
/// Falls back gracefully — if the description doesn't match the pattern the
/// whole string is treated as free-form notes.
class MedicationInfo {
  final String dosage;
  final String frequency;
  final String notes;

  const MedicationInfo({
    this.dosage = '',
    this.frequency = '',
    this.notes = '',
  });

  /// Encode structured fields into the description string.
  static String encode(String dosage, String frequency, String notes) {
    final parts = <String>[];
    if (dosage.trim().isNotEmpty) parts.add('DOSAGE::${dosage.trim()}');
    if (frequency.trim().isNotEmpty) parts.add('FREQUENCY::${frequency.trim()}');
    if (notes.trim().isNotEmpty) parts.add('NOTES::${notes.trim()}');
    return parts.join('\n');
  }

  /// Parse the structured description back into fields.
  factory MedicationInfo.parse(String description) {
    String dosage = '';
    String frequency = '';
    String notes = '';

    for (final line in description.split('\n')) {
      if (line.startsWith('DOSAGE::')) {
        dosage = line.substring('DOSAGE::'.length);
      } else if (line.startsWith('FREQUENCY::')) {
        frequency = line.substring('FREQUENCY::'.length);
      } else if (line.startsWith('NOTES::')) {
        notes = line.substring('NOTES::'.length);
      } else if (dosage.isEmpty && frequency.isEmpty && notes.isEmpty) {
        // Legacy unstructured description — treat as notes.
        notes = description;
        break;
      }
    }
    return MedicationInfo(dosage: dosage, frequency: frequency, notes: notes);
  }

  /// Human-readable one-liner: "400 IU · Once daily"
  String get summary {
    final parts = <String>[];
    if (dosage.isNotEmpty) parts.add(dosage);
    if (frequency.isNotEmpty) parts.add(frequency);
    return parts.join(' · ');
  }

  bool get isEmpty => dosage.isEmpty && frequency.isEmpty && notes.isEmpty;
}

/// Lightweight medication-only snapshot for a single child.
class MedicationSummary {
  final int childId;
  final List<HealthRecord> medications;

  const MedicationSummary({
    required this.childId,
    this.medications = const [],
  });

  int get total => medications.length;
  bool get isEmpty => medications.isEmpty;

  /// Most recent medication, or `null` if none recorded.
  HealthRecord? get latest => medications.isEmpty ? null : medications.first;

  /// All unique medication names.
  List<String> get medicationNames =>
      medications.map((m) => m.title).toSet().toList();
}

/// Lightweight doctor-note-only snapshot for a single child.
class DoctorNoteSummary {
  final int childId;
  final List<HealthRecord> notes;

  const DoctorNoteSummary({
    required this.childId,
    this.notes = const [],
  });

  int get total => notes.length;
  bool get isEmpty => notes.isEmpty;

  /// Most recent doctor note, or `null` if none exist.
  HealthRecord? get latest => notes.isEmpty ? null : notes.first;

  /// Notes that have a followUp date in the future (encoded in description).
  List<HealthRecord> get withDates =>
      notes.where((n) => n.date != null).toList();
}
