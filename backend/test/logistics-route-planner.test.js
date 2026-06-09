const assert = require('assert');
const routePlanner = require('../services/route-planner-service');

const now = Date.now();
const isoIn = (minutes) => new Date(now + minutes * 60000).toISOString();

async function successfulRoute() {
  const result = await routePlanner.createRoutePlan({
    useMockMatrix: true,
    departureTime: isoIn(1),
    availableParents: [
      {
        id: 'p1',
        name: 'Alex Parent',
        role: 'Parent',
        location: { lat: 43.2389, lng: 76.8897, label: 'Home' },
      },
    ],
    stops: [
      {
        id: 'school',
        childName: 'Mia',
        label: 'School pickup',
        location: { lat: 43.2402, lng: 76.9081, label: 'School' },
        deadline: isoIn(55),
      },
      {
        id: 'sports',
        childName: 'Leo',
        label: 'Football',
        location: { lat: 43.252, lng: 76.93, label: 'Football club' },
        deadline: isoIn(95),
      },
    ],
  });

  assert.strictEqual(result.canMakeIt, true);
  assert.strictEqual(result.routeOrder.length, 2);
  assert.strictEqual(result.selectedParent.name, 'Alex Parent');
  assert.ok(result.totalDurationMinutes > 0);
  assert.ok(result.offlineEmergencyCard.stops.length === 2);
}

async function latePickupWarning() {
  const result = await routePlanner.createRoutePlan({
    useMockMatrix: true,
    departureTime: isoIn(1),
    availableParents: [
      {
        id: 'p1',
        name: 'Alex Parent',
        role: 'Parent',
        location: { lat: 43.2389, lng: 76.8897, label: 'Home' },
      },
    ],
    stops: [
      {
        id: 'far-school',
        childName: 'Mia',
        label: 'Far school',
        location: { lat: 43.36, lng: 77.08, label: 'Far school' },
        deadline: isoIn(3),
      },
    ],
  });

  assert.strictEqual(result.canMakeIt, false);
  assert.ok(result.warnings.length > 0);
  assert.strictEqual(result.routeOrder[0].isLate, true);
}

async function multipleParentsChoosesFaster() {
  const result = await routePlanner.createRoutePlan({
    useMockMatrix: true,
    departureTime: isoIn(1),
    availableParents: [
      {
        id: 'p1',
        name: 'Far Parent',
        role: 'Parent',
        location: { lat: 43.1, lng: 76.7, label: 'Office far' },
      },
      {
        id: 'p2',
        name: 'Near Parent',
        role: 'Caregiver',
        location: { lat: 43.238, lng: 76.91, label: 'Office near' },
      },
    ],
    stops: [
      {
        id: 'school',
        childName: 'Mia',
        label: 'School pickup',
        location: { lat: 43.2402, lng: 76.9081, label: 'School' },
        deadline: isoIn(45),
      },
    ],
  });

  assert.strictEqual(result.selectedParent.name, 'Near Parent');
  assert.strictEqual(result.canMakeIt, true);
  assert.strictEqual(result.parentEvaluations.length, 2);
  assert.ok(
    result.parentEvaluations.some(
      (item) => item.parent.name === 'Near Parent' && item.isFastest,
    ),
  );
}

async function parentAvailabilityWarnings() {
  const result = await routePlanner.createRoutePlan({
    useMockMatrix: true,
    departureTime: isoIn(1),
    availableParents: [
      {
        id: 'p1',
        name: 'Parent A',
        role: 'Parent',
        location: { lat: 43.238, lng: 76.91, label: 'Office near' },
        availableFrom: isoIn(10),
      },
      {
        id: 'p2',
        name: 'Parent B',
        role: 'Parent',
        location: { lat: 43.238, lng: 76.91, label: 'Office near' },
        availableFrom: isoIn(80),
      },
    ],
    stops: [
      {
        id: 'school',
        childName: 'Mia',
        label: 'School pickup',
        location: { lat: 43.2402, lng: 76.9081, label: 'School' },
        deadline: isoIn(45),
      },
    ],
  });

  const parentA = result.parentEvaluations.find(
    (item) => item.parent.name === 'Parent A',
  );
  const parentB = result.parentEvaluations.find(
    (item) => item.parent.name === 'Parent B',
  );
  assert.ok(parentA.canMakeIt);
  assert.strictEqual(parentB.canMakeIt, false);
  assert.ok(parentB.warnings.length > 0);
  assert.strictEqual(result.selectedParent.name, 'Parent A');
}

async function offlineCachedCardShape() {
  const result = await routePlanner.createRoutePlan({
    useMockMatrix: true,
    departureTime: isoIn(1),
    familyId: 42,
    parentLocation: { lat: 43.2389, lng: 76.8897, label: 'Home' },
    parentName: 'Default Parent',
    stops: [
      {
        id: 'school',
        childName: 'Mia',
        label: 'School pickup',
        location: { lat: 43.2402, lng: 76.9081, label: 'School' },
        deadline: isoIn(55),
      },
    ],
  });

  assert.strictEqual(result.offlineEmergencyCard.familyId, 42);
  assert.strictEqual(result.offlineEmergencyCard.parentName, 'Default Parent');
  assert.strictEqual(result.offlineEmergencyCard.stops[0].order, 1);
}

(async () => {
  await successfulRoute();
  await latePickupWarning();
  await multipleParentsChoosesFaster();
  await parentAvailabilityWarnings();
  await offlineCachedCardShape();
  console.log('Logistics route planner tests passed.');
})();
