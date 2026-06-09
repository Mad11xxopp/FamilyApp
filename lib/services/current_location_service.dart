import 'package:flutter/services.dart';

class CurrentLocation {
  final double lat;
  final double lng;
  final double? accuracyMeters;
  final DateTime? timestamp;

  const CurrentLocation({
    required this.lat,
    required this.lng,
    this.accuracyMeters,
    this.timestamp,
  });

  factory CurrentLocation.fromMap(Map<dynamic, dynamic> map) {
    final timestampMs = (map['timestamp'] as num?)?.toInt();
    return CurrentLocation(
      lat: (map['lat'] as num).toDouble(),
      lng: (map['lng'] as num).toDouble(),
      accuracyMeters: (map['accuracy'] as num?)?.toDouble(),
      timestamp:
          timestampMs == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(timestampMs),
    );
  }
}

class CurrentLocationService {
  static const _channel = MethodChannel('family_hub/location');

  Future<CurrentLocation> getCurrentLocation() async {
    final raw = await _channel.invokeMapMethod<String, dynamic>(
      'getCurrentLocation',
    );
    if (raw == null) {
      throw PlatformException(
        code: 'LOCATION_EMPTY',
        message: 'Location service returned no data.',
      );
    }
    return CurrentLocation.fromMap(raw);
  }
}
