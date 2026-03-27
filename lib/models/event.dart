class Event {
  final int? id;
  final String title;
  final String? description;
  final DateTime date;
  final String? time;
  final String? childName; // optional: related child
  final String? category; // school, medical, family, sport, etc.
  final DateTime createdAt;
  final DateTime updatedAt;

  Event({
    this.id,
    required this.title,
    this.description,
    required this.date,
    this.time,
    this.childName,
    this.category,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'title': title,
        'description': description,
        'date': date.toIso8601String(),
        'time': time,
        'child_name': childName,
        'category': category,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Event.fromMap(Map<String, dynamic> m) => Event(
        id: m['id'] as int?,
        title: m['title'] as String,
        description: m['description'] as String?,
        date: DateTime.parse(m['date'] as String),
        time: m['time'] as String?,
        childName: m['child_name'] as String?,
        category: m['category'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );

  Event copyWith({
    int? id,
    String? title,
    String? description,
    DateTime? date,
    String? time,
    String? childName,
    String? category,
    DateTime? updatedAt,
  }) =>
      Event(
        id: id ?? this.id,
        title: title ?? this.title,
        description: description ?? this.description,
        date: date ?? this.date,
        time: time ?? this.time,
        childName: childName ?? this.childName,
        category: category ?? this.category,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );
}
