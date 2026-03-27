import '../database/db_helper.dart';
import '../models/event.dart';

class EventRepository {
  final DBHelper _db;
  EventRepository(this._db);

  Future<int> add(Event event) =>
      _db.insert('events', event.toMap());

  Future<List<Event>> getAll() async {
    final rows = await _db.queryAll('events', orderBy: 'date ASC');
    return rows.map(Event.fromMap).toList();
  }

  Future<List<Event>> getByDate(DateTime date) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));
    final rows = await _db.queryAll(
      'events',
      where: 'date >= ? AND date < ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'time ASC',
    );
    return rows.map(Event.fromMap).toList();
  }

  Future<void> update(Event event) =>
      _db.update('events', event.toMap(), id: event.id!);

  Future<void> delete(int id) => _db.delete('events', id: id);

  Future<List<Event>> updatedSince(DateTime since) async {
    final rows = await _db.queryUpdatedSince('events', since);
    return rows.map(Event.fromMap).toList();
  }
}
