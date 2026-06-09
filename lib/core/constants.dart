// Application-wide constants and enumerations.

/// Default backend API base URL.
/// On Android emulator use 10.202.5.7 to reach the host machine.
/// Override at build time: --dart-define=API_BASE_URL=https://your-server.com
const String defaultApiBaseUrl = 'http://10.202.5.7:3000';

/// Roles a family member can have.
enum FamilyRole { parent, child, caregiver, familyAdmin, doctor }

/// Human-readable labels for each role.
const Map<FamilyRole, String> roleLabels = {
  FamilyRole.familyAdmin: 'Family Administrator',
  FamilyRole.parent: 'Parent',
  FamilyRole.caregiver: 'Caregiver',
  FamilyRole.child: 'Child',
  FamilyRole.doctor: 'Doctor',
};

/// Permissions that can be checked against a role.
enum Permission {
  viewSchedule,
  editSchedule,
  viewBudget,
  addBudget,
  editBudget,
  viewHealth,
  updateHealth,
  editHealth,
  manageFamily,
  managePIN,
  viewShoppingList,
  editShoppingList,
  manageRoles,
  viewChores,
  createChores,
  viewAllowance,
  manageAllowance,
  viewPickupRoutes,
  managePickupRoutes,
  viewEmergencyContacts,
  manageEmergencyContacts,
  viewAuditLog,
  viewDocuments,
  manageDocuments,
  viewNotifications,
  manageNotifications,
  viewAssignedChildren,
  viewChildMedicalProfile,
  createDoctorNotes,
  updateMedicalObservations,
  suggestTreatmentPlan,
  uploadMedicalFiles,
  requestFollowUpAppointment,
  manageDoctorAccess,
}

/// Maps each role to its allowed permissions.
const Map<FamilyRole, Set<Permission>> rolePermissions = {
  FamilyRole.familyAdmin: {
    Permission.viewSchedule,
    Permission.editSchedule,
    Permission.viewBudget,
    Permission.addBudget,
    Permission.editBudget,
    Permission.viewHealth,
    Permission.updateHealth,
    Permission.editHealth,
    Permission.manageFamily,
    Permission.managePIN,
    Permission.viewShoppingList,
    Permission.editShoppingList,
    Permission.manageRoles,
    Permission.viewChores,
    Permission.createChores,
    Permission.viewAllowance,
    Permission.manageAllowance,
    Permission.viewPickupRoutes,
    Permission.managePickupRoutes,
    Permission.viewEmergencyContacts,
    Permission.manageEmergencyContacts,
    Permission.viewAuditLog,
    Permission.viewDocuments,
    Permission.manageDocuments,
    Permission.viewNotifications,
    Permission.manageNotifications,
    Permission.manageDoctorAccess,
  },
  FamilyRole.parent: {
    Permission.viewSchedule,
    Permission.editSchedule,
    Permission.viewBudget,
    Permission.addBudget,
    Permission.editBudget,
    Permission.viewHealth,
    Permission.updateHealth,
    Permission.editHealth,
    Permission.manageFamily,
    Permission.managePIN,
    Permission.viewShoppingList,
    Permission.editShoppingList,
    Permission.viewChores,
    Permission.createChores,
    Permission.viewAllowance,
    Permission.manageAllowance,
    Permission.viewPickupRoutes,
    Permission.managePickupRoutes,
    Permission.viewEmergencyContacts,
    Permission.manageEmergencyContacts,
    Permission.viewAuditLog,
    Permission.viewDocuments,
    Permission.manageDocuments,
    Permission.viewNotifications,
    Permission.manageNotifications,
    Permission.manageDoctorAccess,
  },
  FamilyRole.caregiver: {
    Permission.viewSchedule,
    Permission.editSchedule,
    Permission.viewHealth,
    Permission.updateHealth,
    Permission.viewShoppingList,
    Permission.editShoppingList,
    Permission.viewChores,
    Permission.viewAllowance,
    Permission.viewPickupRoutes,
    Permission.managePickupRoutes,
    Permission.viewEmergencyContacts,
    Permission.viewDocuments,
    Permission.viewNotifications,
    Permission.manageNotifications,
  },
  FamilyRole.child: {
    Permission.viewSchedule,
    Permission.viewShoppingList,
    Permission.viewHealth,
    Permission.viewChores,
    Permission.viewAllowance,
    Permission.viewPickupRoutes,
    Permission.viewEmergencyContacts,
    Permission.viewDocuments,
    Permission.viewNotifications,
  },
  FamilyRole.doctor: {
    Permission.viewHealth,
    Permission.viewDocuments,
    Permission.viewNotifications,
    Permission.viewAssignedChildren,
    Permission.viewChildMedicalProfile,
    Permission.createDoctorNotes,
    Permission.updateMedicalObservations,
    Permission.suggestTreatmentPlan,
    Permission.uploadMedicalFiles,
    Permission.requestFollowUpAppointment,
  },
};

/// Parses a role string from the database, handling legacy 'caretaker' values.
FamilyRole parseRole(String value) {
  final normalized = value.trim();
  switch (normalized) {
    case 'Admin':
    case 'familyAdmin':
      return FamilyRole.familyAdmin;
    case 'Parent':
    case 'parent':
      return FamilyRole.parent;
    case 'Caregiver':
    case 'caregiver':
    case 'caretaker':
      return FamilyRole.caregiver;
    case 'Child':
    case 'child':
      return FamilyRole.child;
    case 'Doctor':
    case 'doctor':
      return FamilyRole.doctor;
    default:
      return FamilyRole.parent;
  }
}

/// Database configuration.
const String dbName = 'family_hub.db';
const int dbVersion = 24;
