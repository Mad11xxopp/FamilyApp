import '../models/health_record.dart';
import '../models/doctor.dart';
import 'api_client.dart';

class DoctorService {
  final ApiClient _api;

  DoctorService({required ApiClient api}) : _api = api;

  String _missingEndpointMessage(String name) =>
      '$name endpoint was not found on ${_api.baseUrl}. Restart the Node backend '
      'or run Flutter with --dart-define=API_BASE_URL=http://10.202.5.7:3000.';

  String _doctorHealthEndpointMessage() =>
      _missingEndpointMessage('Doctor health records');

  Future<dynamic> _getWithFallback(
    List<String> paths, {
    required String notFoundMessage,
  }) async {
    for (final path in paths) {
      try {
        return await _api.get(path);
      } on ApiException catch (error) {
        if (error.statusCode != 404) rethrow;
      }
    }
    throw ApiException(404, notFoundMessage);
  }

  Future<dynamic> _postWithFallback(
    List<String> paths,
    Map<String, dynamic> body, {
    required String notFoundMessage,
  }) async {
    for (final path in paths) {
      try {
        return await _api.post(path, body);
      } on ApiException catch (error) {
        if (error.statusCode != 404) rethrow;
      }
    }
    throw ApiException(404, notFoundMessage);
  }

  Future<DoctorProfile> registerDoctor(Map<String, dynamic> payload) async {
    final response = await _api.post('/auth/register-doctor', payload);
    final doctor =
        response is Map
            ? (response['doctor'] as Map?)?.cast<String, dynamic>()
            : null;
    if (doctor == null) {
      throw const ApiException(500, 'Doctor registration failed.');
    }
    return DoctorProfile.fromJson(doctor);
  }

  Future<DoctorProfile> me() async {
    final response = await _api.get('/doctors/me');
    if (response is! Map) {
      throw const ApiException(500, 'Doctor profile response is invalid.');
    }
    return DoctorProfile.fromJson(response.cast<String, dynamic>());
  }

  Future<DoctorDashboardData> dashboard() async {
    final response = await _api.get('/doctors/dashboard');
    if (response is! Map) {
      throw const ApiException(500, 'Doctor dashboard response is invalid.');
    }
    return DoctorDashboardData.fromJson(response.cast<String, dynamic>());
  }

  Future<Map<String, dynamic>> childMedicalProfile(int childId) async {
    final response = await _api.get(
      '/doctors/children/$childId/medical-profile',
    );
    if (response is! Map) {
      throw const ApiException(500, 'Medical profile response is invalid.');
    }
    return response.cast<String, dynamic>();
  }

  Future<void> createNote({
    required int childId,
    required String title,
    String? symptoms,
    String? diagnosis,
    String? treatmentPlan,
    String? prescriptions,
    String? recommendations,
    DateTime? followUpDate,
  }) async {
    await _api.post('/doctor-notes', {
      'childId': childId,
      'title': title,
      'symptoms': symptoms,
      'diagnosis': diagnosis,
      'treatmentPlan': treatmentPlan,
      'prescriptions': prescriptions,
      'recommendations': recommendations,
      'followUpDate': followUpDate?.toIso8601String(),
    });
  }

  Future<void> updateNote({
    required int noteId,
    required String title,
    String? symptoms,
    String? diagnosis,
    String? treatmentPlan,
    String? prescriptions,
    String? recommendations,
    DateTime? followUpDate,
  }) async {
    await _api.patch('/doctor-notes/$noteId', {
      'title': title,
      'symptoms': symptoms,
      'diagnosis': diagnosis,
      'treatmentPlan': treatmentPlan,
      'prescriptions': prescriptions,
      'recommendations': recommendations,
      'followUpDate': followUpDate?.toIso8601String(),
    });
  }

  Future<void> deleteNote(int noteId) async {
    await _api.delete('/doctor-notes/$noteId');
  }

  Future<List<Map<String, dynamic>>> doctorNotesForChild(int childId) async {
    final response = await _api.get('/doctor-notes/child/$childId');
    final rows =
        response is Map ? (response['notes'] as List? ?? const []) : const [];
    return rows
        .whereType<Map>()
        .map((item) => item.cast<String, dynamic>())
        .toList();
  }

  Future<Map<String, dynamic>> createFamilyHealthRecord({
    required String childName,
    required HealthRecord record,
  }) async {
    final response = await _api.post(
      '/health',
      _healthRecordPayload(childName: childName, record: record),
    );
    if (response is! Map) {
      throw const ApiException(500, 'Health record response is invalid.');
    }
    return response.cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> updateFamilyHealthRecord({
    required int recordId,
    required String childName,
    required HealthRecord record,
  }) async {
    final response = await _api.put(
      '/health/$recordId',
      _healthRecordPayload(childName: childName, record: record),
    );
    if (response is! Map) {
      throw const ApiException(500, 'Health record response is invalid.');
    }
    return response.cast<String, dynamic>();
  }

  Future<void> deleteFamilyHealthRecord(int recordId) async {
    await _api.delete('/health/$recordId');
  }

  Future<Map<String, dynamic>> createChildHealthRecord({
    required int childId,
    required HealthRecord record,
  }) async {
    final response = await _doctorHealthRequest(
      () => _api.post(
        '/doctors/children/$childId/health-records',
        _healthRecordPayload(record: record),
      ),
    );
    if (response is! Map) {
      throw const ApiException(500, 'Health record response is invalid.');
    }
    return response.cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> updateChildHealthRecord({
    required int childId,
    required int recordId,
    required HealthRecord record,
  }) async {
    final response = await _doctorHealthRequest(
      () => _api.put(
        '/doctors/children/$childId/health-records/$recordId',
        _healthRecordPayload(record: record),
      ),
    );
    if (response is! Map) {
      throw const ApiException(500, 'Health record response is invalid.');
    }
    return response.cast<String, dynamic>();
  }

  Future<void> deleteChildHealthRecord({
    required int childId,
    required int recordId,
  }) async {
    await _doctorHealthRequest(
      () => _api.delete('/doctors/children/$childId/health-records/$recordId'),
    );
  }

  Future<List<DoctorAccessRequest>> pendingParentRequests() async {
    final response = await _getWithFallback(const [
      '/parents/doctor-access/pending',
      '/doctors/family-access',
    ], notFoundMessage: _missingEndpointMessage('Doctor access'));
    final rows =
        response is Map
            ? (response['requests'] as List? ?? const [])
            : const [];
    return rows
        .whereType<Map>()
        .map((item) => DoctorAccessRequest.fromJson(item.cast()))
        .where((request) => request.status == 'pending')
        .toList();
  }

  Future<List<DoctorAccessRequest>> parentAccessList() async {
    final response = await _getWithFallback(const [
      '/parents/doctor-access',
      '/doctors/family-access',
    ], notFoundMessage: _missingEndpointMessage('Doctor access'));
    final rows =
        response is Map
            ? (response['requests'] as List? ?? const [])
            : const [];
    return rows
        .whereType<Map>()
        .map((item) => DoctorAccessRequest.fromJson(item.cast()))
        .toList();
  }

  Future<List<Map<String, dynamic>>> familyChildren() async {
    final response = await _getWithFallback(const [
      '/children',
      '/doctors/family-children',
    ], notFoundMessage: _missingEndpointMessage('Family children'));
    final rows =
        response is Map
            ? (response['children'] as List? ?? const [])
            : const [];
    return rows
        .whereType<Map>()
        .map((item) => item.cast<String, dynamic>())
        .toList();
  }

  Future<List<DoctorDirectoryEntry>> doctorDirectory() async {
    final response = await _getWithFallback(const [
      '/parents/doctor-access/doctors',
      '/doctors/directory',
    ], notFoundMessage: _missingEndpointMessage('Doctor directory'));
    final rows =
        response is Map ? (response['doctors'] as List? ?? const []) : const [];
    return rows
        .whereType<Map>()
        .map((item) => DoctorDirectoryEntry.fromJson(item.cast()))
        .toList();
  }

  Future<void> grantAccess({
    required int childId,
    String? childName,
    String? childFirstName,
    String? childLastName,
    int? childBirthYear,
    String? doctorEmail,
    String? medicalLicenseNumber,
    required List<String> allowedCategories,
    DateTime? expiresAt,
  }) async {
    await _postWithFallback(
      const ['/parents/doctor-access/grant', '/doctors/grant-child-access'],
      {
        'childId': childId,
        'childName': childName,
        'childFirstName': childFirstName,
        'childLastName': childLastName,
        'childBirthYear': childBirthYear,
        'doctorEmail': doctorEmail,
        'medicalLicenseNumber': medicalLicenseNumber,
        'allowedCategories': allowedCategories,
        'expiresAt': expiresAt?.toIso8601String(),
      },
      notFoundMessage: _missingEndpointMessage('Doctor access grant'),
    );
  }

  Future<void> approveAccess({
    required int accessId,
    required List<String> allowedCategories,
    DateTime? expiresAt,
  }) async {
    await _api.post('/parents/doctor-access/approve', {
      'accessId': accessId,
      'allowedCategories': allowedCategories,
      'expiresAt': expiresAt?.toIso8601String(),
    });
  }

  Future<void> rejectAccess(int accessId) async {
    await _api.post('/parents/doctor-access/reject', {'accessId': accessId});
  }

  Future<void> revokeAccess(int accessId) async {
    await _api.delete('/parents/doctor-access/$accessId');
  }

  Map<String, dynamic> _healthRecordPayload({
    String? childName,
    required HealthRecord record,
  }) {
    return {
      if (childName != null) 'child_name': childName,
      'record_type': record.type.name,
      'title': record.title,
      'description': record.description,
      'date': record.date?.toIso8601String(),
    };
  }

  Future<dynamic> _doctorHealthRequest(Future<dynamic> Function() run) async {
    try {
      return await run();
    } on ApiException catch (error) {
      if (error.statusCode == 404 &&
          error.message.contains('/doctors/children')) {
        throw ApiException(404, _doctorHealthEndpointMessage());
      }
      rethrow;
    }
  }
}
