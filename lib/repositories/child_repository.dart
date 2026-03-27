import '../database/db_helper.dart';
import '../models/child.dart';

class ChildRepository {
  final DBHelper _db;
  ChildRepository(this._db);

  Future<int> add(Child child) =>
      _db.insert('children', child.toMap());

  Future<List<Child>> getAll() async {
    final rows = await _db.queryAll('children', orderBy: 'name ASC');
    return rows.map(Child.fromMap).toList();
  }

  Future<void> update(Child child) =>
      _db.update('children', child.toMap(), id: child.id!);

  Future<void> delete(int id) => _db.delete('children', id: id);

  /// Sync helper: rows changed since [since].
  Future<List<Child>> updatedSince(DateTime since) async {
    final rows = await _db.queryUpdatedSince('children', since);
    return rows.map(Child.fromMap).toList();
  }
}
