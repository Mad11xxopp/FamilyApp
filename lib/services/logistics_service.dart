import 'dart:convert';
import 'dart:math';

import '../database/db_helper.dart';
import '../models/logistics_route_plan.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'role_service.dart';

class LogisticsService {
  static const _table = 'logistics_route_plans';

  final ApiClient _api;
  final AuthService _auth;
  final DBHelper _db;
  final RoleService _roles;

  LogisticsService({
    required ApiClient api,
    required AuthService auth,
    required DBHelper db,
    required RoleService roles,
  }) : _api = api,
       _auth = auth,
       _db = db,
       _roles = roles;

  Future<LogisticsRoutePlan> planRoute({
    required List<LogisticsRouteParent> availableParents,
    required List<LogisticsRouteStop> stops,
    DateTime? departureTime,
    String travelMode = 'driving',
  }) async {
    final request = {
      'availableParents':
          availableParents.map((parent) => parent.toMap()).toList(),
      'stops': stops.map((stop) => stop.toMap()).toList(),
      'departureTime': departureTime?.toIso8601String(),
      'travelMode': travelMode,
    };

    LogisticsRoutePlan plan;
    if (await _attachFirebaseAuthToken()) {
      try {
        final response = await _api.post('/logistics/route-plan', request);
        plan = LogisticsRoutePlan.fromMap(Map<String, dynamic>.from(response));
        await cacheLatestPlan(plan);
        return plan;
      } catch (_) {
        plan = _localPlan(
          availableParents: availableParents,
          stops: stops,
          departureTime: departureTime,
          travelMode: travelMode,
          extraWarnings: const [
            'Backend route service is unavailable. Showing offline estimate.',
          ],
        );
      }
    } else {
      plan = _localPlan(
        availableParents: availableParents,
        stops: stops,
        departureTime: departureTime,
        travelMode: travelMode,
        extraWarnings: const ['No auth token. Showing offline estimate.'],
      );
    }

    await cacheLatestPlan(plan);
    return plan;
  }

  Future<LogisticsRoutePlan?> loadLatestPlan() async {
    final rows = await _db.queryAll(
      _table,
      where:
          _roles.currentMember?.familyId == null
              ? null
              : 'family_id = ? OR family_id IS NULL',
      whereArgs:
          _roles.currentMember?.familyId == null
              ? null
              : [_roles.currentMember?.familyId],
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    try {
      final payload = jsonDecode(rows.first['payload'] as String);
      return LogisticsRoutePlan.fromMap(Map<String, dynamic>.from(payload));
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheLatestPlan(LogisticsRoutePlan plan) async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();
    final familyId = _roles.currentMember?.familyId;
    await db.delete(
      _table,
      where: familyId == null ? 'family_id IS NULL' : 'family_id = ?',
      whereArgs: familyId == null ? null : [familyId],
    );
    await db.insert(_table, {
      'title': 'Latest pickup plan',
      'payload': jsonEncode(plan.toMap()),
      'family_id': familyId,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<bool> _attachFirebaseAuthToken() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) return false;
    _api.setToken(token);
    return true;
  }

  LogisticsRoutePlan _localPlan({
    required List<LogisticsRouteParent> availableParents,
    required List<LogisticsRouteStop> stops,
    DateTime? departureTime,
    String travelMode = 'driving',
    List<String> extraWarnings = const [],
  }) {
    final candidates =
        availableParents
            .map(
              (parent) => _simulateParentRoute(
                parent: parent,
                stops: stops,
                departureTime: departureTime,
                travelMode: travelMode,
              ),
            )
            .toList();
    final best = _bestCandidate(candidates);
    final fastestDuration = candidates
        .where((candidate) => candidate.canMakeIt)
        .fold<int?>(
          null,
          (bestMinutes, candidate) =>
              bestMinutes == null
                  ? candidate.totalDurationMinutes
                  : min(bestMinutes, candidate.totalDurationMinutes),
        );
    final evaluations =
        candidates
            .map(
              (candidate) => ParentRouteEvaluation(
                parent: candidate.parent,
                canMakeIt: candidate.canMakeIt,
                totalDurationMinutes: candidate.totalDurationMinutes,
                lateStopsCount: candidate.lateStopsCount,
                startsAt: candidate.startsAt,
                endsAt: candidate.endsAt,
                isFastest:
                    fastestDuration != null &&
                    candidate.canMakeIt &&
                    candidate.totalDurationMinutes == fastestDuration,
                warnings: candidate.warnings,
              ),
            )
            .toList();
    final warnings = <String>[...extraWarnings, ...best.warnings];
    final canMakeIt = best.canMakeIt && best.warnings.isEmpty;
    final card = OfflineEmergencyRouteCard(
      generatedAt: DateTime.now(),
      canMakeIt: canMakeIt,
      parentName: best.parent.name,
      summary:
          canMakeIt
              ? 'Pickup route for ${best.parent.name}: ${best.totalDurationMinutes} min.'
              : 'Route has timing warnings for ${best.parent.name}.',
      stops:
          best.plannedStops
              .asMap()
              .entries
              .map(
                (entry) => {
                  'order': entry.key + 1,
                  'childName': entry.value.childName,
                  'label': entry.value.label,
                  'address': entry.value.location.label,
                  'eta': entry.value.eta.toIso8601String(),
                  'deadline': entry.value.deadline?.toIso8601String(),
                  'warning': entry.value.warning,
                },
              )
              .toList(),
      warnings: warnings,
    );

    return LogisticsRoutePlan(
      canMakeIt: canMakeIt,
      selectedParent: best.parent,
      routeOrder: best.plannedStops,
      totalDurationMinutes: best.totalDurationMinutes,
      totalDistanceMeters: best.totalDistanceMeters,
      matrixSource: 'offline_mock',
      directionsSource: 'offline_mock',
      travelMode: travelMode,
      routePolyline: [
        best.parent.location,
        ...best.plannedStops.map((stop) => stop.location),
      ],
      algorithm: 'nearest_neighbor',
      warnings: warnings,
      offlineEmergencyCard: card,
      parentEvaluations: evaluations,
    );
  }

  _LocalRouteCandidate _simulateParentRoute({
    required LogisticsRouteParent parent,
    required List<LogisticsRouteStop> stops,
    DateTime? departureTime,
    String travelMode = 'driving',
  }) {
    final requestedStart = departureTime ?? DateTime.now();
    final start =
        parent.availableFrom != null &&
                parent.availableFrom!.isAfter(requestedStart)
            ? parent.availableFrom!
            : requestedStart;
    final orderedStops = _nearestOrder(parent.location, stops);
    var cursor = parent.location;
    var current = start;
    var totalDistance = 0;
    var lateStops = 0;
    final planned = <PlannedRouteStop>[];
    final warnings = <String>[];

    for (final stop in orderedStops) {
      final distance = _haversineMeters(cursor, stop.location) * 1.25;
      totalDistance += distance.round();
      final speedKph = switch (travelMode) {
        'walking' => 5,
        'bicycling' => 15,
        _ => 32,
      };
      final travelMinutes = max(3, ((distance / 1000 / speedKph) * 60).round());
      current = current.add(Duration(minutes: travelMinutes));
      final latest = _latestAllowed(stop);
      final late = latest != null && current.isAfter(latest);
      final warning =
          late
              ? '${parent.name} cannot make ${stop.label}: ETA ${_time(current)} is ${current.difference(latest).inMinutes + 1} min late.'
              : null;
      if (warning != null) {
        warnings.add(warning);
        lateStops++;
      }

      planned.add(
        PlannedRouteStop(
          id: stop.id,
          childName: stop.childName,
          label: stop.label,
          location: stop.location,
          eta: current,
          deadline: stop.deadline,
          activityStartTime: stop.activityStartTime,
          travelMinutes: travelMinutes,
          serviceMinutes: stop.serviceMinutes,
          isLate: late,
          warning: warning,
        ),
      );
      current = current.add(Duration(minutes: stop.serviceMinutes));
      cursor = stop.location;
    }

    final availableUntil = parent.availableUntil;
    if (availableUntil != null && current.isAfter(availableUntil)) {
      warnings.add(
        '${parent.name} has an availability conflict: route ends at ${_time(current)}, available until ${_time(availableUntil)}.',
      );
      lateStops++;
    }

    return _LocalRouteCandidate(
      parent: parent,
      plannedStops: planned,
      totalDurationMinutes: current.difference(start).inMinutes,
      totalDistanceMeters: totalDistance,
      startsAt: start,
      endsAt: current,
      warnings: warnings,
      lateStopsCount: lateStops,
    );
  }

  _LocalRouteCandidate _bestCandidate(List<_LocalRouteCandidate> candidates) {
    final sorted = [...candidates];
    sorted.sort((a, b) {
      if (a.lateStopsCount != b.lateStopsCount) {
        return a.lateStopsCount - b.lateStopsCount;
      }
      return a.totalDurationMinutes - b.totalDurationMinutes;
    });
    return sorted.first;
  }

  List<LogisticsRouteStop> _nearestOrder(
    RouteCoordinate start,
    List<LogisticsRouteStop> stops,
  ) {
    final remaining = [...stops];
    final ordered = <LogisticsRouteStop>[];
    var cursor = start;
    while (remaining.isNotEmpty) {
      remaining.sort(
        (a, b) => _haversineMeters(
          cursor,
          a.location,
        ).compareTo(_haversineMeters(cursor, b.location)),
      );
      final next = remaining.removeAt(0);
      ordered.add(next);
      cursor = next.location;
    }
    return ordered;
  }

  DateTime? _latestAllowed(LogisticsRouteStop stop) {
    if (stop.deadline != null && stop.activityStartTime != null) {
      return stop.deadline!.isBefore(stop.activityStartTime!)
          ? stop.deadline
          : stop.activityStartTime;
    }
    return stop.deadline ?? stop.activityStartTime;
  }

  double _haversineMeters(RouteCoordinate a, RouteCoordinate b) {
    const earthRadius = 6371000.0;
    final dLat = _rad(b.lat - a.lat);
    final dLng = _rad(b.lng - a.lng);
    final lat1 = _rad(a.lat);
    final lat2 = _rad(b.lat);
    final h =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1) * cos(lat2) * sin(dLng / 2) * sin(dLng / 2);
    return 2 * earthRadius * asin(sqrt(h));
  }

  double _rad(double value) => value * pi / 180;

  String _time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}

class _LocalRouteCandidate {
  final LogisticsRouteParent parent;
  final List<PlannedRouteStop> plannedStops;
  final int totalDurationMinutes;
  final int totalDistanceMeters;
  final DateTime startsAt;
  final DateTime endsAt;
  final List<String> warnings;
  final int lateStopsCount;

  const _LocalRouteCandidate({
    required this.parent,
    required this.plannedStops,
    required this.totalDurationMinutes,
    required this.totalDistanceMeters,
    required this.startsAt,
    required this.endsAt,
    required this.warnings,
    required this.lateStopsCount,
  });

  bool get canMakeIt => lateStopsCount == 0;
}
