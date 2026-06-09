import 'dart:convert';

import '../database/sync_queue_dao.dart';
import '../database/notification_reminder_dao.dart';
import '../models/notification_reminder.dart';
import 'audit_log_service.dart';
import 'role_service.dart';

class NotificationService {
  final NotificationReminderDao _dao;
  final RoleService _roles;
  final AuditLogService? _audit;
  final SyncQueueDao? _queue;

  NotificationService({
    required NotificationReminderDao dao,
    required RoleService roles,
    AuditLogService? audit,
    SyncQueueDao? queue,
  }) : _dao = dao,
       _roles = roles,
       _audit = audit,
       _queue = queue;

  Future<List<NotificationReminder>> getReminders() =>
      _dao.fetchAll(familyId: _roles.currentMember?.familyId);

  Future<List<NotificationReminder>> getDueReminders({DateTime? until}) =>
      _dao.fetchDue(
        until: until ?? DateTime.now(),
        familyId: _roles.currentMember?.familyId,
      );

  Future<NotificationReminder?> getReminderById(int id) => _dao.fetchById(id);

  Future<NotificationReminder?> getReminderForSource({
    required String sourceModule,
    required int sourceId,
  }) => _dao.fetchBySource(
    sourceModule: sourceModule,
    sourceId: sourceId,
    familyId: _roles.currentMember?.familyId,
  );

  Future<int> addReminder(NotificationReminder reminder) async {
    final familyId = reminder.familyId ?? _roles.currentMember?.familyId;
    final saved = reminder.copyWith(familyId: familyId);
    final id = await _dao.insert(saved);
    await _enqueue('create', id, saved.copyWith(id: id));
    await _audit?.record(
      action: 'create',
      targetType: 'notification_reminder',
      targetId: id,
      summary: 'Added reminder "${reminder.title}"',
      familyId: familyId,
    );
    return id;
  }

  Future<void> updateReminder(NotificationReminder reminder) async {
    final updated = reminder.copyWith(updatedAt: DateTime.now());
    await _dao.update(updated);
    if (updated.id != null) {
      await _enqueue('update', updated.id!, updated);
    }
    await _audit?.record(
      action: 'update',
      targetType: 'notification_reminder',
      targetId: reminder.id,
      summary: 'Updated reminder "${reminder.title}"',
      familyId: reminder.familyId,
    );
  }

  Future<void> setEnabled(NotificationReminder reminder, bool enabled) async {
    await updateReminder(reminder.copyWith(isEnabled: enabled));
  }

  Future<void> markTriggered(NotificationReminder reminder) async {
    await _dao.update(
      reminder.copyWith(
        lastTriggeredAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> deleteReminder(NotificationReminder reminder) async {
    if (reminder.id == null) return;
    await _dao.delete(reminder.id!);
    await _enqueue('delete', reminder.id!, null);
    await _audit?.record(
      action: 'delete',
      targetType: 'notification_reminder',
      targetId: reminder.id,
      summary: 'Deleted reminder "${reminder.title}"',
      familyId: reminder.familyId,
    );
  }

  Future<void> _enqueue(
    String operation,
    int localId,
    NotificationReminder? reminder,
  ) async {
    await _queue?.enqueue(
      SyncQueueEntry(
        module: 'notification_reminder',
        operation: operation,
        localId: localId,
        payload: reminder == null ? null : jsonEncode(reminder.toMap()),
      ),
    );
  }
}
