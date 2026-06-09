class RouteCoordinate {
  final double lat;
  final double lng;
  final String label;

  const RouteCoordinate({
    required this.lat,
    required this.lng,
    required this.label,
  });

  Map<String, dynamic> toMap() => {'lat': lat, 'lng': lng, 'label': label};

  factory RouteCoordinate.fromMap(Map<String, dynamic> map) => RouteCoordinate(
    lat: (map['lat'] as num).toDouble(),
    lng: (map['lng'] as num).toDouble(),
    label: map['label']?.toString() ?? 'Location',
  );
}

class LogisticsRouteParent {
  final String id;
  final String name;
  final String role;
  final RouteCoordinate location;
  final DateTime? availableFrom;
  final DateTime? availableUntil;

  const LogisticsRouteParent({
    required this.id,
    required this.name,
    required this.role,
    required this.location,
    this.availableFrom,
    this.availableUntil,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'role': role,
    'location': location.toMap(),
    'availableFrom': availableFrom?.toIso8601String(),
    'availableUntil': availableUntil?.toIso8601String(),
  };

  factory LogisticsRouteParent.fromMap(Map<String, dynamic> map) =>
      LogisticsRouteParent(
        id: map['id']?.toString() ?? 'parent',
        name: map['name']?.toString() ?? 'Parent',
        role: map['role']?.toString() ?? 'Parent',
        location: RouteCoordinate.fromMap(
          Map<String, dynamic>.from(map['location'] as Map),
        ),
        availableFrom: _date(map['availableFrom'] ?? map['available_from']),
        availableUntil: _date(map['availableUntil'] ?? map['available_until']),
      );
}

class LogisticsRouteStop {
  final String id;
  final int? childId;
  final String childName;
  final String label;
  final RouteCoordinate location;
  final DateTime? deadline;
  final DateTime? activityStartTime;
  final int serviceMinutes;

  const LogisticsRouteStop({
    required this.id,
    this.childId,
    required this.childName,
    required this.label,
    required this.location,
    this.deadline,
    this.activityStartTime,
    this.serviceMinutes = 5,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'childId': childId,
    'childName': childName,
    'label': label,
    'location': location.toMap(),
    'deadline': deadline?.toIso8601String(),
    'activityStartTime': activityStartTime?.toIso8601String(),
    'serviceMinutes': serviceMinutes,
  };

  factory LogisticsRouteStop.fromMap(Map<String, dynamic> map) =>
      LogisticsRouteStop(
        id: map['id']?.toString() ?? 'stop',
        childId: (map['childId'] as num?)?.toInt(),
        childName: map['childName']?.toString() ?? '',
        label: map['label']?.toString() ?? 'Stop',
        location: RouteCoordinate.fromMap(
          Map<String, dynamic>.from(map['location'] as Map),
        ),
        deadline: _date(map['deadline']),
        activityStartTime: _date(map['activityStartTime']),
        serviceMinutes: (map['serviceMinutes'] as num?)?.toInt() ?? 5,
      );
}

class PlannedRouteStop {
  final String id;
  final String childName;
  final String label;
  final RouteCoordinate location;
  final DateTime eta;
  final DateTime? deadline;
  final DateTime? activityStartTime;
  final int travelMinutes;
  final int serviceMinutes;
  final bool isLate;
  final String? warning;

  const PlannedRouteStop({
    required this.id,
    required this.childName,
    required this.label,
    required this.location,
    required this.eta,
    this.deadline,
    this.activityStartTime,
    required this.travelMinutes,
    required this.serviceMinutes,
    required this.isLate,
    this.warning,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'childName': childName,
    'label': label,
    'location': location.toMap(),
    'eta': eta.toIso8601String(),
    'deadline': deadline?.toIso8601String(),
    'activityStartTime': activityStartTime?.toIso8601String(),
    'travelMinutes': travelMinutes,
    'serviceMinutes': serviceMinutes,
    'isLate': isLate,
    'warning': warning,
  };

  factory PlannedRouteStop.fromMap(Map<String, dynamic> map) =>
      PlannedRouteStop(
        id: map['id']?.toString() ?? 'stop',
        childName: map['childName']?.toString() ?? '',
        label: map['label']?.toString() ?? 'Stop',
        location: RouteCoordinate.fromMap(
          Map<String, dynamic>.from(map['location'] as Map),
        ),
        eta: _date(map['eta']) ?? DateTime.now(),
        deadline: _date(map['deadline']),
        activityStartTime: _date(map['activityStartTime']),
        travelMinutes: (map['travelMinutes'] as num?)?.toInt() ?? 0,
        serviceMinutes: (map['serviceMinutes'] as num?)?.toInt() ?? 0,
        isLate: map['isLate'] == true || map['is_late'] == true,
        warning: map['warning']?.toString(),
      );
}

class OfflineEmergencyRouteCard {
  final DateTime generatedAt;
  final bool canMakeIt;
  final String parentName;
  final String summary;
  final List<Map<String, dynamic>> stops;
  final List<String> warnings;

  const OfflineEmergencyRouteCard({
    required this.generatedAt,
    required this.canMakeIt,
    required this.parentName,
    required this.summary,
    required this.stops,
    required this.warnings,
  });

  Map<String, dynamic> toMap() => {
    'generatedAt': generatedAt.toIso8601String(),
    'canMakeIt': canMakeIt,
    'parentName': parentName,
    'summary': summary,
    'stops': stops,
    'warnings': warnings,
  };

  factory OfflineEmergencyRouteCard.fromMap(Map<String, dynamic> map) =>
      OfflineEmergencyRouteCard(
        generatedAt: _date(map['generatedAt']) ?? DateTime.now(),
        canMakeIt: map['canMakeIt'] == true,
        parentName: map['parentName']?.toString() ?? 'Parent',
        summary: map['summary']?.toString() ?? '',
        stops:
            (map['stops'] as List? ?? const [])
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList(),
        warnings:
            (map['warnings'] as List? ?? const [])
                .map((item) => item.toString())
                .toList(),
      );
}

class ParentRouteEvaluation {
  final LogisticsRouteParent parent;
  final bool canMakeIt;
  final int totalDurationMinutes;
  final int lateStopsCount;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool isFastest;
  final List<String> warnings;

  const ParentRouteEvaluation({
    required this.parent,
    required this.canMakeIt,
    required this.totalDurationMinutes,
    required this.lateStopsCount,
    required this.startsAt,
    required this.endsAt,
    required this.isFastest,
    required this.warnings,
  });

  Map<String, dynamic> toMap() => {
    'parent': parent.toMap(),
    'canMakeIt': canMakeIt,
    'totalDurationMinutes': totalDurationMinutes,
    'lateStopsCount': lateStopsCount,
    'startsAt': startsAt.toIso8601String(),
    'endsAt': endsAt.toIso8601String(),
    'isFastest': isFastest,
    'warnings': warnings,
  };

  factory ParentRouteEvaluation.fromMap(Map<String, dynamic> map) =>
      ParentRouteEvaluation(
        parent: LogisticsRouteParent.fromMap(
          Map<String, dynamic>.from(map['parent'] as Map),
        ),
        canMakeIt: map['canMakeIt'] == true,
        totalDurationMinutes:
            (map['totalDurationMinutes'] as num?)?.toInt() ?? 0,
        lateStopsCount: (map['lateStopsCount'] as num?)?.toInt() ?? 0,
        startsAt: _date(map['startsAt']) ?? DateTime.now(),
        endsAt: _date(map['endsAt']) ?? DateTime.now(),
        isFastest: map['isFastest'] == true,
        warnings:
            (map['warnings'] as List? ?? const [])
                .map((item) => item.toString())
                .toList(),
      );
}

class LogisticsRoutePlan {
  final bool canMakeIt;
  final LogisticsRouteParent selectedParent;
  final List<PlannedRouteStop> routeOrder;
  final int totalDurationMinutes;
  final int totalDistanceMeters;
  final String matrixSource;
  final String directionsSource;
  final String travelMode;
  final List<RouteCoordinate> routePolyline;
  final String algorithm;
  final List<String> warnings;
  final OfflineEmergencyRouteCard offlineEmergencyCard;
  final List<ParentRouteEvaluation> parentEvaluations;

  const LogisticsRoutePlan({
    required this.canMakeIt,
    required this.selectedParent,
    required this.routeOrder,
    required this.totalDurationMinutes,
    required this.totalDistanceMeters,
    required this.matrixSource,
    this.directionsSource = 'mock',
    this.travelMode = 'driving',
    this.routePolyline = const [],
    required this.algorithm,
    required this.warnings,
    required this.offlineEmergencyCard,
    this.parentEvaluations = const [],
  });

  Map<String, dynamic> toMap() => {
    'canMakeIt': canMakeIt,
    'selectedParent': selectedParent.toMap(),
    'routeOrder': routeOrder.map((stop) => stop.toMap()).toList(),
    'totalDurationMinutes': totalDurationMinutes,
    'totalDistanceMeters': totalDistanceMeters,
    'matrixSource': matrixSource,
    'directionsSource': directionsSource,
    'travelMode': travelMode,
    'routePolyline': routePolyline.map((point) => point.toMap()).toList(),
    'algorithm': algorithm,
    'warnings': warnings,
    'offlineEmergencyCard': offlineEmergencyCard.toMap(),
    'parentEvaluations':
        parentEvaluations.map((evaluation) => evaluation.toMap()).toList(),
  };

  factory LogisticsRoutePlan.fromMap(Map<String, dynamic> map) =>
      LogisticsRoutePlan(
        canMakeIt: map['canMakeIt'] == true,
        selectedParent: LogisticsRouteParent.fromMap(
          Map<String, dynamic>.from(map['selectedParent'] as Map),
        ),
        routeOrder:
            (map['routeOrder'] as List? ?? const [])
                .whereType<Map>()
                .map(
                  (item) =>
                      PlannedRouteStop.fromMap(Map<String, dynamic>.from(item)),
                )
                .toList(),
        totalDurationMinutes:
            (map['totalDurationMinutes'] as num?)?.toInt() ?? 0,
        totalDistanceMeters: (map['totalDistanceMeters'] as num?)?.toInt() ?? 0,
        matrixSource: map['matrixSource']?.toString() ?? 'mock',
        directionsSource: map['directionsSource']?.toString() ?? 'mock',
        travelMode: map['travelMode']?.toString() ?? 'driving',
        routePolyline:
            (map['routePolyline'] as List? ?? const [])
                .whereType<Map>()
                .map(
                  (item) =>
                      RouteCoordinate.fromMap(Map<String, dynamic>.from(item)),
                )
                .toList(),
        algorithm: map['algorithm']?.toString() ?? 'nearest_neighbor',
        warnings:
            (map['warnings'] as List? ?? const [])
                .map((item) => item.toString())
                .toList(),
        offlineEmergencyCard: OfflineEmergencyRouteCard.fromMap(
          Map<String, dynamic>.from(map['offlineEmergencyCard'] as Map),
        ),
        parentEvaluations:
            (map['parentEvaluations'] as List? ?? const [])
                .whereType<Map>()
                .map(
                  (item) => ParentRouteEvaluation.fromMap(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList(),
      );
}

DateTime? _date(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}
