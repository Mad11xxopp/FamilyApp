import '../database/db_helper.dart';
import '../database/schedule_event_dao.dart';
import '../models/schedule_event.dart';

/// Service layer for schedule / calendar operations.
///
/// All data is stored locally in SQLite (offline-first).
/// The UI never touches the database directly — it goes through this service.
class ScheduleService {
  final ScheduleEventDao _dao;

  ScheduleService(DBHelper db) : _dao = ScheduleEventDao(db);

  // ─── Queries ───────────────────────────────────────────────────────────────

  /// Return every event, ordered by date then time.
  Future<List<ScheduleEvent>> getEvents() => _dao.fetchAll();

  /// Alias kept for backward-compatibility with existing screens.
  Future<List<ScheduleEvent>> getAllEvents() => _dao.fetchAll();

  /// Return events that fall on a single calendar [date].
  Future<List<ScheduleEvent>> getEventsByDate(DateTime date) =>
      _dao.fetchByDate(date);

  /// Return events within an inclusive date range.
  Future<List<ScheduleEvent>> getEventsByDateRange(
          DateTime from, DateTime to) =>
      _dao.fetchByDateRange(from, to);

  /// Return events within a whole month (useful for calendar dot indicators).
  Future<List<ScheduleEvent>> getEventsByMonth(int year, int month) =>
      _dao.fetchByMonth(year, month);

  /// Return upcoming events from today onwards (limited to [limit] rows).
  Future<List<ScheduleEvent>> getUpcomingEvents({int limit = 20}) =>
      _dao.fetchUpcoming(limit: limit);

  // ─── Mutations ─────────────────────────────────────────────────────────────

  /// Insert a new event and return the generated row id.
  Future<int> addEvent(ScheduleEvent event) => _dao.insert(event);

  /// Update an existing event. The event must have a non-null [id].
  Future<void> updateEvent(ScheduleEvent event) => _dao.update(event);

  /// Delete the event with the given [id].
  Future<void> deleteEvent(int id) => _dao.delete(id);
}
