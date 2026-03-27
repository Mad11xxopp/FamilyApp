/// A calendar event in the family schedule.
///
/// Maps to the existing `events` table in the local SQLite database.
/// Follows the same pattern as [BudgetEntry] and [Expense]: immutable fields,
/// [toMap] / [fromMap] for SQLite, [copyWith] for state updates, and
/// `created_at` / `updated_at` timestamps for future sync support.
class ScheduleEvent {
  final int? id;
  final String title;
  final String? description;
  final DateTime date;
  final String? time;
  final String? childName;
  final String? participants;
  final String? category;
  final int? familyId;
  final DateTime createdAt;
  final DateTime updatedAt;

  static const List<String> categories = [
    'school',
    'sport',
    'medical',
    'family',
    'shopping',
    'other',
  ];

  ScheduleEvent({
    this.id,
    required this.title,
    this.description,
    required this.date,
    this.time,
    this.childName,
    this.participants,
    this.category,
    this.familyId,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  // ─── SQLite serialisation ──────────────────────────────────────────────────

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'title': title,
        'description': description,
        'date': date.toIso8601String(),
        'time': time,
        'child_name': childName,
        'participants': participants,
        'category': category,
        'family_id': familyId,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory ScheduleEvent.fromMap(Map<String, dynamic> m) {
    final rawDate = m['date'];
    final rawCreatedAt = m['created_at'];
    final rawUpdatedAt = m['updated_at'];

    return ScheduleEvent(
      id: m['id'] as int?,
      title: (m['title'] as String?) ?? '',
      description: m['description'] as String?,
      date: rawDate != null ? DateTime.parse(rawDate as String) : DateTime.now(),
      time: m['time'] as String?,
      childName: m['child_name'] as String?,
      participants: m['participants'] as String?,
      category: m['category'] as String?,
      familyId: m['family_id'] as int?,
      createdAt: rawCreatedAt != null
          ? DateTime.parse(rawCreatedAt as String)
          : DateTime.now(),
      updatedAt: rawUpdatedAt != null
          ? DateTime.parse(rawUpdatedAt as String)
          : DateTime.now(),
    );
  }

  // ─── Copy ──────────────────────────────────────────────────────────────────

  ScheduleEvent copyWith({
    int? id,
    String? title,
    String? description,
    DateTime? date,
    String? time,
    String? childName,
    String? participants,
    String? category,
    int? familyId,
    DateTime? updatedAt,
  }) =>
      ScheduleEvent(
        id: id ?? this.id,
        title: title ?? this.title,
        description: description ?? this.description,
        date: date ?? this.date,
        time: time ?? this.time,
        childName: childName ?? this.childName,
        participants: participants ?? this.participants,
        category: category ?? this.category,
        familyId: familyId ?? this.familyId,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );

  // ─── Convenience getters ───────────────────────────────────────────────────

  /// Participants stored as comma-separated text; returns a trimmed list.
  List<String> get participantList {
    if (participants == null || participants!.trim().isEmpty) return [];
    return participants!
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
  }

  bool get hasParticipants => participantList.isNotEmpty;

  bool get hasDescription =>
      description != null && description!.trim().isNotEmpty;

  bool get isUpcoming => date.isAfter(DateTime.now());

  /// Whether [category] is one of the predefined values.
  bool get hasValidCategory =>
      category != null && categories.contains(category);

  // ─── Equality & debugging ──────────────────────────────────────────────────

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduleEvent &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          description == other.description &&
          date == other.date &&
          time == other.time &&
          childName == other.childName &&
          participants == other.participants &&
          category == other.category;

  @override
  int get hashCode => Object.hash(
        id,
        title,
        description,
        date,
        time,
        childName,
        participants,
        category,
      );

  @override
  String toString() =>
      'ScheduleEvent(id: $id, title: $title, date: $date, category: $category)';
}
