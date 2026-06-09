import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/constants.dart';
import '../models/family_member.dart';
import 'api_client.dart';
import 'auth_service.dart';

class BackendAccountService {
  final ApiClient _api;
  final AuthService _auth;

  BackendAccountService({required ApiClient api, required AuthService auth})
    : _api = api,
      _auth = auth;

  Future<bool> linkCurrentUserToFamily({
    required FamilyMember member,
    required String familyCode,
    required String familyName,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return false;

    try {
      final token = await user.getIdToken().timeout(
        const Duration(seconds: 6),
        onTimeout: () => null,
      );
      if (token == null || token.isEmpty) return false;
      _api.setToken(token);
      final response = await _api.post('/auth/firebase-link', {
        'name': member.name,
        'firstName': member.firstName,
        'lastName': member.lastName,
        'birthYear': member.birthYear,
        'phone': member.phone,
        'role': _backendRole(member.role),
        'familyCode': familyCode,
        'familyName': familyName,
      });
      if (response is Map && response['token'] is String) {
        _api.setToken(response['token'] as String);
      }
      return true;
    } catch (error) {
      debugPrint('Backend account link skipped: $error');
      return false;
    }
  }

  String _backendRole(FamilyRole role) {
    switch (role) {
      case FamilyRole.familyAdmin:
        return 'Admin';
      case FamilyRole.parent:
        return 'Parent';
      case FamilyRole.caregiver:
        return 'Caregiver';
      case FamilyRole.child:
        return 'Child';
      case FamilyRole.doctor:
        return 'Doctor';
    }
  }
}
