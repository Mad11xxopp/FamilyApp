import '../database/db_helper.dart';
import '../models/child.dart';

class ChildRepository {
  final DBHelper _db;
  ChildRepository(this._db);

  Future<int> add(Child child) => _db.insert('children', child.toMap());

  Future<List<Child>> getAll() async {
    final rows = await _db.queryAll('children', orderBy: 'name ASC');
    return rows.map(Child.fromMap).toList();
  }

  /// UI-safe child lookup. If there is no active family, returns an empty list
  /// instead of leaking unscoped or other-family child profiles.
  Future<List<Child>> getVisibleForFamily(int? familyId) {
    if (familyId == null) return Future.value(const <Child>[]);
    return getByFamilyId(familyId);
  }

  /// Get children for a specific family
  Future<List<Child>> getByFamilyId(int familyId) async {
    final rows = await _db.queryAll(
      'children',
      where: 'family_id = ?',
      whereArgs: [familyId],
      orderBy: 'name ASC',
    );
    return rows.map(Child.fromMap).toList();
  }

  Future<Child?> getByIdInFamily(int id, int? familyId) async {
    if (familyId == null) return null;
    final rows = await _db.queryAll(
      'children',
      where: 'id = ? AND family_id = ?',
      whereArgs: [id, familyId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Child.fromMap(rows.first);
  }

  Future<Child?> getById(int id) async {
    final rows = await _db.queryAll(
      'children',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Child.fromMap(rows.first);
  }

  Future<Child?> getByLinkedUserId(String uid) async {
    final rows = await _db.queryAll(
      'children',
      where: 'linked_user_id = ?',
      whereArgs: [uid],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Child.fromMap(rows.first);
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
