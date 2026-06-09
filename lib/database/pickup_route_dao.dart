import '../models/pickup_route.dart';
import 'db_helper.dart';

class PickupRouteDao {
  final DBHelper _db;

  PickupRouteDao(this._db);

  static const table = 'pickup_routes';

  Future<int> insert(PickupRoute route) => _db.insert(table, route.toMap());

  Future<List<PickupRoute>> fetchAll({int? familyId}) async {
    final rows = await _db.queryAll(
      table,
      where: familyId == null ? null : 'family_id = ? OR family_id IS NULL',
      whereArgs: familyId == null ? null : [familyId],
      orderBy: 'is_active DESC, departure_time ASC, title ASC',
    );
    return rows.map(PickupRoute.fromMap).toList();
  }

  Future<PickupRoute?> fetchById(int id) async {
    final rows = await _db.queryAll(
      table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PickupRoute.fromMap(rows.first);
  }

  Future<void> update(PickupRoute route) {
    assert(route.id != null, 'Cannot update a route without an id');
    return _db.update(table, route.toMap(), id: route.id!).then((_) {});
  }

  Future<void> delete(int id) => _db.delete(table, id: id).then((_) {});
}
