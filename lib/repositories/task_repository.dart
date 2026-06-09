import 'dart:async';
import 'dart:convert';

import '../database/db_helper.dart';
import '../database/sync_queue_dao.dart';
import '../models/task.dart';

class TaskRepository {
  final DBHelper _db;
  final SyncQueueDao? _syncQueue;
  Future<void> Function()? onChangeQueued;

  TaskRepository(this._db, {SyncQueueDao? syncQueue}) : _syncQueue = syncQueue;

  Future<int> add(Task task, {bool enqueueSync = true}) async {
    final id = await _db.insert('tasks', task.toMap());
    if (enqueueSync) {
      await _enqueue(
        operation: 'create',
        localId: id,
        payload: task.copyWith(id: id).toMap(),
      );
    }
    return id;
  }

  Future<List<Task>> getAll() async {
    final rows = await _db.queryAll(
      'tasks',
      orderBy: 'priority DESC, due_date ASC',
    );
    return rows.map(Task.fromMap).toList();
  }

  Future<Task?> fetchById(int id) async {
    final rows = await _db.queryAll(
      'tasks',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Task.fromMap(rows.first);
  }

  Future<void> toggleDone(Task task, {bool enqueueSync = true}) async {
    final updated = task.copyWith(isDone: !task.isDone);
    await update(updated, enqueueSync: enqueueSync);
  }

  Future<void> update(Task task, {bool enqueueSync = true}) async {
    await _db.update('tasks', task.toMap(), id: task.id!);
    if (enqueueSync) {
      await _enqueue(
        operation: 'update',
        localId: task.id!,
        payload: task.toMap(),
      );
    }
  }

  Future<void> delete(int id, {bool enqueueSync = true}) async {
    await _db.delete('tasks', id: id);
    if (enqueueSync) {
      await _enqueue(operation: 'delete', localId: id);
    }
  }

  Future<void> upsertFromRemote(Task task) async {
    final id = task.id;
    if (id != null && await fetchById(id) != null) {
      await update(task, enqueueSync: false);
      return;
    }
    await add(task, enqueueSync: false);
  }

  Future<List<Task>> updatedSince(DateTime since) async {
    final rows = await _db.queryUpdatedSince('tasks', since);
    return rows.map(Task.fromMap).toList();
  }

  Future<void> _enqueue({
    required String operation,
    required int localId,
    Map<String, dynamic>? payload,
  }) async {
    final queue = _syncQueue;
    if (queue == null) return;
    await queue.enqueue(
      SyncQueueEntry(
        module: 'task',
        operation: operation,
        localId: localId,
        payload: payload == null ? null : jsonEncode(payload),
      ),
    );
    final callback = onChangeQueued;
    if (callback != null) {
      unawaited(callback());
    }
  }
}
