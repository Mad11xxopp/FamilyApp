import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../database/family_preference_profile_dao.dart';
import '../models/family_preference_profile.dart';

class RecommendationService {
  final FamilyPreferenceProfileDao? _dao;

  RecommendationService({FamilyPreferenceProfileDao? dao}) : _dao = dao;

  static const String moduleDashboard = 'dashboard';
  static const String moduleSchedule = 'schedule';
  static const String moduleLogistics = 'logistics';
  static const String moduleBudget = 'budget';
  static const String moduleAllowance = 'allowance';
  static const String moduleHealth = 'health';
  static const String moduleChores = 'chores';
  static const String moduleDocuments = 'documents';
  static const String moduleDoctorAccess = 'doctorAccess';
  static const String moduleNotifications = 'notifications';
  static const String moduleRoles = 'roles';
  static const String moduleCommunication = 'communication';

  static const Map<String, String> moduleLabels = {
    moduleDashboard: 'Family dashboard',
    moduleSchedule: 'Calendar and routines',
    moduleLogistics: 'Smart logistics',
    moduleBudget: 'Budget planning',
    moduleAllowance: 'Allowance',
    moduleHealth: 'Children health',
    moduleChores: 'Chores and tasks',
    moduleDocuments: 'Documents',
    moduleDoctorAccess: 'Doctor access',
    moduleNotifications: 'Reminders',
    moduleRoles: 'Shared roles',
    moduleCommunication: 'Teamwork',
  };

  static const List<FamilyPreferenceOption> valueOptions = [
    FamilyPreferenceOption(
      id: 'calm',
      label: 'Calm over chaos',
      helper: 'Lower the noise with predictable family systems.',
      weights: {
        moduleDashboard: 8,
        moduleSchedule: 12,
        moduleLogistics: 10,
        moduleNotifications: 8,
      },
    ),
    FamilyPreferenceOption(
      id: 'consistency',
      label: 'Consistency over perfection',
      helper: 'Repeatable routines matter more than perfect days.',
      weights: {moduleSchedule: 12, moduleChores: 10, moduleNotifications: 10},
    ),
    FamilyPreferenceOption(
      id: 'followThrough',
      label: 'Less micromanaging, more follow-through',
      helper: 'Help children complete routines with less parent chasing.',
      weights: {moduleChores: 14, moduleAllowance: 8, moduleRoles: 6},
    ),
    FamilyPreferenceOption(
      id: 'responsibility',
      label: 'Shared responsibility',
      helper: 'Make family work visible and fairly distributed.',
      weights: {moduleChores: 12, moduleAllowance: 10, moduleRoles: 10},
    ),
    FamilyPreferenceOption(
      id: 'independence',
      label: 'Independence and life skills',
      helper: 'Build practical habits children can own.',
      weights: {moduleChores: 10, moduleAllowance: 12, moduleSchedule: 6},
    ),
    FamilyPreferenceOption(
      id: 'respect',
      label: 'Kindness and respect',
      helper: 'Reduce conflict around reminders and responsibilities.',
      weights: {
        moduleCommunication: 14,
        moduleChores: 6,
        moduleNotifications: 4,
      },
    ),
    FamilyPreferenceOption(
      id: 'connection',
      label: 'Connection and togetherness',
      helper: 'Protect shared family time inside a busy calendar.',
      weights: {moduleSchedule: 10, moduleBudget: 4, moduleDashboard: 6},
    ),
  ];

  static const List<FamilyPreferenceOption> focusOptions = [
    FamilyPreferenceOption(
      id: 'mornings',
      label: 'Mornings and getting out the door',
      helper: 'Routes, school bags, reminders, and departure timing.',
      weights: {moduleLogistics: 18, moduleSchedule: 12, moduleChores: 8},
    ),
    FamilyPreferenceOption(
      id: 'evenings',
      label: 'Evenings, wind-down, and bedtime',
      helper: 'Recurring evening routines and health reminders.',
      weights: {moduleSchedule: 14, moduleChores: 10, moduleHealth: 6},
    ),
    FamilyPreferenceOption(
      id: 'homework',
      label: 'Homework and learning time',
      helper: 'Planned learning blocks and task follow-through.',
      weights: {moduleSchedule: 12, moduleChores: 10, moduleDocuments: 4},
    ),
    FamilyPreferenceOption(
      id: 'chores',
      label: 'Chores and household responsibilities',
      helper: 'Assign chores, track progress, and connect rewards.',
      weights: {moduleChores: 20, moduleAllowance: 12, moduleRoles: 6},
    ),
    FamilyPreferenceOption(
      id: 'planning',
      label: 'Schedules, activities, and planning',
      helper: 'Coordinate multiple children and parent availability.',
      weights: {
        moduleSchedule: 16,
        moduleLogistics: 16,
        moduleNotifications: 6,
      },
    ),
    FamilyPreferenceOption(
      id: 'screens',
      label: 'Screen time and device boundaries',
      helper: 'Replace repeated arguments with visible agreements.',
      weights: {moduleCommunication: 12, moduleChores: 5, moduleSchedule: 4},
    ),
    FamilyPreferenceOption(
      id: 'teamwork',
      label: 'How we communicate and work as a team',
      helper: 'Share roles, reminders, and responsibility.',
      weights: {moduleRoles: 14, moduleNotifications: 8, moduleChores: 8},
    ),
  ];

  static const List<FamilyPreferenceOption> pressureOptions = [
    FamilyPreferenceOption(
      id: 'juggling',
      label: 'I am constantly juggling everything in my head',
      helper:
          'A central dashboard and reminders should carry more of the load.',
      weights: {
        moduleDashboard: 16,
        moduleNotifications: 12,
        moduleSchedule: 8,
      },
    ),
    FamilyPreferenceOption(
      id: 'rushed',
      label: 'I feel rushed and behind most days',
      helper: 'Planning and route timing need to come earlier.',
      weights: {
        moduleLogistics: 18,
        moduleSchedule: 12,
        moduleNotifications: 6,
      },
    ),
    FamilyPreferenceOption(
      id: 'alone',
      label: 'I am doing most of the reminding and organizing alone',
      helper: 'Responsibilities should be visible to the whole family.',
      weights: {moduleRoles: 18, moduleChores: 12, moduleNotifications: 8},
    ),
    FamilyPreferenceOption(
      id: 'logisticsChaos',
      label: 'Daily logistics feel chaotic',
      helper: 'Pickup routes and parent availability are the first priority.',
      weights: {moduleLogistics: 24, moduleSchedule: 8},
    ),
    FamilyPreferenceOption(
      id: 'tension',
      label: 'There is too much tension or conflict at home',
      helper: 'The platform should reduce repeated verbal reminders.',
      weights: {moduleCommunication: 18, moduleChores: 8, moduleSchedule: 4},
    ),
    FamilyPreferenceOption(
      id: 'screenBattle',
      label: 'Screen time is a constant battle',
      helper: 'Use routines and shared agreements to lower daily friction.',
      weights: {moduleCommunication: 18, moduleChores: 6, moduleSchedule: 4},
    ),
    FamilyPreferenceOption(
      id: 'wellbeing',
      label: 'I worry about my child emotional or physical well-being',
      helper:
          'Health records, emergency cards, and doctor access should be ready.',
      weights: {moduleHealth: 22, moduleDoctorAccess: 10, moduleDocuments: 6},
    ),
  ];

  static String _key(String uid) => 'family_preference_profile_$uid';

  Future<FamilyPreferenceProfile?> loadProfile(String uid) async {
    final stored = await _dao?.fetchByUid(uid);
    if (stored != null) return stored;

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(uid));
    if (raw == null || raw.isEmpty) return null;
    try {
      final migrated = FamilyPreferenceProfile.fromMap(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      await _dao?.upsert(migrated);
      return migrated;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveProfile(FamilyPreferenceProfile profile) async {
    if (_dao != null) {
      await _dao.upsert(profile);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(profile.uid), jsonEncode(profile.toMap()));
  }

  Future<void> clearProfile(String uid) async {
    await _dao?.deleteByUid(uid);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(uid));
  }

  FamilyPreferenceProfile buildProfile({
    required String uid,
    required List<String> values,
    required List<String> focusAreas,
    required String pressurePoint,
    List<String> starterSuggestionIds = const [],
    DateTime? createdAt,
  }) {
    final now = DateTime.now();
    return FamilyPreferenceProfile(
      uid: uid,
      values: values,
      focusAreas: focusAreas,
      pressurePoint: pressurePoint,
      moduleScores: calculateModuleScores(
        values: values,
        focusAreas: focusAreas,
        pressurePoint: pressurePoint,
      ),
      starterSuggestionIds: starterSuggestionIds,
      createdAt: createdAt ?? now,
      updatedAt: now,
    );
  }

  Map<String, int> calculateModuleScores({
    required List<String> values,
    required List<String> focusAreas,
    required String pressurePoint,
  }) {
    final scores = <String, int>{};
    for (final module in moduleLabels.keys) {
      scores[module] = 8;
    }

    void addWeights(FamilyPreferenceOption option) {
      for (final entry in option.weights.entries) {
        scores[entry.key] = (scores[entry.key] ?? 0) + entry.value;
      }
    }

    for (final value in values) {
      final option = _findOption(valueOptions, value);
      if (option != null) addWeights(option);
    }
    for (final area in focusAreas) {
      final option = _findOption(focusOptions, area);
      if (option != null) addWeights(option);
    }
    final pressure = _findOption(pressureOptions, pressurePoint);
    if (pressure != null) addWeights(pressure);

    return {
      for (final entry in scores.entries)
        entry.key: entry.value.clamp(0, 100).toInt(),
    };
  }

  List<FamilyRecommendation> buildRecommendations({
    required FamilyPreferenceProfile profile,
    FamilyRecommendationContext context = const FamilyRecommendationContext(),
  }) {
    final scores = Map<String, int>.from(profile.moduleScores);
    _applyContextBoosts(scores, context);

    final recommendations = <FamilyRecommendation>[];
    if (context.childrenCount == 0) {
      recommendations.add(
        const FamilyRecommendation(
          id: 'addChildren',
          module: moduleDashboard,
          title: 'Add child profiles first',
          reason:
              'Recommendations become more accurate when every child has a profile.',
          actionLabel: 'Open family setup',
          routeKey: 'family',
          score: 100,
        ),
      );
    }

    for (final template in _templates) {
      final score = scores[template.module] ?? 0;
      if (score < 18) continue;
      recommendations.add(template.withScore(score.clamp(0, 100)));
    }

    recommendations.sort((a, b) => b.score.compareTo(a.score));
    return recommendations.take(6).toList();
  }

  List<MapEntry<String, int>> sortedModuleScores(
    FamilyPreferenceProfile profile, {
    FamilyRecommendationContext context = const FamilyRecommendationContext(),
  }) {
    final scores = Map<String, int>.from(profile.moduleScores);
    _applyContextBoosts(scores, context);
    final entries =
        scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return entries.take(5).toList();
  }

  List<FamilyStarterSuggestion> starterSuggestionsForProfile(
    FamilyPreferenceProfile profile,
  ) {
    final suggestions =
        _starterTemplates.map((template) => template.build(profile)).toList()
          ..sort((a, b) => b.fitScore.compareTo(a.fitScore));
    return suggestions;
  }

  void _applyContextBoosts(
    Map<String, int> scores,
    FamilyRecommendationContext context,
  ) {
    void boost(String module, int amount) {
      scores[module] = min(100, (scores[module] ?? 0) + amount);
    }

    if (context.childrenCount == 0) {
      boost(moduleDashboard, 24);
      boost(moduleHealth, 16);
      boost(moduleSchedule, 12);
    }
    if (context.upcomingEventsCount == 0) {
      boost(moduleSchedule, 18);
      boost(moduleNotifications, 8);
    }
    if (context.totalHealthRecords == 0) {
      boost(moduleHealth, 18);
      boost(moduleDoctorAccess, 8);
    }
    if (context.monthExpensesCount == 0 || context.monthlyBudgetLimit <= 0) {
      boost(moduleBudget, 16);
      boost(moduleAllowance, 6);
    }
    if (context.pendingLocalChanges > 0) {
      boost(moduleDashboard, 8);
      boost(moduleNotifications, 6);
    }
  }

  FamilyPreferenceOption? _findOption(
    List<FamilyPreferenceOption> options,
    String id,
  ) {
    for (final option in options) {
      if (option.id == id) return option;
    }
    return null;
  }

  static const List<_RecommendationTemplate> _templates = [
    _RecommendationTemplate(
      id: 'routePlanner',
      module: moduleLogistics,
      title: 'Set up smart pickup planning',
      reason:
          'Your answers point to travel timing, departures, or activity coordination.',
      actionLabel: 'Open logistics',
      routeKey: 'logistics',
    ),
    _RecommendationTemplate(
      id: 'weeklyCalendar',
      module: moduleSchedule,
      title: 'Build the weekly family rhythm',
      reason:
          'Recurring events reduce last-minute planning and help everyone see what is next.',
      actionLabel: 'Open calendar',
      routeKey: 'schedule',
    ),
    _RecommendationTemplate(
      id: 'healthProfile',
      module: moduleHealth,
      title: 'Complete each child health profile',
      reason:
          'Allergies, medications, vaccines, and emergency cards make care safer.',
      actionLabel: 'Open health',
      routeKey: 'health',
    ),
    _RecommendationTemplate(
      id: 'familyBudget',
      module: moduleBudget,
      title: 'Create a simple monthly budget baseline',
      reason:
          'Budget categories and forecasts turn family spending into visible decisions.',
      actionLabel: 'Open money hub',
      routeKey: 'budget',
    ),
    _RecommendationTemplate(
      id: 'chores',
      module: moduleChores,
      title: 'Start with 3 recurring family chores',
      reason:
          'Visible responsibilities reduce micromanaging and make follow-through measurable.',
      actionLabel: 'Open chores',
      routeKey: 'chores',
    ),
    _RecommendationTemplate(
      id: 'allowance',
      module: moduleAllowance,
      title: 'Connect allowance to responsibility',
      reason:
          'Child limits and rewards support independence without losing parent control.',
      actionLabel: 'Open allowance',
      routeKey: 'allowance',
    ),
    _RecommendationTemplate(
      id: 'documents',
      module: moduleDocuments,
      title: 'Store key family documents',
      reason:
          'Offline documents help with travel, school, healthcare, and emergency situations.',
      actionLabel: 'Open documents',
      routeKey: 'documents',
    ),
    _RecommendationTemplate(
      id: 'doctorAccess',
      module: moduleDoctorAccess,
      title: 'Prepare secure doctor access',
      reason:
          'Temporary medical access lets doctors update child records while parents stay in control.',
      actionLabel: 'Open doctor access',
      routeKey: 'doctorAccess',
    ),
    _RecommendationTemplate(
      id: 'notifications',
      module: moduleNotifications,
      title: 'Tune reminders by category',
      reason:
          'Smart reminders move repeated organizing out of your head and into the platform.',
      actionLabel: 'Open reminders',
      routeKey: 'notifications',
    ),
    _RecommendationTemplate(
      id: 'roles',
      module: moduleRoles,
      title: 'Share care responsibilities',
      reason:
          'Family roles and helper access make responsibility visible without exposing private data.',
      actionLabel: 'Open family management',
      routeKey: 'family',
    ),
    _RecommendationTemplate(
      id: 'communication',
      module: moduleCommunication,
      title: 'Reduce repeated verbal reminders',
      reason:
          'Use visible tasks, reminders, and shared agreements to lower daily conflict.',
      actionLabel: 'Open notification center',
      routeKey: 'communication',
    ),
  ];

  static const List<_StarterSuggestionTemplate> _starterTemplates = [
    _StarterSuggestionTemplate(
      id: 'packBackpack',
      module: moduleLogistics,
      title: 'Pack backpack',
      description:
          'Put school items, water, and anything needed tomorrow in one place.',
      theme: 'Morning launch',
      frequency: 'daily',
      dueHour: 7,
      dueMinute: 45,
      points: 75,
      visualKey: 'backpack',
      minAge: 5,
      focusMatches: {'mornings', 'planning'},
      valueMatches: {'calm', 'consistency', 'independence'},
      pressureMatches: {'rushed', 'logisticsChaos'},
    ),
    _StarterSuggestionTemplate(
      id: 'hairReady',
      module: moduleChores,
      title: 'Hair ready',
      description:
          'Brush hair and get ready for the day without last-minute reminders.',
      theme: 'Morning care',
      frequency: 'daily',
      dueHour: 7,
      dueMinute: 35,
      points: 25,
      visualKey: 'mirror',
      minAge: 4,
      focusMatches: {'mornings'},
      valueMatches: {'consistency', 'independence'},
      pressureMatches: {'rushed'},
    ),
    _StarterSuggestionTemplate(
      id: 'fiveMinuteTidy',
      module: moduleChores,
      title: 'Five-minute tidy',
      description:
          'Tidy toys, clothes, or desk for five minutes before wind-down.',
      theme: 'Calm evenings',
      frequency: 'daily',
      dueHour: 19,
      dueMinute: 30,
      points: 100,
      visualKey: 'basket',
      minAge: 3,
      focusMatches: {'evenings', 'chores'},
      valueMatches: {'calm', 'responsibility', 'followThrough'},
      pressureMatches: {'tension', 'alone'},
    ),
    _StarterSuggestionTemplate(
      id: 'homeworkTimer',
      module: moduleSchedule,
      title: 'Work for a set time',
      description:
          'Start a short focused homework block and stop when the timer ends.',
      theme: 'Homework routine',
      frequency: 'daily',
      dueHour: 18,
      dueMinute: 20,
      points: 200,
      visualKey: 'study',
      minAge: 6,
      focusMatches: {'homework', 'planning'},
      valueMatches: {'consistency', 'independence'},
      pressureMatches: {'juggling', 'rushed'},
    ),
    _StarterSuggestionTemplate(
      id: 'quickBagCheck',
      module: moduleLogistics,
      title: 'Quick bag check',
      description:
          'Check homework folder, keys, badge, and weather items before leaving.',
      theme: 'Out-the-door check',
      frequency: 'daily',
      dueHour: 7,
      dueMinute: 50,
      points: 50,
      visualKey: 'checklist',
      minAge: 5,
      focusMatches: {'mornings', 'planning'},
      valueMatches: {'calm', 'followThrough'},
      pressureMatches: {'rushed', 'logisticsChaos'},
    ),
    _StarterSuggestionTemplate(
      id: 'schoolItemsAway',
      module: moduleChores,
      title: 'Put school items away',
      description:
          'After coming home, put lunchbox, shoes, and papers in their places.',
      theme: 'After-school reset',
      frequency: 'daily',
      dueHour: 16,
      dueMinute: 20,
      points: 60,
      visualKey: 'shelf',
      minAge: 5,
      focusMatches: {'chores', 'homework'},
      valueMatches: {'responsibility', 'independence'},
      pressureMatches: {'alone', 'juggling'},
    ),
    _StarterSuggestionTemplate(
      id: 'medicationCheck',
      module: moduleHealth,
      title: 'Medication check',
      description:
          'Confirm scheduled vitamins or medicine and mark it visible for the family.',
      theme: 'Health safety',
      frequency: 'daily',
      dueHour: 20,
      dueMinute: 0,
      points: 50,
      visualKey: 'medicine',
      minAge: 10,
      focusMatches: {'evenings', 'planning'},
      valueMatches: {'calm', 'consistency'},
      pressureMatches: {'wellbeing', 'juggling'},
    ),
    _StarterSuggestionTemplate(
      id: 'waterBottle',
      module: moduleHealth,
      title: 'Refill water bottle',
      description:
          'Wash and refill the bottle so it is ready for school or activities.',
      theme: 'Healthy basics',
      frequency: 'daily',
      dueHour: 19,
      dueMinute: 10,
      points: 25,
      visualKey: 'water',
      minAge: 4,
      focusMatches: {'mornings', 'evenings'},
      valueMatches: {'independence', 'consistency'},
      pressureMatches: {'rushed', 'wellbeing'},
    ),
    _StarterSuggestionTemplate(
      id: 'calendarPreview',
      module: moduleSchedule,
      title: 'Tomorrow preview',
      description:
          'Look at tomorrow events together and choose the first thing to prepare.',
      theme: 'Planning habit',
      frequency: 'daily',
      dueHour: 20,
      dueMinute: 15,
      points: 75,
      visualKey: 'calendar',
      minAge: 5,
      focusMatches: {'planning', 'teamwork'},
      valueMatches: {'calm', 'connection'},
      pressureMatches: {'juggling', 'logisticsChaos'},
    ),
    _StarterSuggestionTemplate(
      id: 'receiptPhoto',
      module: moduleBudget,
      title: 'Receipt photo',
      description:
          'Take one quick receipt photo so family spending stays visible.',
      theme: 'Budget habit',
      frequency: 'weekly',
      dueHour: 18,
      dueMinute: 0,
      points: 40,
      visualKey: 'receipt',
      minAge: 10,
      focusMatches: {'planning', 'teamwork'},
      valueMatches: {'responsibility', 'connection'},
      pressureMatches: {'juggling'},
    ),
    _StarterSuggestionTemplate(
      id: 'documentDrop',
      module: moduleDocuments,
      title: 'Upload school document',
      description:
          'Add one school note, medical file, or permission slip to documents.',
      theme: 'Paperwork control',
      frequency: 'weekly',
      dueHour: 17,
      dueMinute: 30,
      points: 100,
      visualKey: 'document',
      minAge: 12,
      focusMatches: {'homework', 'planning'},
      valueMatches: {'calm', 'responsibility'},
      pressureMatches: {'juggling', 'wellbeing'},
    ),
    _StarterSuggestionTemplate(
      id: 'screenDock',
      module: moduleCommunication,
      title: 'Screen dock',
      description:
          'Place devices in the family spot before bedtime and switch to wind-down.',
      theme: 'Screen boundary',
      frequency: 'daily',
      dueHour: 20,
      dueMinute: 45,
      points: 80,
      visualKey: 'phone',
      minAge: 5,
      focusMatches: {'screens', 'evenings'},
      valueMatches: {'respect', 'calm'},
      pressureMatches: {'screenBattle', 'tension'},
    ),
    _StarterSuggestionTemplate(
      id: 'kindnessCheckIn',
      module: moduleCommunication,
      title: 'Kindness check-in',
      description:
          'Name one helpful thing someone did today before the evening reset.',
      theme: 'Family teamwork',
      frequency: 'daily',
      dueHour: 20,
      dueMinute: 30,
      points: 60,
      visualKey: 'heart',
      minAge: 3,
      focusMatches: {'teamwork', 'evenings'},
      valueMatches: {'respect', 'connection'},
      pressureMatches: {'tension', 'wellbeing'},
    ),
    _StarterSuggestionTemplate(
      id: 'laundryBasket',
      module: moduleChores,
      title: 'Laundry basket run',
      description:
          'Move clothes to the basket and clear the floor before bedtime.',
      theme: 'Shared responsibility',
      frequency: 'daily',
      dueHour: 19,
      dueMinute: 40,
      points: 50,
      visualKey: 'laundry',
      minAge: 5,
      focusMatches: {'chores', 'evenings'},
      valueMatches: {'responsibility', 'followThrough'},
      pressureMatches: {'alone', 'tension'},
    ),
    _StarterSuggestionTemplate(
      id: 'doctorCardReview',
      module: moduleDoctorAccess,
      title: 'Review emergency card',
      description:
          'Check allergies, medications, and doctor access are current.',
      theme: 'Care readiness',
      frequency: 'weekly',
      dueHour: 18,
      dueMinute: 30,
      points: 120,
      visualKey: 'medicalCard',
      minAge: 13,
      focusMatches: {'planning'},
      valueMatches: {'calm', 'consistency'},
      pressureMatches: {'wellbeing'},
    ),
  ];
}

class _RecommendationTemplate {
  final String id;
  final String module;
  final String title;
  final String reason;
  final String actionLabel;
  final String routeKey;

  const _RecommendationTemplate({
    required this.id,
    required this.module,
    required this.title,
    required this.reason,
    required this.actionLabel,
    required this.routeKey,
  });

  FamilyRecommendation withScore(int score) => FamilyRecommendation(
    id: id,
    module: module,
    title: title,
    reason: reason,
    actionLabel: actionLabel,
    routeKey: routeKey,
    score: score,
  );
}

class _StarterSuggestionTemplate {
  final String id;
  final String module;
  final String title;
  final String description;
  final String theme;
  final String frequency;
  final int dueHour;
  final int dueMinute;
  final int points;
  final String visualKey;
  final int minAge;
  final Set<String> focusMatches;
  final Set<String> valueMatches;
  final Set<String> pressureMatches;

  const _StarterSuggestionTemplate({
    required this.id,
    required this.module,
    required this.title,
    required this.description,
    required this.theme,
    required this.frequency,
    required this.dueHour,
    required this.dueMinute,
    required this.points,
    required this.visualKey,
    this.minAge = 3,
    this.focusMatches = const {},
    this.valueMatches = const {},
    this.pressureMatches = const {},
  });

  FamilyStarterSuggestion build(FamilyPreferenceProfile profile) {
    var score = profile.moduleScores[module] ?? 8;
    score += profile.values.where(valueMatches.contains).length * 8;
    score += profile.focusAreas.where(focusMatches.contains).length * 12;
    if (pressureMatches.contains(profile.pressurePoint)) score += 16;

    return FamilyStarterSuggestion(
      id: id,
      module: module,
      title: title,
      description: description,
      theme: theme,
      frequency: frequency,
      dueHour: dueHour,
      dueMinute: dueMinute,
      points: points,
      fitScore: score.clamp(0, 100).toInt(),
      visualKey: visualKey,
      minAge: minAge,
    );
  }
}
