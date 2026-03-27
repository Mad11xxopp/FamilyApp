// Application-wide constants and enumerations.

/// Default backend API base URL.
/// On Android emulator use 10.0.2.2 to reach the host machine.
/// Override at build time: --dart-define=API_BASE_URL=https://your-server.com
const String defaultApiBaseUrl = 'http://10.0.2.2:3000';

/// Roles a family member can have.
enum FamilyRole { parent, child, caregiver, familyAdmin }

/// Human-readable labels for each role.
const Map<FamilyRole, String> roleLabels = {
  FamilyRole.familyAdmin: 'Family Administrator',
  FamilyRole.parent: 'Parent',
  FamilyRole.caregiver: 'Caregiver',
  FamilyRole.child: 'Child',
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
  },
  FamilyRole.caregiver: {
    Permission.viewSchedule,
    Permission.editSchedule,
    Permission.viewBudget,
    Permission.addBudget,
    Permission.viewHealth,
    Permission.updateHealth,
    Permission.viewShoppingList,
    Permission.editShoppingList,
  },
  FamilyRole.child: {
    Permission.viewSchedule,
    Permission.viewBudget,
    Permission.viewShoppingList,
    Permission.viewHealth,
  },
};

/// Parses a role string from the database, handling legacy 'caretaker' values.
FamilyRole parseRole(String value) {
  if (value == 'caretaker') return FamilyRole.caregiver;
  return FamilyRole.values.byName(value);
}

/// Database configuration.
const String dbName = 'family_hub.db';
const int dbVersion = 9;
