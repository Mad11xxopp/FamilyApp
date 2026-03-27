class Routine {
  final int? id;
  final String dayOfWeek; // "Monday", "Tuesday", etc.
  final String activity;
  final String? childName; // optional: which child
  final String? time; // e.g. "08:00"
  final DateTime createdAt;
  final DateTime updatedAt;

  Routine({
    this.id,
    required this.dayOfWeek,
    required this.activity,
    this.childName,
    this.time,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'day_of_week': dayOfWeek,
        'activity': activity,
        'child_name': childName,
        'time': time,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Routine.fromMap(Map<String, dynamic> m) => Routine(
        id: m['id'] as int?,
        dayOfWeek: m['day_of_week'] as String,
        activity: m['activity'] as String,
        childName: m['child_name'] as String?,
        time: m['time'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );

  Routine copyWith({
    int? id,
    String? dayOfWeek,
    String? activity,
    String? childName,
    String? time,
    DateTime? updatedAt,
  }) =>
      Routine(
        id: id ?? this.id,
        dayOfWeek: dayOfWeek ?? this.dayOfWeek,
        activity: activity ?? this.activity,
        childName: childName ?? this.childName,
        time: time ?? this.time,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );
}
