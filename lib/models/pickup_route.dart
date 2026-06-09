class PickupRoute {
  final int? id;
  final String title;
  final int? childId;
  final String pickupLocation;
  final String dropoffLocation;
  final String? driverName;
  final String? vehicle;
  final String? departureTime;
  final String? returnTime;
  final String? weekdays;
  final String? notes;
  final int? familyId;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  PickupRoute({
    this.id,
    required this.title,
    this.childId,
    required this.pickupLocation,
    required this.dropoffLocation,
    this.driverName,
    this.vehicle,
    this.departureTime,
    this.returnTime,
    this.weekdays,
    this.notes,
    this.familyId,
    this.isActive = true,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'title': title,
    'child_id': childId,
    'pickup_location': pickupLocation,
    'dropoff_location': dropoffLocation,
    'driver_name': driverName,
    'vehicle': vehicle,
    'departure_time': departureTime,
    'return_time': returnTime,
    'weekdays': weekdays,
    'notes': notes,
    'family_id': familyId,
    'is_active': isActive ? 1 : 0,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  factory PickupRoute.fromMap(Map<String, dynamic> map) => PickupRoute(
    id: map['id'] as int?,
    title: map['title'] as String,
    childId: map['child_id'] as int?,
    pickupLocation: map['pickup_location'] as String,
    dropoffLocation: map['dropoff_location'] as String,
    driverName: map['driver_name'] as String?,
    vehicle: map['vehicle'] as String?,
    departureTime: map['departure_time'] as String?,
    returnTime: map['return_time'] as String?,
    weekdays: map['weekdays'] as String?,
    notes: map['notes'] as String?,
    familyId: map['family_id'] as int?,
    isActive: ((map['is_active'] as num?)?.toInt() ?? 1) == 1,
    createdAt: DateTime.parse(map['created_at'] as String),
    updatedAt: DateTime.parse(map['updated_at'] as String),
  );

  PickupRoute copyWith({
    int? id,
    String? title,
    int? childId,
    String? pickupLocation,
    String? dropoffLocation,
    String? driverName,
    String? vehicle,
    String? departureTime,
    String? returnTime,
    String? weekdays,
    String? notes,
    int? familyId,
    bool? isActive,
    DateTime? updatedAt,
  }) => PickupRoute(
    id: id ?? this.id,
    title: title ?? this.title,
    childId: childId ?? this.childId,
    pickupLocation: pickupLocation ?? this.pickupLocation,
    dropoffLocation: dropoffLocation ?? this.dropoffLocation,
    driverName: driverName ?? this.driverName,
    vehicle: vehicle ?? this.vehicle,
    departureTime: departureTime ?? this.departureTime,
    returnTime: returnTime ?? this.returnTime,
    weekdays: weekdays ?? this.weekdays,
    notes: notes ?? this.notes,
    familyId: familyId ?? this.familyId,
    isActive: isActive ?? this.isActive,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );
}
