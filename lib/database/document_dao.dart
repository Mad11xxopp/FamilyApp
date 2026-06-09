import '../models/family_document.dart';
import 'db_helper.dart';

class DocumentDao {
  final DBHelper _db;

  DocumentDao(this._db);

  static const table = 'documents';

  Future<int> insert(FamilyDocument document) =>
      _db.insert(table, document.toMap());

  Future<List<FamilyDocument>> fetchAll({int? familyId}) async {
    final rows = await _db.queryAll(
      table,
      where: familyId == null ? null : 'family_id = ? OR family_id IS NULL',
      whereArgs: familyId == null ? null : [familyId],
      orderBy: 'folder_name ASC, updated_at DESC',
    );
    return rows.map(FamilyDocument.fromMap).toList();
  }

  Future<FamilyDocument?> fetchById(int id) async {
    final rows = await _db.queryAll(
      table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return FamilyDocument.fromMap(rows.first);
  }

  Future<void> update(FamilyDocument document) {
    assert(document.id != null, 'Cannot update a document without an id');
    return _db.update(table, document.toMap(), id: document.id!).then((_) {});
  }

  Future<void> delete(int id) => _db.delete(table, id: id).then((_) {});
}
