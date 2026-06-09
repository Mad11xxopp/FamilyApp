import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/activity.dart';
import 'api_client.dart';
import 'auth_service.dart';

class ActivityService {
  static const _cacheKey = 'activities_local_cache_v1';

  final ApiClient _api;
  final AuthService _auth;

  ActivityService({required ApiClient api, required AuthService auth})
    : _api = api,
      _auth = auth;

  Future<List<Activity>> getActivities({String? query}) async {
    if (!await _attachFirebaseAuthToken()) {
      return _filterLocal(await _localOrDemo(), query);
    }

    try {
      final params = <String>[];
      if (query != null && query.trim().isNotEmpty) {
        params.add('q=${Uri.encodeQueryComponent(query.trim())}');
      }
      final response = await _api.get(
        '/activities${params.isEmpty ? '' : '?${params.join('&')}'}',
      );
      final rows =
          response is Map
              ? (response['activities'] as List? ?? const [])
              : response is List
              ? response
              : const [];
      final activities =
          rows
              .whereType<Map>()
              .map((row) => Activity.fromMap(Map<String, dynamic>.from(row)))
              .toList();
      await _saveLocalActivities(activities);
      return activities;
    } catch (error) {
      debugPrint('Activities sync failed, using local cache: $error');
      return _filterLocal(await _localOrDemo(), query);
    }
  }

  Future<Activity?> getActivity(int id) async {
    if (await _attachFirebaseAuthToken()) {
      try {
        final response = await _api.get('/activities/$id');
        return Activity.fromMap(Map<String, dynamic>.from(response as Map));
      } catch (error) {
        debugPrint('Activity fetch failed, using local cache: $error');
      }
    }

    for (final activity in await _loadLocalActivities()) {
      if (activity.id == id) return activity;
    }
    return null;
  }

  Future<Activity?> createActivity(Activity activity) async {
    if (await _attachFirebaseAuthToken()) {
      try {
        final response = await _api.post('/activities', activity.toMap());
        final created = Activity.fromMap(
          Map<String, dynamic>.from(response as Map),
        );
        await _upsertLocal(created);
        return created;
      } catch (error) {
        debugPrint('Activity create failed, saving locally: $error');
      }
    }

    final local = activity.copyWith(
      id: activity.id ?? _nextLocalId(),
      createdByName:
          activity.createdByName == 'Family member'
              ? (_auth.currentUser?.displayName ??
                  _auth.currentUser?.email ??
                  'Parent')
              : activity.createdByName,
    );
    await _upsertLocal(local);
    return local;
  }

  Future<Activity?> updateActivity(Activity activity) async {
    if (activity.id == null) return null;

    if (await _attachFirebaseAuthToken() && activity.id! > 0) {
      try {
        final response = await _api.patch(
          '/activities/${activity.id}',
          activity.toMap(),
        );
        final updated = Activity.fromMap(
          Map<String, dynamic>.from(response as Map),
        );
        await _upsertLocal(updated);
        return updated;
      } catch (error) {
        debugPrint('Activity update failed, saving locally: $error');
      }
    }

    await _upsertLocal(activity);
    return activity;
  }

  Future<void> deleteActivity(int id) async {
    if (await _attachFirebaseAuthToken() && id > 0) {
      try {
        await _api.delete('/activities/$id');
      } catch (error) {
        debugPrint('Activity delete failed, deleting locally: $error');
      }
    }
    await _deleteLocal(id);
  }

  Future<bool> _attachFirebaseAuthToken() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) return false;
    _api.setToken(token);
    return true;
  }

  Future<List<Activity>> _localOrDemo() async {
    final local = await _loadLocalActivities();
    return local.isEmpty ? _demoActivities() : local;
  }

  List<Activity> _filterLocal(List<Activity> activities, String? query) {
    final clean = query?.trim().toLowerCase() ?? '';
    if (clean.isEmpty) return activities;
    return activities
        .where(
          (activity) =>
              activity.title.toLowerCase().contains(clean) ||
              activity.category.toLowerCase().contains(clean),
        )
        .toList();
  }

  Future<List<Activity>> _loadLocalActivities() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return <Activity>[];
    try {
      final rows = jsonDecode(raw) as List;
      return rows
          .whereType<Map>()
          .map((row) => Activity.fromMap(Map<String, dynamic>.from(row)))
          .toList();
    } catch (error) {
      debugPrint('Activity cache read failed: $error');
      return <Activity>[];
    }
  }

  Future<void> _saveLocalActivities(List<Activity> activities) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cacheKey,
      jsonEncode(activities.map((activity) => activity.toMap()).toList()),
    );
  }

  Future<void> _upsertLocal(Activity activity) async {
    final local = await _mutableLocal(seedDemo: true);
    final index = local.indexWhere((item) => item.id == activity.id);
    if (index == -1) {
      local.insert(0, activity);
    } else {
      local[index] = activity;
    }
    await _saveLocalActivities(local);
  }

  Future<void> _deleteLocal(int id) async {
    final local = await _mutableLocal(seedDemo: true);
    local.removeWhere((activity) => activity.id == id);
    await _saveLocalActivities(local);
  }

  Future<List<Activity>> _mutableLocal({bool seedDemo = false}) async {
    final local = List<Activity>.from(await _loadLocalActivities());
    if (seedDemo && local.isEmpty) {
      local.addAll(_demoActivities());
    }
    return local;
  }

  int _nextLocalId() => -DateTime.now().microsecondsSinceEpoch;

  List<Activity> _demoActivities() {
    final now = DateTime.now();
    return [
      Activity(
        id: 1,
        title: 'Trip with Family',
        description: 'Outdoor family activity',
        category: 'outdoor',
        status: ActivityStatus.upcoming,
        date: DateTime(now.year, now.month, now.day + 2, 14, 45),
        visibility: 'public',
        createdByName: 'John Smith',
      ),
      Activity(
        id: 2,
        title: 'Playing Pool',
        description: 'Indoor game time',
        category: 'indoor',
        status: ActivityStatus.inProgress,
        date: DateTime(now.year, now.month, now.day, 18, 30),
        visibility: 'family',
        createdByName: 'Family Hub',
      ),
      Activity(
        id: 3,
        title: 'School Project Review',
        description: 'Prepare materials and documents',
        category: 'school',
        status: ActivityStatus.completed,
        date: DateTime(now.year, now.month, now.day - 1, 17, 0),
        visibility: 'family',
        createdByName: 'Parent',
      ),
    ];
  }
}
