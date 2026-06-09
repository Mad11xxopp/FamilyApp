import '../models/emergency_contact.dart';
import 'db_helper.dart';

class EmergencyContactDao {
  final DBHelper _db;

  EmergencyContactDao(this._db);

  static const table = 'emergency_contacts';

  Future<int> insert(EmergencyContact contact) =>
      _db.insert(table, contact.toMap());

  Future<List<EmergencyContact>> fetchAll({int? familyId}) async {
    final rows = await _db.queryAll(
      table,
      where: familyId == null ? null : 'family_id = ? OR family_id IS NULL',
      whereArgs: familyId == null ? null : [familyId],
      orderBy: 'is_primary DESC, can_pickup DESC, name ASC',
    );
    return rows.map(EmergencyContact.fromMap).toList();
  }

  Future<List<EmergencyContact>> fetchForChild(int childId) async {
    final rows = await _db.queryAll(
      table,
      where: 'child_id = ? OR child_id IS NULL',
      whereArgs: [childId],
      orderBy: 'is_primary DESC, can_pickup DESC, name ASC',
    );
    return rows.map(EmergencyContact.fromMap).toList();
  }

  Future<void> update(EmergencyContact contact) {
    assert(contact.id != null, 'Cannot update a contact without an id');
    return _db.update(table, contact.toMap(), id: contact.id!).then((_) {});
  }

  Future<void> delete(int id) => _db.delete(table, id: id).then((_) {});
}
