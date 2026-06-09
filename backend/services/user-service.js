// services/user-service.js
// User management with SQLite, family scope, and optional Firebase sync.

const bcrypt = require('bcryptjs');
const db = require('../database/db');
const firebaseService = require('./firebase-service');
const familyService = require('./family-service');
const auditService = require('./audit-service');

const VALID_ROLES = ['Parent', 'Child', 'Caregiver', 'Admin', 'Doctor'];

function normalizeRole(role) {
  return VALID_ROLES.includes(role) ? role : 'Parent';
}

function normalizeBirthYear(value) {
  const year = Number.parseInt(value, 10);
  const currentYear = new Date().getFullYear();
  if (!Number.isFinite(year) || year < 1900 || year > currentYear) return null;
  return year;
}

function normalizeProfile({ name, firstName, lastName, birthYear, phone } = {}) {
  const cleanFirstName = String(firstName || '').trim() || null;
  const cleanLastName = String(lastName || '').trim() || null;
  const cleanName =
    String(name || '').trim() ||
    [cleanFirstName, cleanLastName].filter(Boolean).join(' ').trim();

  return {
    name: cleanName,
    firstName: cleanFirstName,
    lastName: cleanLastName,
    birthYear: normalizeBirthYear(birthYear),
    phone: String(phone || '').trim() || null,
  };
}

async function createUser(
  email,
  password,
  name,
  role = 'Parent',
  familyCode,
  familyName,
  profile = {}
) {
  const normalizedProfile = normalizeProfile({ ...profile, name });

  if (!email || !password || !normalizedProfile.name) {
    throw new Error('Email, password, and name are required.');
  }
  if (password.length < 6) {
    throw new Error('Password must be at least 6 characters long.');
  }
  if (!email.includes('@')) {
    throw new Error('Invalid email format.');
  }

  const userRole = normalizeRole(role);
  const existing = db.prepare('SELECT id FROM users WHERE email = ?').get(email);
  if (existing) {
    throw new Error(`User with email ${email} already exists.`);
  }

  const family = familyService.resolveFamilyForSignup({ familyCode, familyName });
  const hashedPassword = bcrypt.hashSync(password, 10);
  const now = new Date().toISOString();

  const result = db.prepare(`
    INSERT INTO users (
      family_id, email, password, name, first_name, last_name, birth_year,
      phone, role, created_at, updated_at
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    family.id,
    email,
    hashedPassword,
    normalizedProfile.name,
    normalizedProfile.firstName,
    normalizedProfile.lastName,
    normalizedProfile.birthYear,
    normalizedProfile.phone,
    userRole,
    now,
    now
  );

  familyService.attachUserToFamily(result.lastInsertRowid, family.id, userRole);

  const createdUser = familyService.decorateUserWithFamily({
    id: result.lastInsertRowid,
    family_id: family.id,
    email,
    name: normalizedProfile.name,
    first_name: normalizedProfile.firstName,
    last_name: normalizedProfile.lastName,
    birth_year: normalizedProfile.birthYear,
    phone: normalizedProfile.phone,
    role: userRole,
    created_at: now,
  });

  auditService.logAction({
    familyId: family.id,
    actor: createdUser,
    action: 'user.created',
    entityType: 'user',
    entityId: createdUser.id,
    metadata: { role: userRole },
  });

  if (firebaseService.isFirebaseReady()) {
    try {
      await firebaseService.saveUserToFirestore(createdUser.id, {
        email,
        name: normalizedProfile.name,
        first_name: normalizedProfile.firstName,
        last_name: normalizedProfile.lastName,
        birth_year: normalizedProfile.birthYear,
        phone: normalizedProfile.phone,
        role: userRole,
        family_id: family.id,
        family_code: family.code,
      });
    } catch (firebaseError) {
      console.error(`Firebase sync failed, SQLite data preserved: ${firebaseError.message}`);
    }
  }

  return createdUser;
}

async function upsertFirebaseUser({
  firebaseUid,
  email,
  name,
  role = 'Parent',
  familyCode,
  familyName,
  firstName,
  lastName,
  birthYear,
  phone,
}) {
  const normalizedProfile = normalizeProfile({
    name,
    firstName,
    lastName,
    birthYear,
    phone,
  });

  if (!firebaseUid || !email || !normalizedProfile.name) {
    throw new Error('Firebase uid, email, and name are required.');
  }
  if (!email.includes('@')) {
    throw new Error('Invalid email format.');
  }

  const userRole = normalizeRole(role);
  const family = familyService.resolveFamilyForSignup({ familyCode, familyName });
  const now = new Date().toISOString();
  const existing = db.prepare(`
    SELECT *
    FROM users
    WHERE firebase_uid = ? OR lower(email) = lower(?)
    LIMIT 1
  `).get(firebaseUid, email);

  let userId;
  if (existing) {
    userId = existing.id;
    db.prepare(`
      UPDATE users
      SET family_id = ?,
          firebase_uid = ?,
          email = ?,
          name = ?,
          first_name = ?,
          last_name = ?,
          birth_year = ?,
          phone = ?,
          role = ?,
          updated_at = ?
      WHERE id = ?
    `).run(
      family.id,
      firebaseUid,
      email,
      normalizedProfile.name,
      normalizedProfile.firstName,
      normalizedProfile.lastName,
      normalizedProfile.birthYear,
      normalizedProfile.phone,
      userRole,
      now,
      userId
    );
  } else {
    const password = bcrypt.hashSync(`firebase:${firebaseUid}:${now}`, 10);
    const result = db.prepare(`
      INSERT INTO users (
        family_id, firebase_uid, email, password, name, first_name, last_name,
        birth_year, phone, role, created_at, updated_at
      )
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    `).run(
      family.id,
      firebaseUid,
      email,
      password,
      normalizedProfile.name,
      normalizedProfile.firstName,
      normalizedProfile.lastName,
      normalizedProfile.birthYear,
      normalizedProfile.phone,
      userRole,
      now,
      now
    );
    userId = result.lastInsertRowid;
  }

  familyService.attachUserToFamily(userId, family.id, userRole);

  const linkedUser = familyService.decorateUserWithFamily(
    db.prepare(`
      SELECT id, family_id, firebase_uid, email, name, first_name, last_name,
             birth_year, phone, role, created_at, updated_at
      FROM users
      WHERE id = ?
    `).get(userId)
  );

  auditService.logAction({
    familyId: family.id,
    actor: linkedUser,
    action: existing ? 'user.firebase_updated' : 'user.firebase_linked',
    entityType: 'user',
    entityId: linkedUser.id,
    metadata: { role: userRole },
  });

  if (firebaseService.isFirebaseReady()) {
    try {
      await firebaseService.saveUserToFirestore(linkedUser.id, {
        email,
        name: linkedUser.name,
        first_name: linkedUser.first_name,
        last_name: linkedUser.last_name,
        birth_year: linkedUser.birth_year,
        phone: linkedUser.phone,
        role: linkedUser.role,
        family_id: linkedUser.family_id,
        family_code: linkedUser.family_code,
      });
    } catch (firebaseError) {
      console.error(`Firebase sync failed, SQLite data preserved: ${firebaseError.message}`);
    }
  }

  return linkedUser;
}

async function deleteUser(userId) {
  const user = familyService.decorateUserWithFamily(
    db.prepare('SELECT id, family_id, email, name, role FROM users WHERE id = ?').get(userId)
  );

  db.prepare('DELETE FROM users WHERE id = ?').run(userId);

  if (user) {
    auditService.logAction({
      familyId: user.family_id,
      actor: user,
      action: 'user.deleted',
      entityType: 'user',
      entityId: userId,
    });
  }

  await firebaseService.deleteUserFromFirestore(userId);
}

async function updateUser(userId, updates) {
  const existing = db.prepare('SELECT * FROM users WHERE id = ?').get(userId);
  if (!existing) throw new Error('User not found.');

  const setClause = [];
  const values = [];

  if (updates.name) {
    setClause.push('name = ?');
    values.push(updates.name);
  }
  if (updates.firstName !== undefined || updates.first_name !== undefined) {
    setClause.push('first_name = ?');
    values.push(updates.firstName ?? updates.first_name ?? null);
  }
  if (updates.lastName !== undefined || updates.last_name !== undefined) {
    setClause.push('last_name = ?');
    values.push(updates.lastName ?? updates.last_name ?? null);
  }
  if (updates.birthYear !== undefined || updates.birth_year !== undefined) {
    setClause.push('birth_year = ?');
    values.push(normalizeBirthYear(updates.birthYear ?? updates.birth_year));
  }
  if (updates.phone !== undefined) {
    setClause.push('phone = ?');
    values.push(String(updates.phone || '').trim() || null);
  }
  if (updates.role && VALID_ROLES.includes(updates.role)) {
    setClause.push('role = ?');
    values.push(updates.role);
  }
  if (updates.family_id) {
    setClause.push('family_id = ?');
    values.push(updates.family_id);
  }

  if (setClause.length === 0) return familyService.decorateUserWithFamily(existing);

  setClause.push('updated_at = ?');
  values.push(new Date().toISOString(), userId);

  db.prepare(`UPDATE users SET ${setClause.join(', ')} WHERE id = ?`).run(...values);

  const updated = familyService.decorateUserWithFamily(
    db.prepare(`
      SELECT id, family_id, email, name, first_name, last_name, birth_year,
             phone, role, created_at, updated_at
      FROM users
      WHERE id = ?
    `).get(userId)
  );

  if (updates.role || updates.family_id) {
    familyService.attachUserToFamily(userId, updated.family_id, updated.role);
  }

  auditService.logAction({
    familyId: updated.family_id,
    actor: updated,
    action: 'user.updated',
    entityType: 'user',
    entityId: userId,
    metadata: updates,
  });

  await firebaseService.updateUserInFirestore(userId, updates);
  return updated;
}

module.exports = {
  createUser,
  upsertFirebaseUser,
  deleteUser,
  updateUser,
};
