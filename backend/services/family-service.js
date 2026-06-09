// services/family-service.js
// Family scoping helpers used by auth and route modules.

const crypto = require('crypto');
const db = require('../database/db');

function normalizeFamilyCode(value) {
  return String(value || '')
    .trim()
    .toUpperCase()
    .replace(/[^A-Z0-9-]/g, '')
    .slice(0, 32);
}

function generateFamilyCode() {
  return `FAM-${crypto.randomBytes(3).toString('hex').toUpperCase()}`;
}

function getFamilyById(id) {
  return db.prepare('SELECT * FROM families WHERE id = ?').get(id);
}

function getFamilyByCode(code) {
  const normalized = normalizeFamilyCode(code);
  if (!normalized) return null;
  return db.prepare('SELECT * FROM families WHERE code = ?').get(normalized);
}

function createFamily({ code, name, createdBy = null } = {}) {
  let familyCode = normalizeFamilyCode(code) || generateFamilyCode();
  let attempts = 0;

  while (getFamilyByCode(familyCode)) {
    familyCode = generateFamilyCode();
    attempts++;
    if (attempts > 10) {
      throw new Error('Could not generate a unique family code.');
    }
  }

  const result = db.prepare(
    'INSERT INTO families (code, name, created_by) VALUES (?, ?, ?)'
  ).run(familyCode, name || 'Family', createdBy);

  return getFamilyById(result.lastInsertRowid);
}

function resolveFamilyForSignup({ familyCode, familyName } = {}) {
  const existing = getFamilyByCode(familyCode);
  if (existing) return existing;

  return createFamily({
    code: familyCode,
    name: familyName || 'Family',
  });
}

function attachUserToFamily(userId, familyId, role) {
  db.prepare('UPDATE users SET family_id = ?, updated_at = datetime(\'now\') WHERE id = ?')
    .run(familyId, userId);

  db.prepare(`
    INSERT INTO family_members (family_id, user_id, role)
    VALUES (?, ?, ?)
    ON CONFLICT(family_id, user_id) DO UPDATE SET role = excluded.role
  `).run(familyId, userId, role);

  db.prepare(`
    UPDATE families
    SET created_by = COALESCE(created_by, ?),
        updated_at = datetime('now')
    WHERE id = ?
  `).run(userId, familyId);
}

function decorateUserWithFamily(user) {
  if (!user) return null;
  const family = user.family_id ? getFamilyById(user.family_id) : null;
  return {
    ...user,
    family_id: family?.id || user.family_id || null,
    family_code: family?.code || null,
    family_name: family?.name || null,
  };
}

function tokenPayload(user) {
  return {
    id: user.id,
    email: user.email,
    name: user.name,
    first_name: user.first_name,
    last_name: user.last_name,
    birth_year: user.birth_year,
    phone: user.phone,
    role: user.role,
    doctor_status: user.doctor_status,
    doctorStatus: user.doctor_status,
    family_id: user.family_id,
    family_code: user.family_code,
  };
}

module.exports = {
  normalizeFamilyCode,
  generateFamilyCode,
  getFamilyById,
  getFamilyByCode,
  createFamily,
  resolveFamilyForSignup,
  attachUserToFamily,
  decorateUserWithFamily,
  tokenPayload,
};
