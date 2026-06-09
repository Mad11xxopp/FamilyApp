// services/route-planner-service.js
// Family logistics route planning with Google Distance Matrix support and
// deterministic mock fallback for offline development/tests.

const GOOGLE_DISTANCE_MATRIX_URL = 'https://maps.googleapis.com/maps/api/distancematrix/json';
const GOOGLE_DIRECTIONS_URL = 'https://maps.googleapis.com/maps/api/directions/json';
const DEFAULT_SPEED_KPH = 32;

function normalizeTravelMode(value) {
  const normalized = String(value || 'driving').toLowerCase();
  if (['driving', 'walking', 'bicycling'].includes(normalized)) return normalized;
  return 'driving';
}

function normalizeCoordinate(value, fallbackLabel = 'Location') {
  if (!value) return null;
  const lat = Number(value.lat ?? value.latitude);
  const lng = Number(value.lng ?? value.longitude);
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) return null;
  return {
    lat,
    lng,
    label: String(value.label || value.address || fallbackLabel),
  };
}

function normalizeParent(parent, index = 0) {
  const location = normalizeCoordinate(parent.location, parent.name || `Parent ${index + 1}`);
  if (!location) return null;
  return {
    id: parent.id ?? `parent-${index + 1}`,
    name: String(parent.name || `Parent ${index + 1}`),
    role: String(parent.role || 'Parent'),
    location,
    availableFrom: parent.availableFrom || parent.available_from || null,
    availableUntil: parent.availableUntil || parent.available_until || null,
  };
}

function normalizeStop(stop, index = 0) {
  const location = normalizeCoordinate(stop.location, stop.label || `Stop ${index + 1}`);
  if (!location) return null;
  return {
    id: stop.id ?? `stop-${index + 1}`,
    childId: stop.childId ?? stop.child_id ?? null,
    childName: String(stop.childName || stop.child_name || ''),
    label: String(stop.label || stop.title || location.label || `Stop ${index + 1}`),
    location,
    deadline: stop.deadline || stop.pickupDeadline || stop.pickup_deadline || null,
    activityStartTime: stop.activityStartTime || stop.activity_start_time || null,
    serviceMinutes: clampNumber(stop.serviceMinutes ?? stop.service_minutes ?? 5, 0, 60),
  };
}

function clampNumber(value, min, max) {
  const parsed = Number(value);
  if (!Number.isFinite(parsed)) return min;
  return Math.max(min, Math.min(max, parsed));
}

function parseTime(value) {
  if (!value) return null;
  const ms = Date.parse(value);
  return Number.isFinite(ms) ? ms : null;
}

function latestAllowedTime(stop) {
  const deadline = parseTime(stop.deadline);
  const activity = parseTime(stop.activityStartTime);
  if (deadline && activity) return Math.min(deadline, activity);
  return deadline || activity || null;
}

function formatMapsPoint(location) {
  return `${location.lat},${location.lng}`;
}

function haversineMeters(a, b) {
  const toRad = (degrees) => (degrees * Math.PI) / 180;
  const radius = 6371000;
  const dLat = toRad(b.lat - a.lat);
  const dLng = toRad(b.lng - a.lng);
  const lat1 = toRad(a.lat);
  const lat2 = toRad(b.lat);
  const h =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLng / 2) ** 2;
  return 2 * radius * Math.asin(Math.sqrt(h));
}

function speedForMode(travelMode) {
  switch (travelMode) {
    case 'walking':
      return 5;
    case 'bicycling':
      return 15;
    default:
      return DEFAULT_SPEED_KPH;
  }
}

function buildMockMatrix(locations, travelMode = 'driving') {
  const speedKph = speedForMode(travelMode);
  return locations.map((origin) =>
    locations.map((destination) => {
      const distanceMeters = origin === destination ? 0 : haversineMeters(origin, destination) * 1.25;
      const durationSec = distanceMeters === 0
        ? 0
        : Math.max(180, Math.round((distanceMeters / 1000 / speedKph) * 3600));
      return {
        durationSec,
        distanceMeters: Math.round(distanceMeters),
        source: 'mock',
      };
    })
  );
}

async function fetchGoogleMatrix(locations, departureTime, travelMode = 'driving') {
  const key = process.env.GOOGLE_MAPS_API_KEY;
  if (!key) {
    throw new Error('GOOGLE_MAPS_API_KEY is missing');
  }
  if (typeof fetch !== 'function') {
    throw new Error('fetch is unavailable in this Node runtime');
  }

  const points = locations.map(formatMapsPoint).join('|');
  const departureSeconds = departureTime
    ? Math.max(Math.floor(Date.parse(departureTime) / 1000), Math.floor(Date.now() / 1000))
    : Math.floor(Date.now() / 1000);
  const url = new URL(GOOGLE_DISTANCE_MATRIX_URL);
  url.searchParams.set('origins', points);
  url.searchParams.set('destinations', points);
  url.searchParams.set('mode', travelMode);
  if (travelMode === 'driving') {
    url.searchParams.set('departure_time', String(departureSeconds));
  }
  url.searchParams.set('key', key);

  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`Google Distance Matrix failed with HTTP ${response.status}`);
  }

  const data = await response.json();
  if (data.status !== 'OK') {
    throw new Error(`Google Distance Matrix failed: ${data.status}`);
  }

  const matrix = data.rows.map((row) =>
    row.elements.map((element) => {
      if (element.status !== 'OK') {
        return {
          durationSec: Number.POSITIVE_INFINITY,
          distanceMeters: Number.POSITIVE_INFINITY,
          source: 'google',
        };
      }
      return {
        durationSec: element.duration_in_traffic?.value ?? element.duration.value,
        distanceMeters: element.distance?.value ?? 0,
        source: 'google',
      };
    })
  );

  return { matrix, source: 'google' };
}

function decodePolyline(encoded) {
  const points = [];
  let index = 0;
  let lat = 0;
  let lng = 0;

  while (index < encoded.length) {
    let result = 0;
    let shift = 0;
    let byte;
    do {
      byte = encoded.charCodeAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    const deltaLat = (result & 1) ? ~(result >> 1) : (result >> 1);
    lat += deltaLat;

    result = 0;
    shift = 0;
    do {
      byte = encoded.charCodeAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    const deltaLng = (result & 1) ? ~(result >> 1) : (result >> 1);
    lng += deltaLng;

    points.push({
      lat: lat / 1e5,
      lng: lng / 1e5,
      label: 'Route',
    });
  }

  return points;
}

async function fetchGoogleDirections({ points, travelMode }) {
  const key = process.env.GOOGLE_MAPS_API_KEY;
  if (points.length < 2) {
    return { polyline: points, source: 'mock' };
  }
  if (!key) {
    throw new Error('GOOGLE_MAPS_API_KEY is missing');
  }
  if (typeof fetch !== 'function') {
    throw new Error('fetch is unavailable in this Node runtime');
  }

  const url = new URL(GOOGLE_DIRECTIONS_URL);
  url.searchParams.set('origin', formatMapsPoint(points[0]));
  url.searchParams.set('destination', formatMapsPoint(points[points.length - 1]));
  url.searchParams.set('mode', travelMode);
  if (points.length > 2) {
    url.searchParams.set(
      'waypoints',
      points.slice(1, -1).map(formatMapsPoint).join('|')
    );
  }
  url.searchParams.set('key', key);

  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`Google Directions failed with HTTP ${response.status}`);
  }

  const data = await response.json();
  if (data.status !== 'OK' || !data.routes?.[0]?.overview_polyline?.points) {
    throw new Error(`Google Directions failed: ${data.status}`);
  }

  return {
    polyline: decodePolyline(data.routes[0].overview_polyline.points),
    source: 'google',
  };
}

function permutations(items) {
  if (items.length <= 1) return [items];
  const result = [];
  for (let i = 0; i < items.length; i++) {
    const head = items[i];
    const rest = [...items.slice(0, i), ...items.slice(i + 1)];
    for (const tail of permutations(rest)) {
      result.push([head, ...tail]);
    }
  }
  return result;
}

function nearestNeighborOrder(stops, matrix) {
  const remaining = stops.map((_, index) => index);
  const order = [];
  let cursor = 0;
  while (remaining.length > 0) {
    remaining.sort((a, b) => matrix[cursor][a + 1].durationSec - matrix[cursor][b + 1].durationSec);
    const next = remaining.shift();
    order.push(next);
    cursor = next + 1;
  }
  return order;
}

function candidateOrders(stops, matrix) {
  const indexes = stops.map((_, index) => index);
  if (indexes.length <= 6) return permutations(indexes);
  return [nearestNeighborOrder(stops, matrix)];
}

function simulateRoute({ parent, stops, matrix, order, departureTime }) {
  const now = Date.now();
  const requestedStart = parseTime(departureTime) || now;
  const availableFrom = parseTime(parent.availableFrom) || requestedStart;
  const startMs = Math.max(now, requestedStart, availableFrom);
  const warnings = [];
  const plannedStops = [];
  let cursor = 0;
  let currentMs = startMs;
  let totalDistanceMeters = 0;
  let lateCount = 0;

  for (const stopIndex of order) {
    const stop = stops[stopIndex];
    const leg = matrix[cursor][stopIndex + 1];
    currentMs += leg.durationSec * 1000;
    totalDistanceMeters += Number.isFinite(leg.distanceMeters) ? leg.distanceMeters : 0;

    const latest = latestAllowedTime(stop);
    const isLate = latest !== null && currentMs > latest;
    const lateMinutes = isLate ? Math.ceil((currentMs - latest) / 60000) : 0;
    const warning = isLate
      ? `${stop.label}: arrival is ${lateMinutes} min late.`
      : null;
    if (warning) {
      warnings.push(warning);
      lateCount++;
    }

    plannedStops.push({
      id: stop.id,
      childId: stop.childId,
      childName: stop.childName,
      label: stop.label,
      location: stop.location,
      eta: new Date(currentMs).toISOString(),
      deadline: stop.deadline,
      activityStartTime: stop.activityStartTime,
      travelMinutes: Math.round(leg.durationSec / 60),
      serviceMinutes: stop.serviceMinutes,
      isLate,
      warning,
    });

    currentMs += stop.serviceMinutes * 60000;
    cursor = stopIndex + 1;
  }

  const availableUntil = parseTime(parent.availableUntil);
  if (availableUntil && currentMs > availableUntil) {
    warnings.push(`${parent.name} is not available until the route is finished.`);
    lateCount++;
  }

  return {
    selectedParent: parent,
    routeOrder: plannedStops,
    totalDurationMinutes: Math.round((currentMs - startMs) / 60000),
    totalDistanceMeters: Math.round(totalDistanceMeters),
    startsAt: new Date(startMs).toISOString(),
    endsAt: new Date(currentMs).toISOString(),
    warnings,
    lateCount,
    canMakeIt: warnings.length === 0,
  };
}

function bestCandidate(candidates) {
  return candidates.sort((a, b) => {
    if (a.lateCount !== b.lateCount) return a.lateCount - b.lateCount;
    return a.totalDurationMinutes - b.totalDurationMinutes;
  })[0];
}

function emergencyCard(plan, familyId) {
  return {
    familyId,
    generatedAt: new Date().toISOString(),
    canMakeIt: plan.canMakeIt,
    parentName: plan.selectedParent.name,
    parentRole: plan.selectedParent.role,
    startLocation: plan.selectedParent.location,
    summary: plan.canMakeIt
      ? `Pickup route for ${plan.selectedParent.name}: ${plan.totalDurationMinutes} min.`
      : `Route has timing warnings for ${plan.selectedParent.name}.`,
    stops: plan.routeOrder.map((stop, index) => ({
      order: index + 1,
      childName: stop.childName,
      label: stop.label,
      address: stop.location.label,
      eta: stop.eta,
      deadline: stop.deadline,
      activityStartTime: stop.activityStartTime,
      warning: stop.warning,
    })),
    warnings: plan.warnings,
  };
}

async function createRoutePlan(input) {
  const travelMode = normalizeTravelMode(input.travelMode || input.travel_mode);
  const stops = (input.stops || [])
    .map(normalizeStop)
    .filter(Boolean);
  if (stops.length === 0) {
    const error = new Error('At least one stop with coordinates is required.');
    error.statusCode = 400;
    throw error;
  }

  const parentLocation = normalizeCoordinate(input.parentLocation, 'Parent location');
  let parents = (input.availableParents || [])
    .map(normalizeParent)
    .filter(Boolean);
  if (parents.length === 0 && parentLocation) {
    parents = [
      {
        id: input.parentId || 'selected-parent',
        name: input.parentName || 'Selected parent',
        role: 'Parent',
        location: parentLocation,
        availableFrom: input.availableFrom || null,
        availableUntil: input.availableUntil || null,
      },
    ];
  }
  if (parents.length === 0) {
    const error = new Error('At least one available parent with coordinates is required.');
    error.statusCode = 400;
    throw error;
  }

  const allCandidates = [];
  const parentEvaluations = [];
  let matrixSource = 'mock';
  const warnings = [];

  for (const parent of parents) {
    const locations = [parent.location, ...stops.map((stop) => stop.location)];
    let matrixResult;
    try {
      matrixResult = input.useMockMatrix
        ? { matrix: buildMockMatrix(locations, travelMode), source: 'mock' }
        : await fetchGoogleMatrix(locations, input.departureTime, travelMode);
    } catch (error) {
      warnings.push(`Maps API unavailable, using mock travel times: ${error.message}`);
      matrixResult = { matrix: buildMockMatrix(locations, travelMode), source: 'mock' };
    }
    matrixSource = matrixResult.source;

    const orders = candidateOrders(stops, matrixResult.matrix);
    const parentCandidates = [];
    for (const order of orders) {
      const candidate = simulateRoute({
        parent,
        stops,
        matrix: matrixResult.matrix,
        order,
        departureTime: input.departureTime,
      });
      parentCandidates.push(candidate);
      allCandidates.push(candidate);
    }
    const parentBest = bestCandidate(parentCandidates);
    parentEvaluations.push({
      parent,
      canMakeIt: parentBest.canMakeIt,
      totalDurationMinutes: parentBest.totalDurationMinutes,
      lateStopsCount: parentBest.lateCount,
      startsAt: parentBest.startsAt,
      endsAt: parentBest.endsAt,
      isFastest: false,
      warnings: parentBest.warnings,
    });
  }

  const best = bestCandidate(allCandidates);
  const routeCanMakeIt = best.canMakeIt;
  let routePolyline = [
    best.selectedParent.location,
    ...best.routeOrder.map((stop) => stop.location),
  ];
  let directionsSource = 'mock';
  if (!input.useMockMatrix) {
    try {
      const directions = await fetchGoogleDirections({
        points: routePolyline,
        travelMode,
      });
      routePolyline = directions.polyline;
      directionsSource = directions.source;
    } catch (error) {
      warnings.push(`Directions API unavailable, using straight map preview: ${error.message}`);
    }
  }
  best.warnings = [...warnings, ...best.warnings];
  best.canMakeIt = routeCanMakeIt;
  const fastest = parentEvaluations
    .filter((item) => item.canMakeIt)
    .reduce((current, item) => {
      if (!current) return item.totalDurationMinutes;
      return Math.min(current, item.totalDurationMinutes);
    }, null);
  for (const item of parentEvaluations) {
    item.isFastest = fastest !== null && item.canMakeIt && item.totalDurationMinutes === fastest;
  }

  return {
    canMakeIt: routeCanMakeIt,
    selectedParent: best.selectedParent,
    routeOrder: best.routeOrder,
    totalDurationMinutes: best.totalDurationMinutes,
    totalDistanceMeters: best.totalDistanceMeters,
    startsAt: best.startsAt,
    endsAt: best.endsAt,
    matrixSource,
    directionsSource,
    travelMode,
    routePolyline,
    algorithm: stops.length <= 6 ? 'brute_force' : 'nearest_neighbor',
    warnings: best.warnings,
    offlineEmergencyCard: emergencyCard(best, input.familyId),
    parentEvaluations,
  };
}

module.exports = {
  createRoutePlan,
  buildMockMatrix,
  haversineMeters,
};
