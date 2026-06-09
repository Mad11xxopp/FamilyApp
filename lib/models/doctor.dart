class DoctorProfile {
  final int id;
  final String email;
  final String fullName;
  final String status;
  final String? clinicName;
  final String? specialization;
  final String? rejectionReason;

  const DoctorProfile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.status,
    this.clinicName,
    this.specialization,
    this.rejectionReason,
  });

  factory DoctorProfile.fromJson(Map<String, dynamic> json) => DoctorProfile(
    id: (json['id'] as num?)?.toInt() ?? 0,
    email: (json['email'] as String?) ?? '',
    fullName: (json['fullName'] as String?) ?? '',
    status:
        (json['status'] as String?) ??
        (json['doctorStatus'] as String?) ??
        'pending_verification',
    clinicName: json['clinicName'] as String?,
    specialization: json['specialization'] as String?,
    rejectionReason: json['rejectionReason'] as String?,
  );
}

class DoctorDirectoryEntry {
  final int id;
  final String email;
  final String fullName;
  final String status;
  final String? clinicName;
  final String? specialization;
  final String? medicalLicenseNumber;
  final String? city;
  final String? country;

  const DoctorDirectoryEntry({
    required this.id,
    required this.email,
    required this.fullName,
    required this.status,
    this.clinicName,
    this.specialization,
    this.medicalLicenseNumber,
    this.city,
    this.country,
  });

  bool get isApproved => status == 'approved';

  String get label {
    final parts = [
      fullName,
      if (specialization?.isNotEmpty == true) specialization!,
      if (clinicName?.isNotEmpty == true) clinicName!,
    ];
    return parts.join(' / ');
  }

  factory DoctorDirectoryEntry.fromJson(Map<String, dynamic> json) =>
      DoctorDirectoryEntry(
        id: (json['id'] as num?)?.toInt() ?? 0,
        email: (json['email'] as String?) ?? '',
        fullName: (json['fullName'] as String?) ?? 'Doctor',
        status: (json['status'] as String?) ?? 'pending_verification',
        clinicName: json['clinicName'] as String?,
        specialization: json['specialization'] as String?,
        medicalLicenseNumber: json['medicalLicenseNumber'] as String?,
        city: json['city'] as String?,
        country: json['country'] as String?,
      );
}

class DoctorAssignedChild {
  final int childId;
  final String childName;
  final String? familyName;
  final List<String> allowedCategories;
  final DateTime? expiresAt;

  const DoctorAssignedChild({
    required this.childId,
    required this.childName,
    this.familyName,
    this.allowedCategories = const [],
    this.expiresAt,
  });

  factory DoctorAssignedChild.fromJson(Map<String, dynamic> json) =>
      DoctorAssignedChild(
        childId: (json['childId'] as num?)?.toInt() ?? 0,
        childName: (json['childName'] as String?) ?? 'Child',
        familyName: json['familyName'] as String?,
        allowedCategories:
            (json['allowedCategories'] as List? ?? const [])
                .map((item) => item.toString())
                .toList(),
        expiresAt: DateTime.tryParse((json['expiresAt'] as String?) ?? ''),
      );
}

class DoctorDashboardData {
  final DoctorProfile doctor;
  final List<DoctorAssignedChild> assignedChildren;
  final List<Map<String, dynamic>> upcomingAppointments;
  final List<Map<String, dynamic>> recentNotes;
  final List<Map<String, dynamic>> pendingFollowUps;

  const DoctorDashboardData({
    required this.doctor,
    required this.assignedChildren,
    this.upcomingAppointments = const [],
    this.recentNotes = const [],
    this.pendingFollowUps = const [],
  });

  factory DoctorDashboardData.fromJson(Map<String, dynamic> json) =>
      DoctorDashboardData(
        doctor: DoctorProfile.fromJson(
          (json['doctor'] as Map?)?.cast<String, dynamic>() ??
              const <String, dynamic>{},
        ),
        assignedChildren:
            (json['assignedChildren'] as List? ?? const [])
                .whereType<Map>()
                .map((item) => DoctorAssignedChild.fromJson(item.cast()))
                .toList(),
        upcomingAppointments:
            (json['upcomingAppointments'] as List? ?? const [])
                .whereType<Map>()
                .map((item) => item.cast<String, dynamic>())
                .toList(),
        recentNotes:
            (json['recentNotes'] as List? ?? const [])
                .whereType<Map>()
                .map((item) => item.cast<String, dynamic>())
                .toList(),
        pendingFollowUps:
            (json['pendingFollowUps'] as List? ?? const [])
                .whereType<Map>()
                .map((item) => item.cast<String, dynamic>())
                .toList(),
      );
}

class DoctorAccessRequest {
  final int id;
  final int doctorId;
  final int childId;
  final String childName;
  final String doctorName;
  final String? familyName;
  final String status;
  final String? specialization;
  final String? clinicName;
  final List<String> allowedCategories;

  const DoctorAccessRequest({
    required this.id,
    required this.doctorId,
    required this.childId,
    required this.childName,
    required this.doctorName,
    this.familyName,
    required this.status,
    this.specialization,
    this.clinicName,
    this.allowedCategories = const [],
  });

  factory DoctorAccessRequest.fromJson(Map<String, dynamic> json) =>
      DoctorAccessRequest(
        id: (json['id'] as num?)?.toInt() ?? 0,
        doctorId: (json['doctorId'] as num?)?.toInt() ?? 0,
        childId: (json['childId'] as num?)?.toInt() ?? 0,
        childName: (json['childName'] as String?) ?? 'Child',
        doctorName: (json['doctorName'] as String?) ?? 'Doctor',
        familyName: json['familyName'] as String?,
        status: (json['accessStatus'] as String?) ?? 'pending',
        specialization: json['specialization'] as String?,
        clinicName: json['clinicName'] as String?,
        allowedCategories:
            (json['allowedCategories'] as List? ?? const [])
                .map((item) => item.toString())
                .toList(),
      );
}
