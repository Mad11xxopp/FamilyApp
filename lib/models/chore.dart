/// Chore model: represents a household task that can be assigned to a child
class Chore {
  final int id;

  /// Parent who created the chore
  final int parentId;

  /// Child this chore is assigned to (nullable if not assigned yet)
  final int? assignedToId;

  /// Task title
  final String title;

  /// Detailed description
  final String? description;

  /// Frequency: 'once', 'daily', 'weekly', 'monthly'
  final String frequency;

  /// Due date (ISO string)
  final String? dueDate;

  /// Reward in money for completing this chore
  final double rewardAmount;

  /// Is this chore completed
  final bool isCompleted;

  /// When was it completed (ISO string)
  final String? completedAt;

  /// Local path to the child's proof photo, if this task requires review.
  final String? proofPhotoPath;

  /// When the child submitted proof (ISO string).
  final String? proofSubmittedAt;

  /// Proof workflow status: none, pending, approved, rejected.
  final String proofStatus;

  /// When a parent reviewed the proof (ISO string).
  final String? proofReviewedAt;

  /// Parent member id that reviewed the proof.
  final int? proofReviewedBy;

  final String createdAt;
  final String updatedAt;

  Chore({
    required this.id,
    required this.parentId,
    this.assignedToId,
    required this.title,
    this.description,
    required this.frequency,
    this.dueDate,
    required this.rewardAmount,
    required this.isCompleted,
    this.completedAt,
    this.proofPhotoPath,
    this.proofSubmittedAt,
    this.proofStatus = 'none',
    this.proofReviewedAt,
    this.proofReviewedBy,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get hasProof => proofPhotoPath != null && proofPhotoPath!.isNotEmpty;
  bool get proofPending => proofStatus == 'pending';
  bool get proofApproved => proofStatus == 'approved';
  bool get proofRejected => proofStatus == 'rejected';

  /// Convert to JSON for API
  Map<String, dynamic> toMap({bool includeId = false}) => {
    if (includeId) 'id': id,
    'parent_id': parentId,
    'assigned_to_id': assignedToId,
    'title': title,
    'description': description,
    'frequency': frequency,
    'due_date': dueDate,
    'reward_amount': rewardAmount,
    'is_completed': isCompleted ? 1 : 0,
    'completed_at': completedAt,
    'proof_photo_path': proofPhotoPath,
    'proof_submitted_at': proofSubmittedAt,
    'proof_status': proofStatus,
    'proof_reviewed_at': proofReviewedAt,
    'proof_reviewed_by': proofReviewedBy,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  /// Create from JSON from API
  static Chore fromMap(Map<String, dynamic> map) => Chore(
    id: (map['id'] as num).toInt(),
    parentId: (map['parent_id'] as num).toInt(),
    assignedToId: (map['assigned_to_id'] as num?)?.toInt(),
    title: map['title'] ?? '',
    description: map['description'],
    frequency: map['frequency'] ?? 'once',
    dueDate: map['due_date'],
    rewardAmount: (map['reward_amount'] ?? 0).toDouble(),
    isCompleted: map['is_completed'] == true || (map['is_completed'] ?? 0) == 1,
    completedAt: map['completed_at'],
    proofPhotoPath: map['proof_photo_path'],
    proofSubmittedAt: map['proof_submitted_at'],
    proofStatus: map['proof_status']?.toString() ?? 'none',
    proofReviewedAt: map['proof_reviewed_at'],
    proofReviewedBy: (map['proof_reviewed_by'] as num?)?.toInt(),
    createdAt: map['created_at'] ?? DateTime.now().toIso8601String(),
    updatedAt: map['updated_at'] ?? DateTime.now().toIso8601String(),
  );

  Chore copyWith({
    int? id,
    int? parentId,
    int? assignedToId,
    String? title,
    String? description,
    String? frequency,
    String? dueDate,
    double? rewardAmount,
    bool? isCompleted,
    String? completedAt,
    String? proofPhotoPath,
    String? proofSubmittedAt,
    String? proofStatus,
    String? proofReviewedAt,
    int? proofReviewedBy,
    String? createdAt,
    String? updatedAt,
  }) => Chore(
    id: id ?? this.id,
    parentId: parentId ?? this.parentId,
    assignedToId: assignedToId ?? this.assignedToId,
    title: title ?? this.title,
    description: description ?? this.description,
    frequency: frequency ?? this.frequency,
    dueDate: dueDate ?? this.dueDate,
    rewardAmount: rewardAmount ?? this.rewardAmount,
    isCompleted: isCompleted ?? this.isCompleted,
    completedAt: completedAt ?? this.completedAt,
    proofPhotoPath: proofPhotoPath ?? this.proofPhotoPath,
    proofSubmittedAt: proofSubmittedAt ?? this.proofSubmittedAt,
    proofStatus: proofStatus ?? this.proofStatus,
    proofReviewedAt: proofReviewedAt ?? this.proofReviewedAt,
    proofReviewedBy: proofReviewedBy ?? this.proofReviewedBy,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  @override
  String toString() =>
      'Chore(id: $id, title: $title, assignedToId: $assignedToId, reward: $rewardAmount, completed: $isCompleted)';
}
