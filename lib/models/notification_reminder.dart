enum ReminderType {
  general,
  event,
  medication,
  chore,
  shopping,
  document,
  allowance,
}

enum RepeatRule { none, daily, weekly, monthly }

enum NotificationChannel { push, inApp, both }

class NotificationReminder {
  final int? id;
  final String title;
  final String? message;
  final ReminderType reminderType;
  final DateTime scheduledAt;
  final int leadMinutes;
  final RepeatRule repeatRule;
  final String? assignedTo;
  final int? childId;
  final String? sourceModule;
  final int? sourceId;
  final NotificationChannel channel;
  final bool isEnabled;
  final DateTime? lastTriggeredAt;
  final int? familyId;
  final DateTime createdAt;
  final DateTime updatedAt;

  NotificationReminder({
    this.id,
    required this.title,
    this.message,
    this.reminderType = ReminderType.general,
    required this.scheduledAt,
    this.leadMinutes = 0,
    this.repeatRule = RepeatRule.none,
    this.assignedTo,
    this.childId,
    this.sourceModule,
    this.sourceId,
    this.channel = NotificationChannel.push,
    this.isEnabled = true,
    this.lastTriggeredAt,
    this.familyId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  DateTime get notifyAt => scheduledAt.subtract(Duration(minutes: leadMinutes));

  bool get isDue => isEnabled && notifyAt.isBefore(DateTime.now());

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'title': title,
    'message': message,
    'reminder_type': reminderType.name,
    'scheduled_at': scheduledAt.toIso8601String(),
    'lead_minutes': leadMinutes,
    'repeat_rule': repeatRule.name,
    'assigned_to': assignedTo,
    'child_id': childId,
    'source_module': sourceModule,
    'source_id': sourceId,
    'channel': _channelToStorage(channel),
    'is_enabled': isEnabled ? 1 : 0,
    'last_triggered_at': lastTriggeredAt?.toIso8601String(),
    'family_id': familyId,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  factory NotificationReminder.fromMap(Map<String, dynamic> map) =>
      NotificationReminder(
        id: map['id'] as int?,
        title: map['title'] as String,
        message: map['message'] as String?,
        reminderType: ReminderType.values.firstWhere(
          (type) => type.name == (map['reminder_type'] as String?),
          orElse: () => ReminderType.general,
        ),
        scheduledAt: DateTime.parse(map['scheduled_at'] as String),
        leadMinutes: ((map['lead_minutes'] as num?)?.toInt() ?? 0),
        repeatRule: RepeatRule.values.firstWhere(
          (rule) => rule.name == (map['repeat_rule'] as String?),
          orElse: () => RepeatRule.none,
        ),
        assignedTo: map['assigned_to'] as String?,
        childId: map['child_id'] as int?,
        sourceModule: map['source_module'] as String?,
        sourceId: (map['source_id'] as num?)?.toInt(),
        channel: _channelFromStorage(map['channel'] as String?),
        isEnabled: ((map['is_enabled'] as num?)?.toInt() ?? 1) == 1,
        lastTriggeredAt:
            map['last_triggered_at'] == null
                ? null
                : DateTime.tryParse(map['last_triggered_at'] as String),
        familyId: map['family_id'] as int?,
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );

  NotificationReminder copyWith({
    int? id,
    String? title,
    String? message,
    ReminderType? reminderType,
    DateTime? scheduledAt,
    int? leadMinutes,
    RepeatRule? repeatRule,
    String? assignedTo,
    int? childId,
    String? sourceModule,
    int? sourceId,
    NotificationChannel? channel,
    bool? isEnabled,
    DateTime? lastTriggeredAt,
    int? familyId,
    DateTime? updatedAt,
  }) => NotificationReminder(
    id: id ?? this.id,
    title: title ?? this.title,
    message: message ?? this.message,
    reminderType: reminderType ?? this.reminderType,
    scheduledAt: scheduledAt ?? this.scheduledAt,
    leadMinutes: leadMinutes ?? this.leadMinutes,
    repeatRule: repeatRule ?? this.repeatRule,
    assignedTo: assignedTo ?? this.assignedTo,
    childId: childId ?? this.childId,
    sourceModule: sourceModule ?? this.sourceModule,
    sourceId: sourceId ?? this.sourceId,
    channel: channel ?? this.channel,
    isEnabled: isEnabled ?? this.isEnabled,
    lastTriggeredAt: lastTriggeredAt ?? this.lastTriggeredAt,
    familyId: familyId ?? this.familyId,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );
}

String _channelToStorage(NotificationChannel channel) {
  switch (channel) {
    case NotificationChannel.push:
      return 'push';
    case NotificationChannel.inApp:
      return 'in_app';
    case NotificationChannel.both:
      return 'both';
  }
}

NotificationChannel _channelFromStorage(String? value) {
  switch (value) {
    case 'in_app':
    case 'inApp':
      return NotificationChannel.inApp;
    case 'both':
      return NotificationChannel.both;
    case 'push':
    default:
      return NotificationChannel.push;
  }
}
