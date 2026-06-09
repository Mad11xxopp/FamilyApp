class FamilyPreferenceProfile {
  final String uid;
  final List<String> values;
  final List<String> focusAreas;
  final String pressurePoint;
  final Map<String, int> moduleScores;
  final List<String> starterSuggestionIds;
  final DateTime createdAt;
  final DateTime updatedAt;

  const FamilyPreferenceProfile({
    required this.uid,
    required this.values,
    required this.focusAreas,
    required this.pressurePoint,
    required this.moduleScores,
    this.starterSuggestionIds = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isComplete =>
      values.isNotEmpty && focusAreas.isNotEmpty && pressurePoint.isNotEmpty;

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'values': values,
    'focusAreas': focusAreas,
    'pressurePoint': pressurePoint,
    'moduleScores': moduleScores,
    'starterSuggestionIds': starterSuggestionIds,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory FamilyPreferenceProfile.fromMap(Map<String, dynamic> map) {
    final scores = <String, int>{};
    final rawScores = map['moduleScores'];
    if (rawScores is Map) {
      for (final entry in rawScores.entries) {
        final value = entry.value;
        scores[entry.key.toString()] =
            value is num ? value.toInt() : int.tryParse('$value') ?? 0;
      }
    }

    return FamilyPreferenceProfile(
      uid: map['uid']?.toString() ?? '',
      values:
          (map['values'] as List? ?? const [])
              .map((item) => item.toString())
              .toList(),
      focusAreas:
          (map['focusAreas'] as List? ?? const [])
              .map((item) => item.toString())
              .toList(),
      pressurePoint: map['pressurePoint']?.toString() ?? '',
      moduleScores: scores,
      starterSuggestionIds:
          (map['starterSuggestionIds'] as List? ?? const [])
              .map((item) => item.toString())
              .toList(),
      createdAt:
          DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(map['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class FamilyRecommendationContext {
  final int childrenCount;
  final int upcomingEventsCount;
  final int totalHealthRecords;
  final int monthExpensesCount;
  final double monthlyBudgetLimit;
  final int pendingLocalChanges;

  const FamilyRecommendationContext({
    this.childrenCount = 0,
    this.upcomingEventsCount = 0,
    this.totalHealthRecords = 0,
    this.monthExpensesCount = 0,
    this.monthlyBudgetLimit = 0,
    this.pendingLocalChanges = 0,
  });
}

class FamilyStarterSuggestion {
  final String id;
  final String module;
  final String title;
  final String description;
  final String theme;
  final String frequency;
  final int dueHour;
  final int dueMinute;
  final int points;
  final int fitScore;
  final String visualKey;
  final int minAge;
  final int maxAge;

  const FamilyStarterSuggestion({
    required this.id,
    required this.module,
    required this.title,
    required this.description,
    required this.theme,
    required this.frequency,
    required this.dueHour,
    required this.dueMinute,
    required this.points,
    required this.fitScore,
    required this.visualKey,
    this.minAge = 3,
    this.maxAge = 17,
  });

  DateTime dueDate({DateTime? from}) {
    final now = from ?? DateTime.now();
    var date = DateTime(now.year, now.month, now.day, dueHour, dueMinute);
    if (date.isBefore(now.subtract(const Duration(minutes: 5)))) {
      date = date.add(const Duration(days: 1));
    }
    return date;
  }
}

class FamilyRecommendation {
  final String id;
  final String module;
  final String title;
  final String reason;
  final String actionLabel;
  final String routeKey;
  final int score;

  const FamilyRecommendation({
    required this.id,
    required this.module,
    required this.title,
    required this.reason,
    required this.actionLabel,
    required this.routeKey,
    required this.score,
  });
}

class FamilyPreferenceOption {
  final String id;
  final String label;
  final String helper;
  final Map<String, int> weights;

  const FamilyPreferenceOption({
    required this.id,
    required this.label,
    required this.helper,
    required this.weights,
  });
}
