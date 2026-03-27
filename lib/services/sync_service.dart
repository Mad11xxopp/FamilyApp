import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../database/sync_queue_dao.dart';
import '../database/schedule_event_dao.dart';
import '../database/health_record_dao.dart';
import '../models/budget_entry.dart';
import '../models/schedule_event.dart';
import '../models/health_record.dart';
import '../repositories/budget_entry_repository.dart';
import 'health_service.dart';

/// Offline-first sync service backed by Cloud Firestore.
///
/// Local mutations are queued in a `sync_queue` SQLite table so they survive
/// app restarts.  When connectivity is detected the queue is replayed to
/// Firestore in FIFO order.  Remote changes are pulled and upserted into
/// local SQLite so the UI stays current.
///
/// Firestore document structure:
/// ```
/// families/{familyCode}/events/{docId}
/// families/{familyCode}/budget_entries/{docId}
/// families/{familyCode}/expenses/{docId}
/// families/{familyCode}/health_records/{docId}
/// ```
class SyncService {
  final FirebaseFirestore _firestore;
  final SyncQueueDao _queueDao;
  final ScheduleEventDao _scheduleDao;
  final HealthRecordDao _healthDao;
  final BudgetEntryRepository _budgetEntryRepo;

  HealthService? _healthService;
  String? _familyCode;

  DateTime? _lastSyncedAt;
  bool _syncing = false;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  final ValueNotifier<SyncState> state =
      ValueNotifier(const SyncState());

  SyncService({
    required SyncQueueDao queueDao,
    required ScheduleEventDao scheduleDao,
    required HealthRecordDao healthDao,
    required BudgetEntryRepository budgetEntryRepo,
    FirebaseFirestore? firestore,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _queueDao = queueDao,
        _scheduleDao = scheduleDao,
        _healthDao = healthDao,
        _budgetEntryRepo = budgetEntryRepo;

  DateTime? get lastSyncedAt => _lastSyncedAt;
  bool get isSyncing => _syncing;
  bool get isReady => _familyCode != null;

  void attachHealthService(HealthService service) {
    _healthService = service;
  }

  /// Set the family code after the user logs in and joins/creates a family.
  void setFamilyCode(String code) {
    _familyCode = code;
  }

  // ── Firestore collection helpers ─────────────────────────────

  CollectionReference<Map<String, dynamic>> _collection(String name) =>
      _firestore.collection('families').doc(_familyCode).collection(name);

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? 'unknown';

  /// Deterministic doc ID so the same local record always maps to one doc.
  String _docId(String module, int localId) => '${_uid}_$localId';

  // ── Connectivity listener ────────────────────────────────────

  void startListening() {
    _connectivitySub ??=
        Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online && !_syncing && _familyCode != null) {
        sync();
      }
    });
  }

  void stopListening() {
    _connectivitySub?.cancel();
    _connectivitySub = null;
  }

  // ── Enqueue offline changes ──────────────────────────────────

  Future<void> enqueueChange({
    required String module,
    required String operation,
    required int localId,
    Map<String, dynamic>? data,
  }) async {
    await _queueDao.enqueue(SyncQueueEntry(
      module: module,
      operation: operation,
      localId: localId,
      payload: data != null ? jsonEncode(data) : null,
    ));
    state.value = state.value.copyWith(
      pendingCount: await _queueDao.pendingCount(),
    );
  }

  // ── Full two-way sync ────────────────────────────────────────

  Future<SyncResult> sync() async {
    if (_syncing || _familyCode == null) return const SyncResult();
    _syncing = true;
    state.value = state.value.copyWith(syncing: true);

    int pushed = 0;
    int failed = 0;

    try {
      // 1. Push queued local changes to Firestore
      final entries = await _queueDao.fetchAll();
      for (final entry in entries) {
        try {
          await _pushEntry(entry);
          await _queueDao.remove(entry.id!);
          pushed++;
        } catch (e) {
          debugPrint('Sync push failed for ${entry.module}/${entry.operation} '
              '#${entry.localId}: $e');
          failed++;
        }
      }

      // 2. Push health records with pending sync_status
      if (_healthService != null) {
        final pending = await _healthService!.getPendingRecords();
        for (final record in pending) {
          try {
            final docId = _docId('health_records', record.id!);
            await _collection('health_records').doc(docId).set({
              'child_id': record.childId,
              'record_type': record.type.name,
              'title': record.title,
              'description': record.description,
              'date': record.date?.toIso8601String(),
              'owner_uid': _uid,
              'local_id': record.id,
              'updated_at': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
            await _healthService!.markRecordSynced(record.id!,
                remoteId: docId);
            pushed++;
          } catch (e) {
            if (record.id != null) {
              await _healthService!.markRecordFailed(record.id!);
            }
            failed++;
          }
        }
      }

      // 3. Pull remote data from Firestore into local DB
      await _pullRemoteChanges();

      _lastSyncedAt = DateTime.now();
    } finally {
      _syncing = false;
      final pendingCount = await _queueDao.pendingCount();
      state.value = SyncState(
        syncing: false,
        lastSyncedAt: _lastSyncedAt,
        pendingCount: pendingCount,
        lastPushed: pushed,
        lastFailed: failed,
      );
    }

    return SyncResult(pushed: pushed, failed: failed);
  }

  // ── Push a single queue entry to Firestore ───────────────────

  Future<void> _pushEntry(SyncQueueEntry entry) async {
    switch (entry.module) {
      case 'schedule':
        await _pushSchedule(entry);
      case 'budget_entry':
        await _pushBudgetEntry(entry);
      case 'expense':
        await _pushExpense(entry);
      case 'health':
        await _pushHealth(entry);
    }
  }

  Future<void> _pushSchedule(SyncQueueEntry entry) async {
    final col = _collection('events');
    final docId = _docId('events', entry.localId);

    switch (entry.operation) {
      case 'create':
      case 'update':
        final data = entry.payloadMap;
        if (data == null) return;
        await col.doc(docId).set({
          'title': data['title'],
          'description': data['description'],
          'date': data['date'],
          'time': data['time'],
          'category': data['category'],
          'child_name': data['child_name'],
          'participants': data['participants'],
          'owner_uid': _uid,
          'local_id': entry.localId,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      case 'delete':
        await col.doc(docId).delete();
    }
  }

  Future<void> _pushBudgetEntry(SyncQueueEntry entry) async {
    final col = _collection('budget_entries');
    final docId = _docId('budget_entries', entry.localId);

    switch (entry.operation) {
      case 'create':
      case 'update':
        final data = entry.payloadMap;
        if (data == null) return;
        await col.doc(docId).set({
          'title': data['title'],
          'category': data['category'],
          'allocated_amount': data['allocated_amount'],
          'date': data['date'],
          'notes': data['notes'] ?? '',
          'owner_uid': _uid,
          'local_id': entry.localId,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      case 'delete':
        await col.doc(docId).delete();
    }
  }

  Future<void> _pushExpense(SyncQueueEntry entry) async {
    final col = _collection('expenses');
    final docId = _docId('expenses', entry.localId);

    switch (entry.operation) {
      case 'create':
      case 'update':
        final data = entry.payloadMap;
        if (data == null) return;
        await col.doc(docId).set({
          'name': data['name'],
          'category': data['category'],
          'amount': data['amount'],
          'date': data['date'],
          'owner_uid': _uid,
          'local_id': entry.localId,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      case 'delete':
        await col.doc(docId).delete();
    }
  }

  Future<void> _pushHealth(SyncQueueEntry entry) async {
    final col = _collection('health_records');
    final docId = _docId('health_records', entry.localId);

    switch (entry.operation) {
      case 'create':
      case 'update':
        final data = entry.payloadMap;
        if (data == null) return;
        await col.doc(docId).set({
          'child_id': data['child_id'],
          'record_type': data['type'],
          'title': data['title'],
          'description': data['description'],
          'date': data['date'],
          'owner_uid': _uid,
          'local_id': entry.localId,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      case 'delete':
        await col.doc(docId).delete();
    }
  }

  // ── Pull remote changes from Firestore ───────────────────────

  Future<void> _pullRemoteChanges() async {
    await Future.wait([
      _pullSchedule(),
      _pullBudget(),
      _pullHealth(),
    ]);
  }

  Future<void> _pullSchedule() async {
    try {
      final snapshot = await _collection('events').get();

      for (final doc in snapshot.docs) {
        final map = doc.data();
        // Skip docs owned by this device (already in local DB)
        if (map['owner_uid'] == _uid) continue;

        final event = ScheduleEvent(
          title: map['title'] as String? ?? '',
          description: map['description'] as String?,
          date: DateTime.tryParse(map['date'] as String? ?? '') ??
              DateTime.now(),
          time: map['time'] as String?,
          category: map['category'] as String?,
          childName: map['child_name'] as String?,
          participants: map['participants'] as String?,
        );

        // Try to find an existing local record with same doc ID stored
        // as a convention — insert if not found.
        final localId = map['local_id'] as int?;
        if (localId != null) {
          final existing = await _scheduleDao.fetchById(localId);
          if (existing != null) {
            await _scheduleDao.update(event.copyWith(id: localId));
          } else {
            await _scheduleDao.insert(event);
          }
        } else {
          await _scheduleDao.insert(event);
        }
      }
    } catch (e) {
      debugPrint('Pull schedule from Firestore failed: $e');
    }
  }

  Future<void> _pullBudget() async {
    try {
      final snapshot = await _collection('budget_entries').get();

      for (final doc in snapshot.docs) {
        final map = doc.data();
        if (map['owner_uid'] == _uid) continue;

        final entry = BudgetEntry(
          title: (map['title'] ?? '') as String,
          category: (map['category'] ?? 'Other') as String,
          allocatedAmount:
              (map['allocated_amount'] as num?)?.toDouble() ?? 0,
          date: DateTime.tryParse(map['date'] as String? ?? '') ??
              DateTime.now(),
          notes: (map['notes'] ?? '') as String,
        );

        await _budgetEntryRepo.add(entry);
      }
    } catch (e) {
      debugPrint('Pull budget from Firestore failed: $e');
    }
  }

  Future<void> _pullHealth() async {
    try {
      final snapshot = await _collection('health_records').get();

      for (final doc in snapshot.docs) {
        final map = doc.data();
        if (map['owner_uid'] == _uid) continue;

        final record = HealthRecord(
          childId: map['child_id'] as int? ?? 0,
          type: HealthRecordType.values.firstWhere(
            (e) => e.name == (map['record_type'] as String?),
            orElse: () => HealthRecordType.doctorNote,
          ),
          title: (map['title'] as String?) ?? '',
          description: (map['description'] as String?) ?? '',
          date: map['date'] != null
              ? DateTime.tryParse(map['date'] as String)
              : null,
          syncStatus: SyncStatus.synced,
          remoteId: doc.id,
        );

        await _healthDao.insert(record);
      }
    } catch (e) {
      debugPrint('Pull health from Firestore failed: $e');
    }
  }
}

/// Immutable snapshot of the sync service state for the UI.
class SyncState {
  final bool syncing;
  final DateTime? lastSyncedAt;
  final int pendingCount;
  final int lastPushed;
  final int lastFailed;

  const SyncState({
    this.syncing = false,
    this.lastSyncedAt,
    this.pendingCount = 0,
    this.lastPushed = 0,
    this.lastFailed = 0,
  });

  bool get hasPending => pendingCount > 0;
  bool get hasFailures => lastFailed > 0;

  SyncState copyWith({
    bool? syncing,
    DateTime? lastSyncedAt,
    int? pendingCount,
    int? lastPushed,
    int? lastFailed,
  }) =>
      SyncState(
        syncing: syncing ?? this.syncing,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        pendingCount: pendingCount ?? this.pendingCount,
        lastPushed: lastPushed ?? this.lastPushed,
        lastFailed: lastFailed ?? this.lastFailed,
      );
}

/// Result of a sync cycle — lets the UI show feedback.
class SyncResult {
  final int pushed;
  final int failed;

  const SyncResult({this.pushed = 0, this.failed = 0});

  bool get hasFailures => failed > 0;
  int get total => pushed + failed;
}
