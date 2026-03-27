import '../database/db_helper.dart';
import '../models/routine.dart';

class RoutineRepository {
  final DBHelper _db;
  RoutineRepository(this._db);

  Future<int> add(Routine routine) =>
      _db.insert('routines', routine.toMap());

  Future<List<Routine>> getAll() async {
    final rows = await _db.queryAll('routines', orderBy: 'day_of_week ASC, time ASC');
    return rows.map(Routine.fromMap).toList();
  }

  Future<List<Routine>> getByDay(String dayOfWeek) async {
    final rows = await _db.queryAll(
      'routines',
      where: 'day_of_week = ?',
      whereArgs: [dayOfWeek],
      orderBy: 'time ASC',
    );
    return rows.map(Routine.fromMap).toList();
  }

  Future<void> update(Routine routine) =>
      _db.update('routines', routine.toMap(), id: routine.id!);

  Future<void> delete(int id) => _db.delete('routines', id: id);

  Future<List<Routine>> updatedSince(DateTime since) async {
    final rows = await _db.queryUpdatedSince('routines', since);
    return rows.map(Routine.fromMap).toList();
  }
}
