import 'notification_reminder.dart';

class NotificationPreferences {
  final Set<ReminderType> enabledCategories;
  final bool soundEnabled;
  final int defaultLeadMinutes;
  final RepeatRule defaultRepeatRule;

  const NotificationPreferences({
    required this.enabledCategories,
    this.soundEnabled = true,
    this.defaultLeadMinutes = 30,
    this.defaultRepeatRule = RepeatRule.none,
  });

  factory NotificationPreferences.defaults() =>
      NotificationPreferences(enabledCategories: ReminderType.values.toSet());

  bool enabledFor(ReminderType type) => enabledCategories.contains(type);

  Map<String, dynamic> toJson() => {
    'enabled_categories': enabledCategories.map((e) => e.name).toList(),
    'sound_enabled': soundEnabled,
    'default_lead_minutes': defaultLeadMinutes,
    'default_repeat_rule': defaultRepeatRule.name,
  };

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    final categories =
        (json['enabled_categories'] as List?)
            ?.whereType<String>()
            .map(
              (name) => ReminderType.values.firstWhere(
                (type) => type.name == name,
                orElse: () => ReminderType.general,
              ),
            )
            .toSet();

    return NotificationPreferences(
      enabledCategories:
          categories == null || categories.isEmpty
              ? ReminderType.values.toSet()
              : categories,
      soundEnabled: (json['sound_enabled'] as bool?) ?? true,
      defaultLeadMinutes: (json['default_lead_minutes'] as int?) ?? 30,
      defaultRepeatRule: RepeatRule.values.firstWhere(
        (rule) => rule.name == (json['default_repeat_rule'] as String?),
        orElse: () => RepeatRule.none,
      ),
    );
  }

  NotificationPreferences copyWith({
    Set<ReminderType>? enabledCategories,
    bool? soundEnabled,
    int? defaultLeadMinutes,
    RepeatRule? defaultRepeatRule,
  }) => NotificationPreferences(
    enabledCategories: enabledCategories ?? this.enabledCategories,
    soundEnabled: soundEnabled ?? this.soundEnabled,
    defaultLeadMinutes: defaultLeadMinutes ?? this.defaultLeadMinutes,
    defaultRepeatRule: defaultRepeatRule ?? this.defaultRepeatRule,
  );
}
