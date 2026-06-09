import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class RegistrationProfile {
  final String firstName;
  final String lastName;
  final int birthYear;
  final String? phone;

  const RegistrationProfile({
    required this.firstName,
    required this.lastName,
    required this.birthYear,
    this.phone,
  });

  String get displayName => '$firstName $lastName'.trim();

  Map<String, dynamic> toMap() => {
    'firstName': firstName,
    'lastName': lastName,
    'birthYear': birthYear,
    'phone': phone,
  };

  factory RegistrationProfile.fromMap(Map<String, dynamic> map) =>
      RegistrationProfile(
        firstName: map['firstName']?.toString() ?? '',
        lastName: map['lastName']?.toString() ?? '',
        birthYear: (map['birthYear'] as num?)?.toInt() ?? DateTime.now().year,
        phone: map['phone']?.toString(),
      );
}

class RegistrationProfileStore {
  static String _key(String uid) => 'pending_registration_profile_$uid';

  static Future<void> save({
    required String uid,
    required RegistrationProfile profile,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(uid), jsonEncode(profile.toMap()));
  }

  static Future<RegistrationProfile?> load(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(uid));
    if (raw == null || raw.isEmpty) return null;
    try {
      return RegistrationProfile.fromMap(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(uid));
  }
}
