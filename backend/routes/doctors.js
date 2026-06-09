const express = require('express');
const db = require('../database/db');
const { authenticate } = require('../middleware/auth');
const doctorService = require('../services/doctor-service');

const router = express.Router();

router.use(authenticate);

function send(handler) {
  return async (req, res) => {
    try {
      await handler(req, res);
    } catch (error) {
      res.status(error.statusCode || 500).json({
        error: error.message,
        doctorStatus: error.doctorStatus,
      });
    }
  };
}

function serializeAccess(row) {
  return {
    id: row.id,
    doctorId: row.doctor_id,
    childId: row.child_id,
    familyId: row.family_id,
    accessStatus: row.access_status,
    allowedCategories: doctorService.parseJsonArray(row.allowed_categories),
    expiresAt: row.expires_at,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    childName: row.child_name,
    firstName: row.first_name,
    lastName: row.last_name,
    birthYear: row.birth_year,
    familyName: row.family_name,
  };
}

function serializeDoctor(row) {
  return {
    id: row.id,
    email: row.email,
    fullName: row.full_name || row.name,
    clinicName: row.clinic_name,
    specialization: row.specialization,
    medicalLicenseNumber: row.medical_license_number,
    city: row.city,
    country: row.country,
    status: row.status || row.doctor_status,
  };
}

function requireParentFamilyUser(req, res) {
  if (!['Admin', 'Parent'].includes(req.user.role) || !req.user.family_id) {
    res.status(403).json({ error: 'Parent family scope is required.' });
    return false;
  }
  return true;
}

const VALID_HEALTH_TYPES = new Set([
  'allergy',
  'medication',
  'illness',
  'vaccination',
  'doctorNote',
  'note',
  'appointment',
]);

function asInt(value) {
  const parsed = Number.parseInt(value, 10);
  return Number.isFinite(parsed) ? parsed : null;
}

function normalizeHealthRecordType(value) {
  const raw = String(value || '').trim();
  if (raw === 'doctor_note' || raw === 'doctor_notes') return 'doctorNote';
  if (raw === 'diagnosis' || raw === 'diagnoses') return 'illness';
  return raw;
}

function categoryForHealthRecordType(type) {
  switch (type) {
    case 'allergy':
      return 'allergies';
    case 'medication':
      return 'medications';
    case 'vaccination':
      return 'vaccinations';
    case 'illness':
    case 'doctorNote':
    case 'note':
    case 'appointment':
      return 'doctor_notes';
    default:
      return undefined;
  }
}

function assertDoctorHealthAccess(req, childId, recordType) {
  if (req.user.role !== 'Doctor') {
    const error = new Error('Only doctors can use this endpoint.');
    error.statusCode = 403;
    throw error;
  }

  const childIdInt = asInt(childId);
  if (!childIdInt) {
    const error = new Error('Valid childId is required.');
    error.statusCode = 400;
    throw error;
  }

  return doctorService.assertDoctorChildAccess({
    doctor: req.user,
    childId: childIdInt,
    category: categoryForHealthRecordType(recordType),
  });
}

function serializeHealthRecord(row) {
  return {
    id: row.id,
    familyId: row.family_id,
    userId: row.user_id,
    childName: row.child_name,
    recordType: row.record_type,
    title: row.title,
    description: row.description,
    date: row.date,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

router.get('/directory', send((req, res) => {
  if (!requireParentFamilyUser(req, res)) return;
  res.json({
    doctors: doctorService.listDoctorAccounts().map(serializeDoctor),
  });
}));

router.get('/family-children', send((req, res) => {
  if (!requireParentFamilyUser(req, res)) return;
  const rows = db.prepare(`
    SELECT id, name, first_name, last_name, email
    FROM users
    WHERE family_id = ? AND role = 'Child'
    ORDER BY name
  `).all(req.user.family_id);
  res.json({ children: rows });
}));

router.get('/family-access', send((req, res) => {
  if (!requireParentFamilyUser(req, res)) return;
  res.json({
    requests: doctorService.accessRowsForFamily(req.user.family_id)
      .map((row) => ({
        ...serializeAccess(row),
        doctorName: row.doctor_name,
        specialization: row.specialization,
        clinicName: row.clinic_name,
        medicalLicenseNumber: row.medical_license_number,
      })),
  });
}));

router.post('/grant-child-access', send((req, res) => {
  if (!requireParentFamilyUser(req, res)) return;
  const access = doctorService.grantChildAccess({
    parent: req.user,
    body: req.body,
  });
  res.status(201).json({
    access: {
      ...serializeAccess(access),
      doctorName: access.doctor_name,
      specialization: access.specialization,
      clinicName: access.clinic_name,
      medicalLicenseNumber: access.medical_license_number,
    },
  });
}));

router.get('/me', send((req, res) => {
  if (req.user.role !== 'Doctor') {
    return res.status(403).json({ error: 'Doctor role is required.' });
  }

  const profile = doctorService.doctorForAdmin(req.user.id);
  if (!profile) {
    return res.status(404).json({ error: 'Doctor profile not found.' });
  }

  res.json({
    id: profile.user_id,
    email: profile.email,
    fullName: profile.full_name,
    phoneNumber: profile.phone_number,
    clinicName: profile.clinic_name,
    specialization: profile.specialization,
    medicalLicenseNumber: profile.medical_license_number,
    yearsOfExperience: profile.years_of_experience,
    city: profile.city,
    country: profile.country,
    status: profile.status,
    doctorStatus: profile.status,
    rejectionReason: profile.rejection_reason,
    documents: profile.documents.map((doc) => ({
      id: doc.id,
      documentType: doc.document_type,
      fileUrl: doc.file_url,
      status: doc.status,
      uploadedAt: doc.uploaded_at,
    })),
  });
}));

router.patch('/me', send((req, res) => {
  if (req.user.role !== 'Doctor') {
    return res.status(403).json({ error: 'Doctor role is required.' });
  }
  const updated = doctorService.updateDoctorProfile({
    doctorId: req.user.id,
    body: req.body,
  });
  res.json(updated);
}));

router.get('/dashboard', send((req, res) => {
  const profile = doctorService.assertApprovedDoctor(req.user);
  const assignedChildren = doctorService.approvedChildrenForDoctor(req.user.id)
    .map(serializeAccess);

  const childIds = assignedChildren.map((child) => child.childId);
  let recentNotes = [];
  let upcomingAppointments = [];
  let pendingFollowUps = [];

  if (childIds.length > 0) {
    const placeholders = childIds.map(() => '?').join(',');
    recentNotes = db.prepare(`
      SELECT n.*, child.name AS child_name
      FROM doctor_notes n
      JOIN users child ON child.id = n.child_id
      WHERE n.doctor_id = ? AND n.child_id IN (${placeholders})
      ORDER BY datetime(n.created_at) DESC
      LIMIT 20
    `).all(req.user.id, ...childIds);

    upcomingAppointments = db.prepare(`
      SELECT h.*, child.id AS child_id
      FROM health h
      JOIN users child ON lower(child.name) = lower(h.child_name)
      WHERE child.id IN (${placeholders})
        AND child.family_id = h.family_id
        AND h.record_type = 'appointment'
        AND (h.date IS NULL OR datetime(h.date) >= datetime('now'))
      ORDER BY datetime(h.date) ASC
      LIMIT 20
    `).all(...childIds);

    pendingFollowUps = db.prepare(`
      SELECT n.*, child.name AS child_name
      FROM doctor_notes n
      JOIN users child ON child.id = n.child_id
      WHERE n.doctor_id = ?
        AND n.follow_up_date IS NOT NULL
        AND datetime(n.follow_up_date) >= datetime('now')
      ORDER BY datetime(n.follow_up_date) ASC
      LIMIT 20
    `).all(req.user.id);
  }

  res.json({
    doctor: {
      id: profile.user_id,
      fullName: profile.full_name,
      status: profile.status,
      specialization: profile.specialization,
      clinicName: profile.clinic_name,
    },
    assignedChildren,
    upcomingAppointments,
    recentNotes,
    pendingFollowUps,
  });
}));

router.get('/children/:childId/medical-profile', send((req, res) => {
  const summary = doctorService.childMedicalSummary({
    user: req.user,
    childId: Number(req.params.childId),
  });
  res.json(summary);
}));

router.post('/children/:childId/health-records', send((req, res) => {
  const recordType = normalizeHealthRecordType(req.body.record_type || req.body.recordType);
  if (!VALID_HEALTH_TYPES.has(recordType)) {
    return res.status(400).json({
      error: `record_type must be one of: ${[...VALID_HEALTH_TYPES].join(', ')}`,
    });
  }
  if (!req.body.title) {
    return res.status(400).json({ error: 'title is required.' });
  }

  const { child } = assertDoctorHealthAccess(req, req.params.childId, recordType);
  const result = db.prepare(`
    INSERT INTO health (family_id, user_id, child_name, record_type, title, description, date)
    VALUES (?, ?, ?, ?, ?, ?, ?)
  `).run(
    child.family_id,
    req.user.id,
    child.name,
    recordType,
    req.body.title,
    req.body.description || null,
    req.body.date || null
  );

  const created = db.prepare('SELECT * FROM health WHERE id = ?').get(result.lastInsertRowid);
  res.status(201).json(serializeHealthRecord(created));
}));

router.put('/children/:childId/health-records/:recordId', send((req, res) => {
  const currentType = normalizeHealthRecordType(
    req.body.record_type || req.body.recordType
  );
  const requestedType = currentType || undefined;
  if (requestedType && !VALID_HEALTH_TYPES.has(requestedType)) {
    return res.status(400).json({
      error: `record_type must be one of: ${[...VALID_HEALTH_TYPES].join(', ')}`,
    });
  }

  const { child } = assertDoctorHealthAccess(
    req,
    req.params.childId,
    requestedType
  );
  const existing = db.prepare(`
    SELECT *
    FROM health
    WHERE id = ? AND family_id = ? AND lower(child_name) = lower(?)
  `).get(req.params.recordId, child.family_id, child.name);

  if (!existing) {
    return res.status(404).json({ error: 'Health record not found.' });
  }

  const recordType = requestedType || existing.record_type;
  assertDoctorHealthAccess(req, req.params.childId, recordType);
  db.prepare(`
    UPDATE health
    SET child_name = ?,
        record_type = ?,
        title = ?,
        description = ?,
        date = ?,
        updated_at = datetime('now')
    WHERE id = ? AND family_id = ?
  `).run(
    child.name,
    recordType,
    req.body.title ?? existing.title,
    req.body.description ?? existing.description,
    req.body.date ?? existing.date,
    existing.id,
    child.family_id
  );

  const updated = db.prepare('SELECT * FROM health WHERE id = ?').get(existing.id);
  res.json(serializeHealthRecord(updated));
}));

router.delete('/children/:childId/health-records/:recordId', send((req, res) => {
  const childId = Number(req.params.childId);
  const { child } = assertDoctorHealthAccess(req, childId);
  const existing = db.prepare(`
    SELECT *
    FROM health
    WHERE id = ? AND family_id = ? AND lower(child_name) = lower(?)
  `).get(req.params.recordId, child.family_id, child.name);

  if (!existing) {
    return res.status(404).json({ error: 'Health record not found.' });
  }

  assertDoctorHealthAccess(req, childId, existing.record_type);
  db.prepare('DELETE FROM health WHERE id = ? AND family_id = ?').run(
    existing.id,
    child.family_id
  );
  res.json({ message: 'Health record deleted.' });
}));

router.post('/request-child-access', send(async (req, res) => {
  const { access, child } = doctorService.requestChildAccess({
    doctor: req.user,
    body: req.body,
  });
  await doctorService.notifyParentsOfAccessRequest({
    access,
    doctor: req.user,
    child,
  });
  res.status(201).json({ access: serializeAccess(access) });
}));

module.exports = router;
