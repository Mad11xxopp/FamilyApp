import 'package:sqflite/sqflite.dart';

import '../models/schedule_event.dart';
import 'db_helper.dart';

/// Data-access object for the `events` (schedule_events) table.
///
/// Provides typed CRUD operations that map directly to [ScheduleEvent].
/// All data is persisted in the local SQLite database (offline-first).
class ScheduleEventDao {
  final DBHelper _db;

  ScheduleEventDao(this._db);

  // ─── Table definition ──────────────────────────────────────────────────────

  /// Table name used in the SQLite database.
  static const table = 'events';

  /// SQL statement that creates the schedule_events table.
  ///
  /// Called from [DBHelper._onCreate] during first-time database setup.
  /// Participants are stored as a comma-separated TEXT string so the
  /// schema stays simple (no join table needed for a student project).
  static const createTableSQL = '''
    CREATE TABLE $table (
      id            INTEGER PRIMARY KEY AUTOINCREMENT,
      title         TEXT    NOT NULL,
      description   TEXT,
      date          TEXT    NOT NULL,
      time          TEXT,
      child_name    TEXT,
      participants  TEXT,
      category      TEXT,
      created_at    TEXT    NOT NULL,
      updated_at    TEXT    NOT NULL
    )
  ''';

  /// Migration helper — adds the `participants` column to an existing
  /// `events` table that was created before this field existed.
  static const addParticipantsColumnSQL =
      'ALTER TABLE $table ADD COLUMN participants TEXT';

  // ─── Fetch ─────────────────────────────────────────────────────────────────

  /// Return every event, ordered by date then time.
  Future<List<ScheduleEvent>> fetchAll() async {
    final rows = await _db.queryAll(
      table,
      orderBy: 'date ASC, time ASC',
    );
    return rows.map(ScheduleEvent.fromMap).toList();
  }

  /// Return a single event by its [id], or `null` if not found.
  Future<ScheduleEvent?> fetchById(int id) async {
    final db = await _db.database;
    final rows = await db.query(
      table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ScheduleEvent.fromMap(rows.first);
  }

  /// Return events that fall on a single calendar [date].
  Future<List<ScheduleEvent>> fetchByDate(DateTime date) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));
    final rows = await _db.queryAll(
      table,
      where: 'date >= ? AND date < ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'time ASC',
    );
    return rows.map(ScheduleEvent.fromMap).toList();
  }

  /// Return events within an inclusive date range [from] .. [to].
  Future<List<ScheduleEvent>> fetchByDateRange(
      DateTime from, DateTime to) async {
    final start = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day).add(const Duration(days: 1));
    final rows = await _db.queryAll(
      table,
      where: 'date >= ? AND date < ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'date ASC, time ASC',
    );
    return rows.map(ScheduleEvent.fromMap).toList();
  }

  /// Return events within a given month.
  Future<List<ScheduleEvent>> fetchByMonth(int year, int month) async {
    final start = DateTime(year, month);
    final end = DateTime(year, month + 1);
    final rows = await _db.queryAll(
      table,
      where: 'date >= ? AND date < ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'date ASC, time ASC',
    );
    return rows.map(ScheduleEvent.fromMap).toList();
  }

  /// Return upcoming events from today onwards.
  Future<List<ScheduleEvent>> fetchUpcoming({int limit = 20}) async {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final rows = await _db.queryAll(
      table,
      where: 'date >= ?',
      whereArgs: [start.toIso8601String()],
      orderBy: 'date ASC, time ASC',
      limit: limit,
    );
    return rows.map(ScheduleEvent.fromMap).toList();
  }

  /// Return rows updated after [since] — used by the sync service.
  Future<List<ScheduleEvent>> fetchUpdatedSince(DateTime since) async {
    final rows = await _db.queryUpdatedSince(table, since);
    return rows.map(ScheduleEvent.fromMap).toList();
  }

  // ─── Insert ────────────────────────────────────────────────────────────────

  /// Insert a new event and return the auto-generated row id.
  Future<int> insert(ScheduleEvent event) =>
      _db.insert(table, event.toMap());

  // ─── Update ────────────────────────────────────────────────────────────────

  /// Update an existing event. The event must have a non-null [id].
  Future<void> update(ScheduleEvent event) {
    assert(event.id != null, 'Cannot update an event without an id');
    return _db.update(table, event.toMap(), id: event.id!).then((_) {});
  }

  // ─── Delete ────────────────────────────────────────────────────────────────

  /// Delete the event with the given [id].
  Future<void> delete(int id) =>
      _db.delete(table, id: id).then((_) {});

  /// Delete every event in the table (useful for testing or full reset).
  Future<void> deleteAll() async {
    final db = await _db.database;
    await db.delete(table);
  }
}
