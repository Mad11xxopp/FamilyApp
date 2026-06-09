const bcrypt = require('bcryptjs');
const db = require('../database/db');
const firebaseService = require('./firebase-service');
const familyService = require('./family-service');
const auditService = require('./audit-service');
const notificationService = require('./notificationService');

const DOCTOR_STATUSES = new Set([
  'pending_verification',
  'approved',
  'rejected',
  'suspended',
]);

const ACCESS_STATUSES = new Set([
  'pending',
  'approved',
  'rejected',
  'revoked',
  'expired',
]);

const MEDICAL_CATEGORIES = new Set([
  'allergies',
  'medications',
  'vaccinations',
  'diagnoses',
  'appointments',
  'doctor_notes',
  'documents',
  'emergency_contacts',
  'observations',
  'treatment_plan',
]);

const REQUIRED_DOCUMENT_TYPES = [
  'medical_license',
  'employment_certificate',
  'id_passport',
  'diploma_certificate',
];

const DOCUMENT_ALIASES = {
  medicalLicense: 'medical_license',
  medical_license: 'medical_license',
  license: 'medical_license',
  employmentCertificate: 'employment_certificate',
  clinicCertificate: 'employment_certificate',
  employment_certificate: 'employment_certificate',
  idPassport: 'id_passport',
  id_passport: 'id_passport',
  passport: 'id_passport',
  diplomaCertificate: 'diploma_certificate',
  diploma_certificate: 'diploma_certificate',
  diploma: 'diploma_certificate',
};

function asInt(value) {
  const parsed = Number.parseInt(value, 10);
  return Number.isFinite(parsed) ? parsed : null;
}

function trim(value) {
  return String(value || '').trim();
}

function normalizeStatus(value, fallback = 'pending_verification') {
  const status = trim(value);
  return DOCTOR_STATUSES.has(status) ? status : fallback;
}

function normalizeDocumentType(type) {
  const raw = trim(type);
  return DOCUMENT_ALIASES[raw] || raw;
}

function normalizeDocuments(documents) {
  const rows = [];

  if (Array.isArray(documents)) {
    for (const item of documents) {
      if (!item) continue;
      const documentType = normalizeDocumentType(
        item.documentType || item.document_type || item.type
      );
      const fileUrl = trim(item.fileUrl || item.file_url || item.url || item.path);
      if (documentType && fileUrl) {
        rows.push({ documentType, fileUrl });
      }
    }
  } else if (documents && typeof documents === 'object') {
    for (const [key, value] of Object.entries(documents)) {
      const documentType = normalizeDocumentType(key);
      const fileUrl = trim(value);
      if (documentType && fileUrl) {
        rows.push({ documentType, fileUrl });
      }
    }
  }

  return rows;
}

function normalizeAllowedCategories(categories) {
  const source =
    typeof categories === 'string'
      ? categories.split(',')
      : Array.isArray(categories)
      ? categories
      : [];

  const normalized = source
    .map((item) => trim(item).toLowerCase())
    .map((item) => (item === 'doctornotes' ? 'doctor_notes' : item))
    .filter((item) => MEDICAL_CATEGORIES.has(item));

  return [...new Set(normalized)];
}

function parseJsonArray(value) {
  if (!value) return [];
  if (Array.isArray(value)) return value;
  try {
    const parsed = JSON.parse(value);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function doctorProfileByUserId(userId) {
  return db.prepare(`
    SELECT p.*, u.email, u.name, u.role, u.doctor_status, u.firebase_uid
    FROM doctor_profiles p
    JOIN users u ON u.id = p.user_id
    WHERE p.user_id = ?
  `).get(userId);
}

function doctorDocuments(userId) {
  return db.prepare(`
    SELECT id, doctor_id, document_type, file_url, status, uploaded_at
    FROM doctor_verification_documents
    WHERE doctor_id = ?
    ORDER BY uploaded_at DESC
  `).all(userId);
}

function doctorForAdmin(userId) {
  const profile = doctorProfileByUserId(userId);
  if (!profile) return null;
  return {
    ...profile,
    documents: doctorDocuments(userId),
  };
}

function assertRole(user, roles) {
  if (!user || !roles.includes(user.role)) {
    const error = new Error('Access denied. Insufficient permissions.');
    error.statusCode = 403;
    throw error;
  }
}

function assertApprovedDoctor(user) {
  assertRole(user, ['Doctor']);
  const profile = doctorProfileByUserId(user.id);
  if (!profile || profile.status !== 'approved') {
    const error = new Error('Doctor account is not approved yet.');
    error.statusCode = 403;
    error.doctorStatus = profile?.status || user.doctor_status || 'pending_verification';
    throw error;
  }
  return profile;
}

function childById(childId) {
  return db.prepare(`
    SELECT id, family_id, name, first_name, last_name, birth_year, email
    FROM users
    WHERE id = ? AND role = 'Child'
  `).get(childId);
}

function doctorAccessRow({ doctorId, childId, category }) {
  const row = db.prepare(`
    SELECT *
    FROM doctor_child_access
    WHERE doctor_id = ?
      AND child_id = ?
      AND access_status = 'approved'
    ORDER BY
      CASE WHEN expires_at IS NULL THEN 1 ELSE 0 END DESC,
      datetime(expires_at) DESC,
      id DESC
    LIMIT 1
  `).get(doctorId, childId);

  if (!row) return null;
  if (row.expires_at && new Date(row.expires_at).getTime() < Date.now()) {
    db.prepare(`
      UPDATE doctor_child_access
      SET access_status = 'expired', updated_at = datetime('now')
      WHERE id = ?
    `).run(row.id);
    return null;
  }

  if (category) {
    const allowed = parseJsonArray(row.allowed_categories);
    if (!allowed.includes(category)) return null;
  }

  return row;
}

function canDoctorAccessChild({ doctorId, childId, category }) {
  return Boolean(doctorAccessRow({ doctorId, childId, category }));
}

function assertDoctorChildAccess({ doctor, childId, category }) {
  const profile = assertApprovedDoctor(doctor);
  const child = childById(childId);
  if (!child) {
    const error = new Error('Child not found.');
    error.statusCode = 404;
    throw error;
  }
  const access = doctorAccessRow({ doctorId: doctor.id, childId, category });
  if (!access) {
    const error = new Error('Doctor access to this child is not approved.');
    error.statusCode = 403;
    throw error;
  }
  return { profile, child, access };
}

function parentCanAccessChild({ parent, childId }) {
  if (!parent || !['Admin', 'Parent'].includes(parent.role) || !parent.family_id) {
    return null;
  }
  const child = childById(childId);
  if (!child || child.family_id !== parent.family_id) return null;
  return child;
}

function childNameFromBody(body) {
  const direct = trim(body.childName || body.child_name);
  if (direct) return direct;
  return [
    trim(body.childFirstName || body.child_first_name),
    trim(body.childLastName || body.child_last_name),
  ].filter(Boolean).join(' ').trim();
}

function findChildInFamilyByName({ familyId, childName }) {
  if (!familyId || !childName) return null;
  return db.prepare(`
    SELECT id, family_id, name, first_name, last_name, birth_year, email
    FROM users
    WHERE family_id = ?
      AND role = 'Child'
      AND lower(name) = lower(?)
    ORDER BY id DESC
    LIMIT 1
  `).get(familyId, childName);
}

function uniqueLocalChildEmail(familyId) {
  for (let i = 0; i < 20; i++) {
    const suffix = `${Date.now().toString(36)}${i ? `-${i}` : ''}`;
    const email = `child-${familyId}-${suffix}@local.familyhub`;
    const existing = db.prepare(
      'SELECT id FROM users WHERE lower(email) = lower(?)'
    ).get(email);
    if (!existing) return email;
  }

  const error = new Error('Could not create local child account.');
  error.statusCode = 500;
  throw error;
}

function createPlaceholderChildForFamily({ parent, body, childName }) {
  const now = new Date().toISOString();
  const email = uniqueLocalChildEmail(parent.family_id);
  const firstName = trim(body.childFirstName || body.child_first_name) || null;
  const lastName = trim(body.childLastName || body.child_last_name) || null;
  const birthYear = asInt(body.childBirthYear || body.child_birth_year);
  const password = bcrypt.hashSync(
    `local-child:${parent.family_id}:${childName}:${now}`,
    10
  );

  const result = db.prepare(`
    INSERT INTO users (
      family_id, email, password, name, first_name, last_name, birth_year,
      role, created_at, updated_at
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, 'Child', ?, ?)
  `).run(
    parent.family_id,
    email,
    password,
    childName,
    firstName,
    lastName,
    birthYear,
    now,
    now
  );

  familyService.attachUserToFamily(result.lastInsertRowid, parent.family_id, 'Child');
  return childById(result.lastInsertRowid);
}

function resolveChildForParent({ parent, body }) {
  const childId = asInt(body.childId || body.child_id);
  const child = parentCanAccessChild({ parent, childId });
  if (child) return child;

  const childName = childNameFromBody(body);
  if (childName) {
    const existing = findChildInFamilyByName({
      familyId: parent.family_id,
      childName,
    });
    if (existing) return existing;
    return createPlaceholderChildForFamily({ parent, body, childName });
  }

  const error = new Error('Child is outside this family.');
  error.statusCode = 403;
  throw error;
}

function parentIdsForFamily(familyId) {
  return db.prepare(`
    SELECT id
    FROM users
    WHERE family_id = ? AND role IN ('Parent', 'Admin')
  `).all(familyId).map((row) => row.id);
}

function isRequiredDocumentSet(documents) {
  const seen = new Set(documents.map((doc) => doc.documentType));
  return REQUIRED_DOCUMENT_TYPES.every((type) => seen.has(type));
}

async function verifyFirebaseFromHeader(authorizationHeader) {
  if (!authorizationHeader || !authorizationHeader.startsWith('Bearer ')) {
    return null;
  }
  if (!firebaseService.isFirebaseReady()) return null;
  return firebaseService.verifyIdToken(authorizationHeader.split(' ')[1]);
}

async function registerDoctor({ body, firebaseUser = null }) {
  const fullName = trim(body.fullName || body.full_name || body.name);
  const email = trim(firebaseUser?.email || body.email).toLowerCase();
  const password = trim(body.password);
  const phoneNumber = trim(body.phoneNumber || body.phone_number || body.phone);
  const clinicName = trim(body.clinicName || body.clinic_name);
  const specialization = trim(body.specialization);
  const medicalLicenseNumber = trim(
    body.medicalLicenseNumber || body.medical_license_number
  );
  const yearsOfExperience = Math.max(0, asInt(body.yearsOfExperience || body.years_of_experience) || 0);
  const city = trim(body.city);
  const country = trim(body.country);
  const documents = normalizeDocuments(body.documents);

  if (!fullName || !email || !password || !phoneNumber || !clinicName || !specialization || !medicalLicenseNumber || !city || !country) {
    const error = new Error('Doctor profile fields are required.');
    error.statusCode = 400;
    throw error;
  }
  if (!email.includes('@')) {
    const error = new Error('Invalid email format.');
    error.statusCode = 400;
    throw error;
  }
  if (password.length < 6) {
    const error = new Error('Password must be at least 6 characters long.');
    error.statusCode = 400;
    throw error;
  }
  if (!isRequiredDocumentSet(documents)) {
    const error = new Error(
      `Missing doctor verification documents: ${REQUIRED_DOCUMENT_TYPES.join(', ')}.`
    );
    error.statusCode = 400;
    throw error;
  }

  const existingUser = db.prepare(
    'SELECT id FROM users WHERE lower(email) = lower(?)'
  ).get(email);
  if (existingUser) {
    const error = new Error(`User with email ${email} already exists.`);
    error.statusCode = 409;
    throw error;
  }

  const existingLicense = db.prepare(`
    SELECT user_id FROM doctor_profiles
    WHERE lower(medical_license_number) = lower(?)
  `).get(medicalLicenseNumber);
  if (existingLicense) {
    const error = new Error('Medical license number is already registered.');
    error.statusCode = 409;
    throw error;
  }

  const now = new Date().toISOString();
  const hashedPassword = bcrypt.hashSync(password, 10);

  const createDoctor = db.transaction(() => {
    const result = db.prepare(`
      INSERT INTO users (
        family_id, firebase_uid, email, password, name, first_name, last_name,
        phone, role, doctor_status, created_at, updated_at
      )
      VALUES (NULL, ?, ?, ?, ?, ?, ?, ?, 'Doctor', 'pending_verification', ?, ?)
    `).run(
      firebaseUser?.uid || body.firebaseUid || body.firebase_uid || null,
      email,
      hashedPassword,
      fullName,
      trim(body.firstName || body.first_name) || null,
      trim(body.lastName || body.last_name) || null,
      phoneNumber,
      now,
      now
    );

    const doctorId = result.lastInsertRowid;
    db.prepare(`
      INSERT INTO doctor_profiles (
        user_id, full_name, phone_number, clinic_name, specialization,
        medical_license_number, years_of_experience, city, country, status,
        created_at, updated_at
      )
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending_verification', ?, ?)
    `).run(
      doctorId,
      fullName,
      phoneNumber,
      clinicName,
      specialization,
      medicalLicenseNumber,
      yearsOfExperience,
      city,
      country,
      now,
      now
    );

    const insertDoc = db.prepare(`
      INSERT INTO doctor_verification_documents (doctor_id, document_type, file_url)
      VALUES (?, ?, ?)
    `);
    for (const document of documents) {
      insertDoc.run(doctorId, document.documentType, document.fileUrl);
    }

    db.prepare(`
      INSERT INTO doctor_verification_logs (doctor_id, action, metadata)
      VALUES (?, 'submitted', ?)
    `).run(doctorId, JSON.stringify({ documentTypes: documents.map((doc) => doc.documentType) }));

    return doctorForAdmin(doctorId);
  });

  return createDoctor();
}

function updateDoctorProfile({ doctorId, body }) {
  const existing = doctorProfileByUserId(doctorId);
  if (!existing) {
    const error = new Error('Doctor profile not found.');
    error.statusCode = 404;
    throw error;
  }

  db.prepare(`
    UPDATE doctor_profiles
    SET full_name = ?,
        phone_number = ?,
        clinic_name = ?,
        specialization = ?,
        years_of_experience = ?,
        city = ?,
        country = ?,
        updated_at = datetime('now')
    WHERE user_id = ?
  `).run(
    trim(body.fullName || body.full_name) || existing.full_name,
    trim(body.phoneNumber || body.phone_number || body.phone) || existing.phone_number,
    trim(body.clinicName || body.clinic_name) || existing.clinic_name,
    trim(body.specialization) || existing.specialization,
    asInt(body.yearsOfExperience || body.years_of_experience) ?? existing.years_of_experience,
    trim(body.city) || existing.city,
    trim(body.country) || existing.country,
    doctorId
  );

  db.prepare(`
    UPDATE users
    SET name = ?, phone = ?, updated_at = datetime('now')
    WHERE id = ?
  `).run(
    trim(body.fullName || body.full_name) || existing.full_name,
    trim(body.phoneNumber || body.phone_number || body.phone) || existing.phone_number,
    doctorId
  );

  return doctorForAdmin(doctorId);
}

function approveDoctor({ doctorId, admin = null }) {
  const id = asInt(doctorId);
  const profile = doctorProfileByUserId(id);
  if (!profile) {
    const error = new Error('Doctor not found.');
    error.statusCode = 404;
    throw error;
  }

  db.prepare(`
    UPDATE users
    SET doctor_status = 'approved', updated_at = datetime('now')
    WHERE id = ? AND role = 'Doctor'
  `).run(id);
  db.prepare(`
    UPDATE doctor_profiles
    SET status = 'approved', rejection_reason = NULL, updated_at = datetime('now')
    WHERE user_id = ?
  `).run(id);
  db.prepare(`
    INSERT INTO doctor_verification_logs (doctor_id, admin_id, action)
    VALUES (?, ?, 'approved')
  `).run(id, admin?.id || null);

  return doctorForAdmin(id);
}

function rejectDoctor({ doctorId, admin = null, reason = 'Rejected by admin.' }) {
  const id = asInt(doctorId);
  const profile = doctorProfileByUserId(id);
  if (!profile) {
    const error = new Error('Doctor not found.');
    error.statusCode = 404;
    throw error;
  }

  db.prepare(`
    UPDATE users
    SET doctor_status = 'rejected', updated_at = datetime('now')
    WHERE id = ? AND role = 'Doctor'
  `).run(id);
  db.prepare(`
    UPDATE doctor_profiles
    SET status = 'rejected', rejection_reason = ?, updated_at = datetime('now')
    WHERE user_id = ?
  `).run(trim(reason) || 'Rejected by admin.', id);
  db.prepare(`
    INSERT INTO doctor_verification_logs (doctor_id, admin_id, action, reason)
    VALUES (?, ?, 'rejected', ?)
  `).run(id, admin?.id || null, trim(reason) || null);

  return doctorForAdmin(id);
}

function requestMoreInfo({ doctorId, admin = null, reason = 'More information requested.' }) {
  const id = asInt(doctorId);
  const profile = doctorProfileByUserId(id);
  if (!profile) {
    const error = new Error('Doctor not found.');
    error.statusCode = 404;
    throw error;
  }

  db.prepare(`
    INSERT INTO doctor_verification_logs (doctor_id, admin_id, action, reason)
    VALUES (?, ?, 'more_info_requested', ?)
  `).run(id, admin?.id || null, trim(reason) || null);

  return doctorForAdmin(id);
}

async function notifyParentsOfAccessRequest({ access, doctor, child }) {
  const recipients = parentIdsForFamily(child.family_id);
  if (recipients.length === 0) return;

  await notificationService.createAndSendNotification({
    familyId: child.family_id,
    recipientUserIds: recipients,
    createdBy: doctor.id,
    title: 'Doctor access request',
    body: `${doctor.name} requested access to ${child.name}'s medical profile.`,
    category: 'medical',
    sourceModule: 'doctor_access',
    sourceId: access.id,
    payload: {
      accessId: String(access.id),
      doctorId: String(doctor.id),
      childId: String(child.id),
    },
  });
}

function requestChildAccess({ doctor, body }) {
  const { profile } = { profile: assertApprovedDoctor(doctor) };
  const childId = asInt(body.childId || body.child_id);
  const child = childById(childId);
  if (!child) {
    const error = new Error('Child not found.');
    error.statusCode = 404;
    throw error;
  }

  const familyId = asInt(body.familyId || body.family_id) || child.family_id;
  if (familyId !== child.family_id) {
    const error = new Error('Child does not belong to the requested family.');
    error.statusCode = 403;
    throw error;
  }

  const allowedCategories = normalizeAllowedCategories(body.allowedCategories || body.allowed_categories);
  const expiresAt = trim(body.expiresAt || body.expires_at) || null;
  const existing = db.prepare(`
    SELECT *
    FROM doctor_child_access
    WHERE doctor_id = ?
      AND child_id = ?
      AND access_status IN ('pending', 'approved')
    ORDER BY id DESC
    LIMIT 1
  `).get(doctor.id, child.id);

  let access;
  if (existing) {
    db.prepare(`
      UPDATE doctor_child_access
      SET family_id = ?,
          allowed_categories = ?,
          expires_at = ?,
          access_status = CASE WHEN access_status = 'approved' THEN 'approved' ELSE 'pending' END,
          updated_at = datetime('now')
      WHERE id = ?
    `).run(
      familyId,
      JSON.stringify(allowedCategories),
      expiresAt,
      existing.id
    );
    access = db.prepare('SELECT * FROM doctor_child_access WHERE id = ?').get(existing.id);
  } else {
    const result = db.prepare(`
      INSERT INTO doctor_child_access (
        doctor_id, child_id, family_id, access_status, allowed_categories, expires_at
      )
      VALUES (?, ?, ?, 'pending', ?, ?)
    `).run(
      doctor.id,
      child.id,
      familyId,
      JSON.stringify(allowedCategories),
      expiresAt
    );
    access = db.prepare('SELECT * FROM doctor_child_access WHERE id = ?').get(result.lastInsertRowid);
  }

  auditService.logAction({
    familyId,
    actor: doctor,
    action: 'doctor_access.requested',
    entityType: 'doctor_child_access',
    entityId: access.id,
    metadata: { doctorId: doctor.id, childId: child.id, categories: allowedCategories },
  });

  return { access, profile, child };
}

function approveChildAccess({ parent, body }) {
  assertRole(parent, ['Admin', 'Parent']);
  const accessId = asInt(body.accessId || body.access_id);
  const access = db.prepare('SELECT * FROM doctor_child_access WHERE id = ?').get(accessId);
  if (!access || access.family_id !== parent.family_id) {
    const error = new Error('Doctor access request not found.');
    error.statusCode = 404;
    throw error;
  }

  const child = parentCanAccessChild({ parent, childId: access.child_id });
  if (!child) {
    const error = new Error('Child is outside this family.');
    error.statusCode = 403;
    throw error;
  }

  const allowedCategories =
    normalizeAllowedCategories(body.allowedCategories || body.allowed_categories).length > 0
      ? normalizeAllowedCategories(body.allowedCategories || body.allowed_categories)
      : parseJsonArray(access.allowed_categories);
  const expiresAt = trim(body.expiresAt || body.expires_at) || access.expires_at || null;

  db.prepare(`
    UPDATE doctor_child_access
    SET access_status = 'approved',
        approved_by_parent_id = ?,
        allowed_categories = ?,
        expires_at = ?,
        updated_at = datetime('now')
    WHERE id = ?
  `).run(parent.id, JSON.stringify(allowedCategories), expiresAt, access.id);

  auditService.logAction({
    familyId: parent.family_id,
    actor: parent,
    action: 'doctor_access.approved',
    entityType: 'doctor_child_access',
    entityId: access.id,
    metadata: { doctorId: access.doctor_id, childId: access.child_id, categories: allowedCategories },
  });

  return db.prepare('SELECT * FROM doctor_child_access WHERE id = ?').get(access.id);
}

function rejectChildAccess({ parent, body }) {
  assertRole(parent, ['Admin', 'Parent']);
  const accessId = asInt(body.accessId || body.access_id);
  const access = db.prepare('SELECT * FROM doctor_child_access WHERE id = ?').get(accessId);
  if (!access || access.family_id !== parent.family_id) {
    const error = new Error('Doctor access request not found.');
    error.statusCode = 404;
    throw error;
  }

  db.prepare(`
    UPDATE doctor_child_access
    SET access_status = 'rejected', updated_at = datetime('now')
    WHERE id = ?
  `).run(access.id);

  auditService.logAction({
    familyId: parent.family_id,
    actor: parent,
    action: 'doctor_access.rejected',
    entityType: 'doctor_child_access',
    entityId: access.id,
  });

  return db.prepare('SELECT * FROM doctor_child_access WHERE id = ?').get(access.id);
}

function revokeChildAccess({ parent, accessId }) {
  assertRole(parent, ['Admin', 'Parent']);
  const access = db.prepare('SELECT * FROM doctor_child_access WHERE id = ?').get(accessId);
  if (!access || access.family_id !== parent.family_id) {
    const error = new Error('Doctor access not found.');
    error.statusCode = 404;
    throw error;
  }

  db.prepare(`
    UPDATE doctor_child_access
    SET access_status = 'revoked', updated_at = datetime('now')
    WHERE id = ?
  `).run(access.id);

  auditService.logAction({
    familyId: parent.family_id,
    actor: parent,
    action: 'doctor_access.revoked',
    entityType: 'doctor_child_access',
    entityId: access.id,
  });

  return true;
}

function approvedChildrenForDoctor(doctorId) {
  return db.prepare(`
    SELECT
      a.*,
      u.name AS child_name,
      u.first_name,
      u.last_name,
      u.birth_year,
      u.email,
      f.name AS family_name
    FROM doctor_child_access a
    JOIN users u ON u.id = a.child_id
    LEFT JOIN families f ON f.id = a.family_id
    WHERE a.doctor_id = ?
      AND a.access_status = 'approved'
      AND (a.expires_at IS NULL OR datetime(a.expires_at) > datetime('now'))
    ORDER BY u.name
  `).all(doctorId);
}

function pendingAccessForFamily(familyId) {
  return db.prepare(`
    SELECT
      a.*,
      child.name AS child_name,
      doctor.name AS doctor_name,
      p.specialization,
      p.clinic_name,
      p.medical_license_number,
      f.name AS family_name
    FROM doctor_child_access a
    JOIN users child ON child.id = a.child_id
    JOIN users doctor ON doctor.id = a.doctor_id
    LEFT JOIN doctor_profiles p ON p.user_id = a.doctor_id
    LEFT JOIN families f ON f.id = a.family_id
    WHERE a.family_id = ?
      AND a.access_status = 'pending'
    ORDER BY a.created_at DESC
  `).all(familyId);
}

function accessRowsForFamily(familyId) {
  return db.prepare(`
    SELECT
      a.*,
      child.name AS child_name,
      doctor.name AS doctor_name,
      p.specialization,
      p.clinic_name,
      p.medical_license_number,
      f.name AS family_name
    FROM doctor_child_access a
    JOIN users child ON child.id = a.child_id
    JOIN users doctor ON doctor.id = a.doctor_id
    LEFT JOIN doctor_profiles p ON p.user_id = a.doctor_id
    LEFT JOIN families f ON f.id = a.family_id
    WHERE a.family_id = ?
    ORDER BY
      CASE a.access_status
        WHEN 'pending' THEN 0
        WHEN 'approved' THEN 1
        ELSE 2
      END,
      datetime(a.updated_at) DESC,
      datetime(a.created_at) DESC
  `).all(familyId);
}

function findApprovedDoctor({ email, license }) {
  const doctorEmail = trim(email).toLowerCase();
  const doctorLicense = trim(license);
  if (!doctorEmail && !doctorLicense) {
    const error = new Error('Doctor email or license number is required.');
    error.statusCode = 400;
    throw error;
  }

  const doctor = db.prepare(`
    SELECT u.id, u.email, u.name, u.role, u.doctor_status, p.*
    FROM users u
    JOIN doctor_profiles p ON p.user_id = u.id
    WHERE u.role = 'Doctor'
      AND p.status = 'approved'
      AND (
        (? != '' AND lower(u.email) = lower(?))
        OR (? != '' AND lower(p.medical_license_number) = lower(?))
      )
    LIMIT 1
  `).get(doctorEmail, doctorEmail, doctorLicense, doctorLicense);

  if (!doctor) {
    const error = new Error('Approved doctor was not found by email or license number.');
    error.statusCode = 404;
    throw error;
  }

  return doctor;
}

function listDoctorAccounts() {
  return db.prepare(`
    SELECT
      u.id,
      u.email,
      u.name,
      u.doctor_status,
      p.full_name,
      p.clinic_name,
      p.specialization,
      p.medical_license_number,
      p.city,
      p.country,
      p.status
    FROM users u
    JOIN doctor_profiles p ON p.user_id = u.id
    WHERE u.role = 'Doctor'
    ORDER BY
      CASE p.status
        WHEN 'approved' THEN 0
        WHEN 'pending_verification' THEN 1
        ELSE 2
      END,
      lower(p.full_name)
  `).all();
}

function grantChildAccess({ parent, body }) {
  assertRole(parent, ['Admin', 'Parent']);
  const child = resolveChildForParent({ parent, body });

  const doctor = findApprovedDoctor({
    email: body.doctorEmail || body.doctor_email || body.email,
    license: body.medicalLicenseNumber || body.medical_license_number || body.license,
  });
  const allowedCategories = normalizeAllowedCategories(
    body.allowedCategories || body.allowed_categories
  );
  const categories =
    allowedCategories.length > 0
      ? allowedCategories
      : [
          'allergies',
          'medications',
          'vaccinations',
          'doctor_notes',
          'documents',
          'emergency_contacts',
        ];
  const expiresAt = trim(body.expiresAt || body.expires_at) || null;

  const existing = db.prepare(`
    SELECT *
    FROM doctor_child_access
    WHERE doctor_id = ?
      AND child_id = ?
      AND family_id = ?
      AND access_status IN ('pending', 'approved')
    ORDER BY id DESC
    LIMIT 1
  `).get(doctor.user_id, child.id, parent.family_id);

  let accessId;
  if (existing) {
    db.prepare(`
      UPDATE doctor_child_access
      SET access_status = 'approved',
          approved_by_parent_id = ?,
          allowed_categories = ?,
          expires_at = ?,
          updated_at = datetime('now')
      WHERE id = ?
    `).run(parent.id, JSON.stringify(categories), expiresAt, existing.id);
    accessId = existing.id;
  } else {
    const result = db.prepare(`
      INSERT INTO doctor_child_access (
        doctor_id, child_id, family_id, approved_by_parent_id,
        access_status, allowed_categories, expires_at
      )
      VALUES (?, ?, ?, ?, 'approved', ?, ?)
    `).run(
      doctor.user_id,
      child.id,
      parent.family_id,
      parent.id,
      JSON.stringify(categories),
      expiresAt
    );
    accessId = result.lastInsertRowid;
  }

  auditService.logAction({
    familyId: parent.family_id,
    actor: parent,
    action: 'doctor_access.granted',
    entityType: 'doctor_child_access',
    entityId: accessId,
    metadata: {
      doctorId: doctor.user_id,
      childId: child.id,
      categories,
      expiresAt,
    },
  });

  return db.prepare(`
    SELECT
      a.*,
      child.name AS child_name,
      doctor_user.name AS doctor_name,
      p.specialization,
      p.clinic_name,
      p.medical_license_number,
      f.name AS family_name
    FROM doctor_child_access a
    JOIN users child ON child.id = a.child_id
    JOIN users doctor_user ON doctor_user.id = a.doctor_id
    LEFT JOIN doctor_profiles p ON p.user_id = a.doctor_id
    LEFT JOIN families f ON f.id = a.family_id
    WHERE a.id = ?
  `).get(accessId);
}

function childMedicalSummary({ user, childId }) {
  let child;
  let familyId;
  if (user.role === 'Doctor') {
    const result = assertDoctorChildAccess({ doctor: user, childId, category: undefined });
    child = result.child;
    familyId = child.family_id;
  } else {
    child = parentCanAccessChild({ parent: user, childId });
    if (!child) {
      const error = new Error('Child not found.');
      error.statusCode = 404;
      throw error;
    }
    familyId = user.family_id;
  }

  const healthRows = db.prepare(`
    SELECT *
    FROM health
    WHERE family_id = ? AND lower(child_name) = lower(?)
    ORDER BY date DESC, created_at DESC
  `).all(familyId, child.name);

  const notes = db.prepare(`
    SELECT n.*, u.name AS doctor_name
    FROM doctor_notes n
    JOIN users u ON u.id = n.doctor_id
    WHERE n.family_id = ? AND n.child_id = ?
    ORDER BY datetime(n.created_at) DESC
    LIMIT 20
  `).all(familyId, child.id);

  const files = db.prepare(`
    SELECT *
    FROM medical_files
    WHERE family_id = ? AND child_id = ?
    ORDER BY datetime(created_at) DESC
    LIMIT 20
  `).all(familyId, child.id);

  auditService.logAction({
    familyId,
    actor: user,
    action: 'medical_profile.viewed',
    entityType: 'child',
    entityId: child.id,
    metadata: { role: user.role },
  });

  return {
    child,
    allergies: healthRows.filter((row) => row.record_type === 'allergy'),
    medications: healthRows.filter((row) => row.record_type === 'medication'),
    vaccinations: healthRows.filter((row) => row.record_type === 'vaccination'),
    diagnoses: healthRows.filter((row) => row.record_type === 'illness'),
    appointments: healthRows.filter((row) => row.record_type === 'appointment'),
    doctorNotes: notes,
    medicalFiles: files,
  };
}

module.exports = {
  MEDICAL_CATEGORIES,
  REQUIRED_DOCUMENT_TYPES,
  ACCESS_STATUSES,
  normalizeStatus,
  normalizeDocuments,
  normalizeAllowedCategories,
  parseJsonArray,
  verifyFirebaseFromHeader,
  registerDoctor,
  updateDoctorProfile,
  approveDoctor,
  rejectDoctor,
  requestMoreInfo,
  doctorProfileByUserId,
  doctorDocuments,
  doctorForAdmin,
  assertApprovedDoctor,
  assertDoctorChildAccess,
  parentCanAccessChild,
  canDoctorAccessChild,
  childById,
  parentIdsForFamily,
  requestChildAccess,
  notifyParentsOfAccessRequest,
  approveChildAccess,
  rejectChildAccess,
  revokeChildAccess,
  accessRowsForFamily,
  findApprovedDoctor,
  listDoctorAccounts,
  grantChildAccess,
  approvedChildrenForDoctor,
  pendingAccessForFamily,
  childMedicalSummary,
};
