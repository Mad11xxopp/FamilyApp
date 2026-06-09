import 'dart:convert';

import '../database/db_helper.dart';
import '../database/schedule_event_dao.dart';
import '../database/sync_queue_dao.dart';
import '../models/schedule_event.dart';
import 'notification_manager.dart';
import 'role_service.dart';

/// Service layer for schedule / calendar operations.
///
/// All data is stored locally in SQLite (offline-first).
/// The UI never touches the database directly — it goes through this service.
class ScheduleService {
  final ScheduleEventDao _dao;
  final NotificationManager? _notifications;
  final RoleService? _roles;
  final SyncQueueDao? _queue;

  ScheduleService(
    DBHelper db, {
    NotificationManager? notifications,
    RoleService? roles,
    SyncQueueDao? queue,
  }) : _dao = ScheduleEventDao(db),
       _notifications = notifications,
       _roles = roles,
       _queue = queue;

  // ─── Queries ───────────────────────────────────────────────────────────────

  /// Return every event, ordered by date then time.
  Future<List<ScheduleEvent>> getEvents() async =>
      _forCurrentFamily(await _dao.fetchAll());

  /// Alias kept for backward-compatibility with existing screens.
  Future<List<ScheduleEvent>> getAllEvents() async =>
      _forCurrentFamily(await _dao.fetchAll());

  /// Return events that fall on a single calendar [date].
  Future<List<ScheduleEvent>> getEventsByDate(DateTime date) async =>
      _forCurrentFamily(await _dao.fetchByDate(date));

  /// Return events within an inclusive date range.
  Future<List<ScheduleEvent>> getEventsByDateRange(
    DateTime from,
    DateTime to,
  ) async => _forCurrentFamily(await _dao.fetchByDateRange(from, to));

  /// Return events within a whole month (useful for calendar dot indicators).
  Future<List<ScheduleEvent>> getEventsByMonth(int year, int month) async =>
      _forCurrentFamily(await _dao.fetchByMonth(year, month));

  /// Return upcoming events from today onwards (limited to [limit] rows).
  Future<List<ScheduleEvent>> getUpcomingEvents({int limit = 20}) async =>
      _forCurrentFamily(await _dao.fetchUpcoming(limit: limit));

  // ─── Mutations ─────────────────────────────────────────────────────────────

  /// Insert a new event and return the generated row id.
  Future<int> addEvent(ScheduleEvent event) async {
    final saved = _attachCurrentFamily(event);
    final id = await _dao.insert(saved);
    final withId = saved.copyWith(id: id);
    await _notifications?.scheduleForEvent(withId);
    await _enqueue('create', id, withId);
    return id;
  }

  /// Update an existing event. The event must have a non-null [id].
  Future<void> updateEvent(ScheduleEvent event) async {
    final updated = _attachCurrentFamily(
      event,
    ).copyWith(updatedAt: DateTime.now());
    await _dao.update(updated);
    await _notifications?.scheduleForEvent(updated);
    if (updated.id != null) {
      await _enqueue('update', updated.id!, updated);
    }
  }

  /// Delete the event with the given [id].
  Future<void> deleteEvent(int id) async {
    await _dao.delete(id);
    await _enqueue('delete', id, null);
  }

  int? get _currentFamilyId => _roles?.currentMember?.familyId;

  ScheduleEvent _attachCurrentFamily(ScheduleEvent event) {
    final familyId = _currentFamilyId;
    if (familyId == null || event.familyId != null) return event;
    return event.copyWith(familyId: familyId);
  }

  List<ScheduleEvent> _forCurrentFamily(List<ScheduleEvent> events) {
    final familyId = _currentFamilyId;
    if (familyId == null) return events;
    return events
        .where((event) => event.familyId == null || event.familyId == familyId)
        .toList();
  }

  Future<void> _enqueue(
    String operation,
    int localId,
    ScheduleEvent? event,
  ) async {
    await _queue?.enqueue(
      SyncQueueEntry(
        module: 'schedule',
        operation: operation,
        localId: localId,
        payload: event == null ? null : jsonEncode(event.toMap()),
      ),
    );
  }
}
