enum ActivityStatus { upcoming, inProgress, completed }

extension ActivityStatusX on ActivityStatus {
  String get wireName => switch (this) {
    ActivityStatus.upcoming => 'upcoming',
    ActivityStatus.inProgress => 'in_progress',
    ActivityStatus.completed => 'completed',
  };

  String get label => switch (this) {
    ActivityStatus.upcoming => 'Upcoming',
    ActivityStatus.inProgress => 'In Progress',
    ActivityStatus.completed => 'Completed',
  };

  static ActivityStatus fromString(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'in_progress':
      case 'inprogress':
      case 'in-progress':
        return ActivityStatus.inProgress;
      case 'completed':
        return ActivityStatus.completed;
      case 'upcoming':
      default:
        return ActivityStatus.upcoming;
    }
  }
}

class Activity {
  final int? id;
  final String title;
  final String description;
  final String category;
  final ActivityStatus status;
  final String? imageUrl;
  final DateTime date;
  final int? createdBy;
  final int? familyId;
  final String visibility;
  final String createdByName;
  final String? creatorAvatarUrl;
  final bool canManage;

  const Activity({
    this.id,
    required this.title,
    this.description = '',
    this.category = 'family',
    this.status = ActivityStatus.upcoming,
    this.imageUrl,
    required this.date,
    this.createdBy,
    this.familyId,
    this.visibility = 'Family',
    this.createdByName = 'Family member',
    this.creatorAvatarUrl,
    this.canManage = true,
  });

  String get effectiveImageUrl =>
      (imageUrl == null || imageUrl!.trim().isEmpty)
          ? defaultImageForCategory(category)
          : imageUrl!.trim();

  String get categoryLabel {
    final clean = category.trim();
    if (clean.isEmpty) return 'Family';
    return clean
        .split(RegExp(r'[\s_-]+'))
        .where((part) => part.isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }

  String get visibilityLabel {
    final clean = visibility.trim();
    if (clean.isEmpty) return 'Family';
    return '${clean[0].toUpperCase()}${clean.substring(1)}';
  }

  factory Activity.fromMap(Map<String, dynamic> map) {
    final dateValue = map['date'];
    return Activity(
      id: (map['id'] as num?)?.toInt(),
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      category: map['category']?.toString() ?? 'family',
      status: ActivityStatusX.fromString(map['status']?.toString()),
      imageUrl: (map['imageUrl'] ?? map['image_url'])?.toString(),
      date:
          dateValue is DateTime
              ? dateValue
              : DateTime.tryParse(dateValue?.toString() ?? '') ??
                  DateTime.now(),
      createdBy:
          (map['createdBy'] as num?)?.toInt() ??
          (map['created_by'] as num?)?.toInt(),
      familyId:
          (map['familyId'] as num?)?.toInt() ??
          (map['family_id'] as num?)?.toInt(),
      visibility: map['visibility']?.toString() ?? 'family',
      createdByName:
          (map['createdByName'] ??
                  map['created_by_name'] ??
                  map['creatorName'] ??
                  'Family member')
              .toString(),
      creatorAvatarUrl:
          (map['creatorAvatarUrl'] ?? map['creator_avatar_url'])?.toString(),
      canManage:
          map['canManage'] == null && map['can_manage'] == null
              ? true
              : (map['canManage'] == true ||
                  map['can_manage'] == true ||
                  map['canManage'] == 1 ||
                  map['can_manage'] == 1),
    );
  }

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'title': title,
    'description': description,
    'category': category,
    'status': status.wireName,
    'imageUrl': imageUrl,
    'date': date.toIso8601String(),
    'createdBy': createdBy,
    'familyId': familyId,
    'visibility': visibility,
    'createdByName': createdByName,
    'creatorAvatarUrl': creatorAvatarUrl,
    'canManage': canManage,
  };

  Activity copyWith({
    int? id,
    String? title,
    String? description,
    String? category,
    ActivityStatus? status,
    String? imageUrl,
    DateTime? date,
    int? createdBy,
    int? familyId,
    String? visibility,
    String? createdByName,
    String? creatorAvatarUrl,
    bool? canManage,
  }) => Activity(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    category: category ?? this.category,
    status: status ?? this.status,
    imageUrl: imageUrl ?? this.imageUrl,
    date: date ?? this.date,
    createdBy: createdBy ?? this.createdBy,
    familyId: familyId ?? this.familyId,
    visibility: visibility ?? this.visibility,
    createdByName: createdByName ?? this.createdByName,
    creatorAvatarUrl: creatorAvatarUrl ?? this.creatorAvatarUrl,
    canManage: canManage ?? this.canManage,
  );

  static String defaultImageForCategory(String category) {
    switch (category.toLowerCase()) {
      case 'outdoor':
      case 'trip':
      case 'travel':
        return 'https://images.unsplash.com/photo-1500534314209-a25ddb2bd429?auto=format&fit=crop&w=900&q=80';
      case 'sport':
      case 'indoor':
        return 'https://images.unsplash.com/photo-1546519638-68e109498ffc?auto=format&fit=crop&w=900&q=80';
      case 'school':
      case 'education':
        return 'https://images.unsplash.com/photo-1509062522246-3755977927d7?auto=format&fit=crop&w=900&q=80';
      case 'medical':
      case 'health':
        return 'https://images.unsplash.com/photo-1584515933487-779824d29309?auto=format&fit=crop&w=900&q=80';
      case 'shopping':
        return 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=900&q=80';
      case 'family':
      default:
        return 'https://images.unsplash.com/photo-1500530855697-b586d89ba3ee?auto=format&fit=crop&w=900&q=80';
    }
  }
}
