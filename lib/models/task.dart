class Task {
  final int? id;
  final String title;
  final String description;
  final bool isDone;
  final String? assignedTo; // family member UID
  final String status;
  final String taskType;
  final double? amount;
  final String? createdBy; // family member UID
  final DateTime? dueDate;
  final int priority; // 0 = low, 1 = medium, 2 = high
  final DateTime createdAt;
  final DateTime updatedAt;

  Task({
    this.id,
    required this.title,
    this.description = '',
    this.isDone = false,
    this.assignedTo,
    this.status = taskStatusWaiting,
    this.taskType = taskTypeGeneral,
    this.amount,
    this.createdBy,
    this.dueDate,
    this.priority = 1,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  bool get isFoodOrder => taskType == taskTypeFoodOrder;

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'title': title,
    'description': description,
    'is_done': isDone ? 1 : 0,
    'assigned_to': assignedTo,
    'status': status,
    'task_type': taskType,
    'amount': amount,
    'created_by': createdBy,
    'due_date': dueDate?.toIso8601String(),
    'priority': priority,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  factory Task.fromMap(Map<String, dynamic> m) => Task(
    id: m['id'] as int?,
    title: m['title'] as String,
    description: m['description'] as String? ?? '',
    isDone: (m['is_done'] as int) == 1,
    assignedTo: m['assigned_to'] as String?,
    status: m['status'] as String? ?? taskStatusWaiting,
    taskType: m['task_type'] as String? ?? taskTypeGeneral,
    amount: (m['amount'] as num?)?.toDouble(),
    createdBy: m['created_by'] as String?,
    dueDate:
        m['due_date'] != null ? DateTime.parse(m['due_date'] as String) : null,
    priority: m['priority'] as int? ?? 1,
    createdAt: DateTime.parse(m['created_at'] as String),
    updatedAt: DateTime.parse(m['updated_at'] as String),
  );

  Task copyWith({
    int? id,
    String? title,
    String? description,
    bool? isDone,
    String? assignedTo,
    String? status,
    String? taskType,
    double? amount,
    String? createdBy,
    DateTime? dueDate,
    int? priority,
    DateTime? updatedAt,
  }) => Task(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    isDone: isDone ?? this.isDone,
    assignedTo: assignedTo ?? this.assignedTo,
    status: status ?? this.status,
    taskType: taskType ?? this.taskType,
    amount: amount ?? this.amount,
    createdBy: createdBy ?? this.createdBy,
    dueDate: dueDate ?? this.dueDate,
    priority: priority ?? this.priority,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );
}

const taskTypeGeneral = 'general';
const taskTypeFoodOrder = 'food_order';

const taskStatusWaiting = 'waiting';
const taskStatusInProgress = 'in_progress';
const taskStatusPurchased = 'purchased';

String taskStatusLabel(String status) {
  switch (status) {
    case taskStatusInProgress:
      return 'In Progress';
    case taskStatusPurchased:
      return 'Purchased';
    default:
      return 'Waiting';
  }
}
