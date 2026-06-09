import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:family_hub/core/constants.dart';

void main() {
  testWidgets('test runner can pump a basic widget', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Text('FamilyApp test ready'),
      ),
    );

    expect(find.text('FamilyApp test ready'), findsOneWidget);
  });

  test('parents can manage chores and allowance', () {
    final parentPermissions = rolePermissions[FamilyRole.parent]!;

    expect(parentPermissions, contains(Permission.viewChores));
    expect(parentPermissions, contains(Permission.createChores));
    expect(parentPermissions, contains(Permission.viewAllowance));
    expect(parentPermissions, contains(Permission.manageAllowance));
    expect(parentPermissions, contains(Permission.managePickupRoutes));
    expect(parentPermissions, contains(Permission.viewEmergencyContacts));
    expect(parentPermissions, contains(Permission.manageEmergencyContacts));
    expect(parentPermissions, contains(Permission.viewAuditLog));
  });

  test('children can view chores and allowance without parent controls', () {
    final childPermissions = rolePermissions[FamilyRole.child]!;

    expect(childPermissions, contains(Permission.viewChores));
    expect(childPermissions, contains(Permission.viewAllowance));
    expect(childPermissions, contains(Permission.viewPickupRoutes));
    expect(childPermissions, contains(Permission.viewEmergencyContacts));
    expect(childPermissions, isNot(contains(Permission.viewBudget)));
    expect(childPermissions, isNot(contains(Permission.createChores)));
    expect(childPermissions, isNot(contains(Permission.manageAllowance)));
    expect(
      childPermissions,
      isNot(contains(Permission.manageEmergencyContacts)),
    );
    expect(childPermissions, isNot(contains(Permission.viewAuditLog)));
  });

  test(
    'caregivers can help with logistics and health without family budget',
    () {
      final caregiverPermissions = rolePermissions[FamilyRole.caregiver]!;

      expect(caregiverPermissions, contains(Permission.viewSchedule));
      expect(caregiverPermissions, contains(Permission.editSchedule));
      expect(caregiverPermissions, contains(Permission.viewHealth));
      expect(caregiverPermissions, contains(Permission.updateHealth));
      expect(caregiverPermissions, contains(Permission.managePickupRoutes));
      expect(caregiverPermissions, contains(Permission.viewEmergencyContacts));
      expect(caregiverPermissions, isNot(contains(Permission.viewBudget)));
      expect(caregiverPermissions, isNot(contains(Permission.addBudget)));
      expect(caregiverPermissions, isNot(contains(Permission.editBudget)));
      expect(
        caregiverPermissions,
        isNot(contains(Permission.manageEmergencyContacts)),
      );
      expect(caregiverPermissions, isNot(contains(Permission.viewAuditLog)));
    },
  );

  test('doctors only get assigned child medical permissions', () {
    final doctorPermissions = rolePermissions[FamilyRole.doctor]!;

    expect(doctorPermissions, contains(Permission.viewAssignedChildren));
    expect(doctorPermissions, contains(Permission.viewChildMedicalProfile));
    expect(doctorPermissions, contains(Permission.createDoctorNotes));
    expect(doctorPermissions, contains(Permission.updateMedicalObservations));
    expect(doctorPermissions, contains(Permission.suggestTreatmentPlan));
    expect(doctorPermissions, contains(Permission.uploadMedicalFiles));
    expect(doctorPermissions, isNot(contains(Permission.viewBudget)));
    expect(doctorPermissions, isNot(contains(Permission.viewChores)));
    expect(doctorPermissions, isNot(contains(Permission.viewAllowance)));
    expect(doctorPermissions, isNot(contains(Permission.viewShoppingList)));
    expect(doctorPermissions, isNot(contains(Permission.manageFamily)));
  });
}
