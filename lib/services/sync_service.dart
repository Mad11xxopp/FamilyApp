import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../database/sync_queue_dao.dart';
import '../database/document_dao.dart';
import '../database/schedule_event_dao.dart';
import '../database/health_record_dao.dart';
import '../database/notification_reminder_dao.dart';
import '../models/budget_entry.dart';
import '../models/chore.dart';
import '../models/family_document.dart';
import '../models/schedule_event.dart';
import '../models/health_record.dart';
import '../models/notification_reminder.dart';
import '../models/task.dart';
import '../repositories/budget_entry_repository.dart';
import '../repositories/chore_repository.dart';
import '../repositories/task_repository.dart';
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
/// families/{familyCode}/tasks/{docId}
/// families/{familyCode}/chores/{docId}
/// ```
class SyncService {
  final FirebaseFirestore _firestore;
  final SyncQueueDao _queueDao;
  final ScheduleEventDao _scheduleDao;
  final HealthRecordDao _healthDao;
  final BudgetEntryRepository _budgetEntryRepo;
  final TaskRepository _taskRepo;
  final ChoreRepository _choreRepo;
  final DocumentDao? _documentDao;
  final NotificationReminderDao? _notificationDao;

  HealthService? _healthService;
  String? _familyCode;

  DateTime? _lastSyncedAt;
  bool _syncing = false;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  final ValueNotifier<SyncState> state = ValueNotifier(const SyncState());

  SyncService({
    required SyncQueueDao queueDao,
    required ScheduleEventDao scheduleDao,
    required HealthRecordDao healthDao,
    required BudgetEntryRepository budgetEntryRepo,
    required TaskRepository taskRepo,
    required ChoreRepository choreRepo,
    DocumentDao? documentDao,
    NotificationReminderDao? notificationDao,
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _queueDao = queueDao,
       _scheduleDao = scheduleDao,
       _healthDao = healthDao,
       _budgetEntryRepo = budgetEntryRepo,
       _taskRepo = taskRepo,
       _choreRepo = choreRepo,
       _documentDao = documentDao,
       _notificationDao = notificationDao;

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
    _connectivitySub ??= Connectivity().onConnectivityChanged.listen((results) {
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
    await _queueDao.enqueue(
      SyncQueueEntry(
        module: module,
        operation: operation,
        localId: localId,
        payload: data != null ? jsonEncode(data) : null,
      ),
    );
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
          debugPrint(
            'Sync push failed for ${entry.module}/${entry.operation} '
            '#${entry.localId}: $e',
          );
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
            await _healthService!.markRecordSynced(record.id!, remoteId: docId);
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
      case 'task':
        await _pushTask(entry);
      case 'chores':
        await _pushChore(entry);
      case 'health':
        await _pushHealth(entry);
      case 'document':
        await _pushDocument(entry);
      case 'notification_reminder':
        await _pushNotificationReminder(entry);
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
          'family_id': data['family_id'],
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

  Future<void> _pushTask(SyncQueueEntry entry) async {
    final col = _collection('tasks');
    final docId = _docId('tasks', entry.localId);

    switch (entry.operation) {
      case 'create':
      case 'update':
        final data = entry.payloadMap;
        if (data == null) return;
        await col.doc(docId).set({
          'title': data['title'],
          'description': data['description'] ?? '',
          'is_done': data['is_done'] == 1 || data['is_done'] == true,
          'assigned_to': data['assigned_to'],
          'status': data['status'] ?? 'waiting',
          'task_type': data['task_type'] ?? 'general',
          'amount': data['amount'],
          'created_by': data['created_by'],
          'due_date': data['due_date'],
          'priority': data['priority'] ?? 1,
          'owner_uid': _uid,
          'local_id': entry.localId,
          'created_at': data['created_at'],
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      case 'delete':
        await col.doc(docId).delete();
    }
  }

  Future<void> _pushChore(SyncQueueEntry entry) async {
    final col = _collection('chores');
    final docId = _docId('chores', entry.localId);

    switch (entry.operation) {
      case 'create':
      case 'update':
        final data = entry.payloadMap;
        if (data == null) return;
        await col.doc(docId).set({
          'parent_id': data['parent_id'],
          'assigned_to_id': data['assigned_to_id'],
          'title': data['title'],
          'description': data['description'],
          'frequency': data['frequency'] ?? 'once',
          'due_date': data['due_date'],
          'reward_amount': data['reward_amount'] ?? 0,
          'is_completed':
              data['is_completed'] == 1 || data['is_completed'] == true,
          'completed_at': data['completed_at'],
          'proof_photo_path': data['proof_photo_path'],
          'proof_submitted_at': data['proof_submitted_at'],
          'proof_status': data['proof_status'] ?? 'none',
          'proof_reviewed_at': data['proof_reviewed_at'],
          'proof_reviewed_by': data['proof_reviewed_by'],
          'owner_uid': _uid,
          'local_id': entry.localId,
          'created_at': data['created_at'],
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

  Future<void> _pushDocument(SyncQueueEntry entry) async {
    final col = _collection('documents');
    final docId = _docId('documents', entry.localId);

    switch (entry.operation) {
      case 'create':
      case 'update':
        final data = entry.payloadMap;
        if (data == null) return;
        await col.doc(docId).set({
          ...data,
          'owner_uid': _uid,
          'local_id': entry.localId,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      case 'delete':
        await col.doc(docId).delete();
    }
  }

  Future<void> _pushNotificationReminder(SyncQueueEntry entry) async {
    final col = _collection('notification_reminders');
    final docId = _docId('notification_reminders', entry.localId);

    switch (entry.operation) {
      case 'create':
      case 'update':
        final data = entry.payloadMap;
        if (data == null) return;
        await col.doc(docId).set({
          ...data,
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
      _pullTasks(),
      _pullChores(),
      _pullHealth(),
      _pullDocuments(),
      _pullNotificationReminders(),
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
          date:
              DateTime.tryParse(map['date'] as String? ?? '') ?? DateTime.now(),
          time: map['time'] as String?,
          category: map['category'] as String?,
          childName: map['child_name'] as String?,
          participants: map['participants'] as String?,
          familyId: (map['family_id'] as num?)?.toInt(),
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
          allocatedAmount: (map['allocated_amount'] as num?)?.toDouble() ?? 0,
          date:
              DateTime.tryParse(map['date'] as String? ?? '') ?? DateTime.now(),
          notes: (map['notes'] ?? '') as String,
        );

        await _budgetEntryRepo.add(entry);
      }
    } catch (e) {
      debugPrint('Pull budget from Firestore failed: $e');
    }
  }

  Future<void> _pullTasks() async {
    try {
      final snapshot = await _collection('tasks').get();

      for (final doc in snapshot.docs) {
        final map = doc.data();
        final localId = (map['local_id'] as num?)?.toInt();
        final task = Task(
          id: localId,
          title: map['title'] as String? ?? '',
          description: map['description'] as String? ?? '',
          isDone: _readBool(map['is_done']),
          assignedTo: map['assigned_to'] as String?,
          status: map['status'] as String? ?? taskStatusWaiting,
          taskType: map['task_type'] as String? ?? taskTypeGeneral,
          amount: (map['amount'] as num?)?.toDouble(),
          createdBy: map['created_by'] as String?,
          dueDate:
              map['due_date'] != null
                  ? DateTime.tryParse(map['due_date'] as String)
                  : null,
          priority: (map['priority'] as num?)?.toInt() ?? 1,
          createdAt: _readDate(map['created_at']) ?? DateTime.now(),
          updatedAt: _readDate(map['updated_at']) ?? DateTime.now(),
        );

        await _taskRepo.upsertFromRemote(task);
      }
    } catch (e) {
      debugPrint('Pull tasks from Firestore failed: $e');
    }
  }

  Future<void> _pullChores() async {
    try {
      final snapshot = await _collection('chores').get();

      for (final doc in snapshot.docs) {
        final map = doc.data();
        final localId = (map['local_id'] as num?)?.toInt();
        if (localId == null) continue;

        final chore = Chore(
          id: localId,
          parentId: (map['parent_id'] as num?)?.toInt() ?? 0,
          assignedToId: (map['assigned_to_id'] as num?)?.toInt(),
          title: map['title'] as String? ?? '',
          description: map['description'] as String?,
          frequency: map['frequency'] as String? ?? 'once',
          dueDate: map['due_date'] as String?,
          rewardAmount: (map['reward_amount'] as num?)?.toDouble() ?? 0,
          isCompleted: _readBool(map['is_completed']),
          completedAt: map['completed_at'] as String?,
          proofPhotoPath: map['proof_photo_path'] as String?,
          proofSubmittedAt: map['proof_submitted_at'] as String?,
          proofStatus: map['proof_status'] as String? ?? 'none',
          proofReviewedAt: map['proof_reviewed_at'] as String?,
          proofReviewedBy: (map['proof_reviewed_by'] as num?)?.toInt(),
          createdAt:
              _readDate(map['created_at'])?.toIso8601String() ??
              DateTime.now().toIso8601String(),
          updatedAt:
              _readDate(map['updated_at'])?.toIso8601String() ??
              DateTime.now().toIso8601String(),
        );

        await _choreRepo.upsertFromRemote(chore);
      }
    } catch (e) {
      debugPrint('Pull chores from Firestore failed: $e');
    }
  }

  bool _readBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    return false;
  }

  DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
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
          date:
              map['date'] != null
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

  Future<void> _pullDocuments() async {
    final dao = _documentDao;
    if (dao == null) return;

    try {
      final snapshot = await _collection('documents').get();

      for (final doc in snapshot.docs) {
        final map = doc.data();
        if (map['owner_uid'] == _uid) continue;

        final localId = map['local_id'] as int?;
        final document = FamilyDocument.fromMap({
          ...map,
          if (localId != null) 'id': localId,
          'created_at':
              (map['created_at'] as String?) ??
              DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
          'sync_status': 'synced',
        });

        if (localId != null && await dao.fetchById(localId) != null) {
          await dao.update(document.copyWith(id: localId));
        } else {
          await dao.insert(document);
        }
      }
    } catch (e) {
      debugPrint('Pull documents from Firestore failed: $e');
    }
  }

  Future<void> _pullNotificationReminders() async {
    final dao = _notificationDao;
    if (dao == null) return;

    try {
      final snapshot = await _collection('notification_reminders').get();

      for (final doc in snapshot.docs) {
        final map = doc.data();
        if (map['owner_uid'] == _uid) continue;

        final localId = map['local_id'] as int?;
        final reminder = NotificationReminder.fromMap({
          ...map,
          if (localId != null) 'id': localId,
          'created_at':
              (map['created_at'] as String?) ??
              DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        });

        if (localId != null && await dao.fetchById(localId) != null) {
          await dao.update(reminder.copyWith(id: localId));
        } else {
          await dao.insert(reminder);
        }
      }
    } catch (e) {
      debugPrint('Pull notifications from Firestore failed: $e');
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
  }) => SyncState(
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
