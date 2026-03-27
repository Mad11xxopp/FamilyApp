class Task {
  final int? id;
  final String title;
  final bool isDone;
  final String? assignedTo; // family member UID
  final DateTime? dueDate;
  final int priority; // 0 = low, 1 = medium, 2 = high
  final DateTime createdAt;
  final DateTime updatedAt;

  Task({
    this.id,
    required this.title,
    this.isDone = false,
    this.assignedTo,
    this.dueDate,
    this.priority = 1,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'title': title,
        'is_done': isDone ? 1 : 0,
        'assigned_to': assignedTo,
        'due_date': dueDate?.toIso8601String(),
        'priority': priority,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Task.fromMap(Map<String, dynamic> m) => Task(
        id: m['id'] as int?,
        title: m['title'] as String,
        isDone: (m['is_done'] as int) == 1,
        assignedTo: m['assigned_to'] as String?,
        dueDate: m['due_date'] != null
            ? DateTime.parse(m['due_date'] as String)
            : null,
        priority: m['priority'] as int? ?? 1,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );

  Task copyWith({
    int? id,
    String? title,
    bool? isDone,
    String? assignedTo,
    DateTime? dueDate,
    int? priority,
    DateTime? updatedAt,
  }) =>
      Task(
        id: id ?? this.id,
        title: title ?? this.title,
        isDone: isDone ?? this.isDone,
        assignedTo: assignedTo ?? this.assignedTo,
        dueDate: dueDate ?? this.dueDate,
        priority: priority ?? this.priority,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );
}
