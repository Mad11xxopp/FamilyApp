import 'notification_reminder.dart';

class NotificationEvent {
  final int? id;
  final int? reminderId;
  final String title;
  final String? message;
  final ReminderType category;
  final String? sourceModule;
  final int? sourceId;
  final DateTime? readAt;
  final DateTime? dismissedAt;
  final int? familyId;
  final DateTime createdAt;

  NotificationEvent({
    this.id,
    this.reminderId,
    required this.title,
    this.message,
    this.category = ReminderType.general,
    this.sourceModule,
    this.sourceId,
    this.readAt,
    this.dismissedAt,
    this.familyId,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get isRead => readAt != null;
  bool get isDismissed => dismissedAt != null;

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'reminder_id': reminderId,
    'title': title,
    'message': message,
    'category': category.name,
    'source_module': sourceModule,
    'source_id': sourceId,
    'read_at': readAt?.toIso8601String(),
    'dismissed_at': dismissedAt?.toIso8601String(),
    'family_id': familyId,
    'created_at': createdAt.toIso8601String(),
  };

  factory NotificationEvent.fromMap(Map<String, dynamic> map) =>
      NotificationEvent(
        id: map['id'] as int?,
        reminderId: map['reminder_id'] as int?,
        title: map['title'] as String,
        message: map['message'] as String?,
        category: ReminderType.values.firstWhere(
          (type) => type.name == (map['category'] as String?),
          orElse: () => ReminderType.general,
        ),
        sourceModule: map['source_module'] as String?,
        sourceId: map['source_id'] as int?,
        readAt:
            map['read_at'] == null
                ? null
                : DateTime.tryParse(map['read_at'] as String),
        dismissedAt:
            map['dismissed_at'] == null
                ? null
                : DateTime.tryParse(map['dismissed_at'] as String),
        familyId: map['family_id'] as int?,
        createdAt: DateTime.parse(map['created_at'] as String),
      );

  NotificationEvent copyWith({
    int? id,
    int? reminderId,
    String? title,
    String? message,
    ReminderType? category,
    String? sourceModule,
    int? sourceId,
    DateTime? readAt,
    DateTime? dismissedAt,
    int? familyId,
    DateTime? createdAt,
  }) => NotificationEvent(
    id: id ?? this.id,
    reminderId: reminderId ?? this.reminderId,
    title: title ?? this.title,
    message: message ?? this.message,
    category: category ?? this.category,
    sourceModule: sourceModule ?? this.sourceModule,
    sourceId: sourceId ?? this.sourceId,
    readAt: readAt ?? this.readAt,
    dismissedAt: dismissedAt ?? this.dismissedAt,
    familyId: familyId ?? this.familyId,
    createdAt: createdAt ?? this.createdAt,
  );
}
