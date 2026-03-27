import '../database/db_helper.dart';
import '../models/task.dart';

class TaskRepository {
  final DBHelper _db;
  TaskRepository(this._db);

  Future<int> add(Task task) =>
      _db.insert('tasks', task.toMap());

  Future<List<Task>> getAll() async {
    final rows = await _db.queryAll('tasks', orderBy: 'priority DESC, due_date ASC');
    return rows.map(Task.fromMap).toList();
  }

  Future<void> toggleDone(Task task) {
    final updated = task.copyWith(isDone: !task.isDone);
    return _db.update('tasks', updated.toMap(), id: task.id!);
  }

  Future<void> update(Task task) =>
      _db.update('tasks', task.toMap(), id: task.id!);

  Future<void> delete(int id) => _db.delete('tasks', id: id);

  Future<List<Task>> updatedSince(DateTime since) async {
    final rows = await _db.queryUpdatedSince('tasks', since);
    return rows.map(Task.fromMap).toList();
  }
}
