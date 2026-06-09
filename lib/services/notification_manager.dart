import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/notification_event_dao.dart';
import '../models/chore.dart';
import '../models/notification_event.dart';
import '../models/notification_preferences.dart';
import '../models/notification_reminder.dart';
import '../models/schedule_event.dart';
import 'notification_service.dart';
import 'role_service.dart';

abstract class NotificationRemoteSync {
  Future<void> markRead(int remoteId);
  Future<void> delete(int remoteId);
}

class NotificationManager extends ChangeNotifier {
  static const _preferencesKey = 'notification_preferences_v1';

  final NotificationService _service;
  final NotificationEventDao _eventDao;
  final RoleService _roles;

  final ValueNotifier<NotificationEvent?> foregroundEvent =
      ValueNotifier<NotificationEvent?>(null);

  NotificationPreferences _preferences = NotificationPreferences.defaults();
  List<NotificationEvent> _events = const [];
  int _unreadCount = 0;
  Timer? _backgroundTimer;
  NotificationRemoteSync? _remoteSync;
  bool _started = false;
  bool _checkingDue = false;

  NotificationManager({
    required NotificationService service,
    required NotificationEventDao eventDao,
    required RoleService roles,
  }) : _service = service,
       _eventDao = eventDao,
       _roles = roles;

  List<NotificationEvent> get events => List.unmodifiable(_events);
  int get unreadCount => _unreadCount;
  NotificationPreferences get preferences => _preferences;

  int? get _familyId => _roles.currentMember?.familyId;

  set remoteSync(NotificationRemoteSync? value) => _remoteSync = value;

  Future<void> start() async {
    await _loadPreferences();
    await refresh();
    await runDueCheck();

    if (_started) return;
    _started = true;
    _backgroundTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => runDueCheck(),
    );
  }

  void stop() {
    _backgroundTimer?.cancel();
    _backgroundTimer = null;
    _started = false;
  }

  Future<void> refresh() async {
    final familyId = _familyId;
    final results = await Future.wait<Object>([
      _eventDao.fetchRecent(familyId: familyId),
      _eventDao.unreadCount(familyId: familyId),
    ]);

    _events = results[0] as List<NotificationEvent>;
    _unreadCount = results[1] as int;
    notifyListeners();
  }

  Future<void> runDueCheck() async {
    if (_checkingDue) return;
    _checkingDue = true;

    try {
      final due = await _service.getDueReminders();
      if (due.isEmpty) {
        await refresh();
        return;
      }

      final now = DateTime.now();
      var delivered = false;
      for (final reminder in due) {
        if (!reminder.isEnabled ||
            !_preferences.enabledFor(reminder.reminderType) ||
            _alreadyDelivered(reminder)) {
          continue;
        }

        await _deliverReminder(reminder);
        await _advanceReminder(reminder, now);
        delivered = true;
      }

      if (delivered) {
        await refresh();
      }
    } finally {
      _checkingDue = false;
    }
  }

  Future<int> scheduleReminder(NotificationReminder reminder) async {
    final id = await _service.addReminder(
      reminder.copyWith(familyId: reminder.familyId ?? _familyId),
    );
    await refresh();
    return id;
  }

  Future<int?> scheduleForEvent(ScheduleEvent event) async {
    final scheduledAt = _dateTimeForEvent(event);
    if (scheduledAt.isBefore(DateTime.now())) return null;

    final category = _typeForEvent(event);
    return _upsertModuleReminder(
      sourceModule: 'schedule',
      sourceId: event.id,
      title: 'Upcoming: ${event.title}',
      message: _eventMessage(event),
      category: category,
      scheduledAt: scheduledAt,
      childName: event.childName,
      familyId: event.familyId,
    );
  }

  Future<int?> scheduleHealthReminder({
    required String title,
    required DateTime scheduledAt,
    int? childId,
    String? message,
    int? sourceId,
    RepeatRule repeatRule = RepeatRule.none,
  }) => _upsertModuleReminder(
    sourceModule: 'health',
    sourceId: sourceId,
    title: title,
    message: message,
    category: ReminderType.medication,
    scheduledAt: scheduledAt,
    childId: childId,
    repeatRule: repeatRule,
  );

  Future<int?> scheduleShoppingReminder({
    required String title,
    required DateTime scheduledAt,
    int? sourceId,
    String? message,
    RepeatRule repeatRule = RepeatRule.none,
  }) => _upsertModuleReminder(
    sourceModule: 'shopping',
    sourceId: sourceId,
    title: title,
    message: message,
    category: ReminderType.shopping,
    scheduledAt: scheduledAt,
    repeatRule: repeatRule,
  );

  Future<int?> scheduleChoreReminder(Chore chore) async {
    if (chore.isCompleted || chore.dueDate == null) return null;
    final dueAt = DateTime.tryParse(chore.dueDate!);
    if (dueAt == null || dueAt.isBefore(DateTime.now())) return null;

    return _upsertModuleReminder(
      sourceModule: 'chores',
      sourceId: chore.id,
      title: 'Chore due: ${chore.title}',
      message: chore.description,
      category: ReminderType.chore,
      scheduledAt: dueAt,
      childId: chore.assignedToId,
      repeatRule: _repeatForChore(chore),
    );
  }

  Future<int?> scheduleAllowanceReminder({
    required int allowanceId,
    required String title,
    required DateTime scheduledAt,
    String? message,
    RepeatRule repeatRule = RepeatRule.none,
  }) => _upsertModuleReminder(
    sourceModule: 'allowance',
    sourceId: allowanceId,
    title: title,
    message: message,
    category: ReminderType.allowance,
    scheduledAt: scheduledAt,
    repeatRule: repeatRule,
  );

  Future<int?> showImmediate({
    required String title,
    String? message,
    ReminderType category = ReminderType.general,
    String? sourceModule,
    int? sourceId,
    int? familyId,
    bool respectPreferences = true,
  }) async {
    if (respectPreferences && !_preferences.enabledFor(category)) return null;
    return _storeNotification(
      NotificationEvent(
        title: title,
        message: message,
        category: category,
        sourceModule: sourceModule,
        sourceId: sourceId,
        familyId: familyId ?? _familyId,
      ),
    );
  }

  Future<int?> importRemoteNotification({
    required int remoteId,
    required String title,
    String? message,
    ReminderType category = ReminderType.general,
    String? sourceModule,
    String? sourceId,
    DateTime? readAt,
    DateTime? createdAt,
    bool emitForeground = false,
  }) async {
    final existing = await _eventDao.fetchBySource(
      sourceModule: 'backend_notification',
      sourceId: remoteId,
      familyId: _familyId,
    );
    if (existing != null) return existing.id;

    return _storeNotification(
      NotificationEvent(
        title: title,
        message: message,
        category: category,
        sourceModule: 'backend_notification',
        sourceId: remoteId,
        readAt: readAt,
        familyId: _familyId,
        createdAt: createdAt,
      ),
      emitForeground: emitForeground,
    );
  }

  Future<void> markAsRead(NotificationEvent event) async {
    if (event.id == null) return;
    await _eventDao.markRead(event.id!);
    if (event.sourceModule == 'backend_notification' &&
        event.sourceId != null) {
      await _remoteSync?.markRead(event.sourceId!);
    }
    await refresh();
  }

  Future<void> markAllAsRead() async {
    await _eventDao.markAllRead(familyId: _familyId);
    await refresh();
  }

  Future<void> dismiss(NotificationEvent event) async {
    if (event.id == null) return;
    await _eventDao.dismiss(event.id!);
    if (event.sourceModule == 'backend_notification' &&
        event.sourceId != null) {
      await _remoteSync?.delete(event.sourceId!);
    }
    await refresh();
  }

  Future<void> updatePreferences(NotificationPreferences preferences) async {
    _preferences = preferences;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_preferencesKey, jsonEncode(preferences.toJson()));
    notifyListeners();
    await runDueCheck();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_preferencesKey);
    if (raw == null) return;
    try {
      _preferences = NotificationPreferences.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      _preferences = NotificationPreferences.defaults();
    }
  }

  Future<int?> _upsertModuleReminder({
    required String sourceModule,
    required int? sourceId,
    required String title,
    required ReminderType category,
    required DateTime scheduledAt,
    String? message,
    String? childName,
    int? childId,
    int? familyId,
    RepeatRule? repeatRule,
  }) async {
    if (!_preferences.enabledFor(category)) return null;
    final scopedFamilyId = familyId ?? _familyId;
    final reminder = NotificationReminder(
      title: title,
      message: message,
      reminderType: category,
      scheduledAt: scheduledAt,
      leadMinutes: _preferences.defaultLeadMinutes,
      repeatRule: repeatRule ?? _preferences.defaultRepeatRule,
      assignedTo: childName,
      childId: childId,
      sourceModule: sourceModule,
      sourceId: sourceId,
      channel: NotificationChannel.both,
      familyId: scopedFamilyId,
    );

    if (sourceId != null) {
      final existing = await _service.getReminderForSource(
        sourceModule: sourceModule,
        sourceId: sourceId,
      );
      if (existing != null) {
        await _service.updateReminder(
          existing.copyWith(
            title: title,
            message: message,
            reminderType: category,
            scheduledAt: scheduledAt,
            leadMinutes: _preferences.defaultLeadMinutes,
            repeatRule: repeatRule ?? _preferences.defaultRepeatRule,
            assignedTo: childName,
            childId: childId,
            sourceModule: sourceModule,
            sourceId: sourceId,
            channel: NotificationChannel.both,
            isEnabled: true,
            familyId: scopedFamilyId,
          ),
        );
        await refresh();
        return existing.id;
      }
    }

    return scheduleReminder(reminder);
  }

  Future<void> _deliverReminder(NotificationReminder reminder) async {
    await _storeNotification(
      NotificationEvent(
        reminderId: reminder.id,
        title: reminder.title,
        message: reminder.message,
        category: reminder.reminderType,
        sourceModule: reminder.sourceModule,
        sourceId: reminder.sourceId,
        familyId: reminder.familyId ?? _familyId,
      ),
    );
  }

  Future<int> _storeNotification(
    NotificationEvent event, {
    bool emitForeground = true,
  }) async {
    final id = await _eventDao.insert(event);
    final saved = event.copyWith(id: id);
    if (emitForeground) {
      foregroundEvent.value = saved;
    }
    await refresh();
    return id;
  }

  Future<void> _advanceReminder(
    NotificationReminder reminder,
    DateTime now,
  ) async {
    if (reminder.repeatRule == RepeatRule.none) {
      await _service.markTriggered(reminder);
      return;
    }

    var next = _nextScheduledAt(reminder.scheduledAt, reminder.repeatRule);
    while (next
        .subtract(Duration(minutes: reminder.leadMinutes))
        .isBefore(now)) {
      next = _nextScheduledAt(next, reminder.repeatRule);
    }

    await _service.updateReminder(
      reminder.copyWith(scheduledAt: next, lastTriggeredAt: now),
    );
  }

  bool _alreadyDelivered(NotificationReminder reminder) {
    final triggeredAt = reminder.lastTriggeredAt;
    return triggeredAt != null && !triggeredAt.isBefore(reminder.notifyAt);
  }

  DateTime _nextScheduledAt(DateTime current, RepeatRule repeatRule) {
    switch (repeatRule) {
      case RepeatRule.daily:
        return current.add(const Duration(days: 1));
      case RepeatRule.weekly:
        return current.add(const Duration(days: 7));
      case RepeatRule.monthly:
        final nextMonth = DateTime(
          current.year,
          current.month + 1,
          1,
          current.hour,
          current.minute,
        );
        final lastDay = DateTime(nextMonth.year, nextMonth.month + 1, 0).day;
        final day = current.day.clamp(1, lastDay).toInt();
        return DateTime(
          nextMonth.year,
          nextMonth.month,
          day,
          current.hour,
          current.minute,
        );
      case RepeatRule.none:
        return current;
    }
  }

  DateTime _dateTimeForEvent(ScheduleEvent event) {
    final parsedTime = _parseTime(event.time);
    final defaultHour =
        event.date.hour == 0 && event.date.minute == 0 ? 9 : event.date.hour;
    return DateTime(
      event.date.year,
      event.date.month,
      event.date.day,
      parsedTime?.hour ?? defaultHour,
      parsedTime?.minute ?? event.date.minute,
    );
  }

  ({int hour, int minute})? _parseTime(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final normalized = value.trim().toLowerCase();
    final match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(normalized);
    if (match == null) return null;
    var hour = int.tryParse(match.group(1) ?? '');
    final minute = int.tryParse(match.group(2) ?? '');
    if (hour == null || minute == null) return null;
    if (normalized.contains('pm') && hour < 12) hour += 12;
    if (normalized.contains('am') && hour == 12) hour = 0;
    return (hour: hour.clamp(0, 23), minute: minute.clamp(0, 59));
  }

  ReminderType _typeForEvent(ScheduleEvent event) {
    switch (event.category) {
      case 'medical':
        return ReminderType.medication;
      case 'shopping':
        return ReminderType.shopping;
      default:
        return ReminderType.event;
    }
  }

  String? _eventMessage(ScheduleEvent event) {
    final parts = [
      if (event.description != null && event.description!.trim().isNotEmpty)
        event.description!.trim(),
      if (event.childName != null && event.childName!.trim().isNotEmpty)
        'For ${event.childName}',
      if (event.time != null && event.time!.trim().isNotEmpty)
        'At ${event.time}',
    ];
    return parts.isEmpty ? null : parts.join(' - ');
  }

  RepeatRule _repeatForChore(Chore chore) {
    switch (chore.frequency) {
      case 'daily':
        return RepeatRule.daily;
      case 'weekly':
        return RepeatRule.weekly;
      case 'monthly':
        return RepeatRule.monthly;
      default:
        return RepeatRule.none;
    }
  }

  @override
  void dispose() {
    stop();
    foregroundEvent.dispose();
    super.dispose();
  }
}
