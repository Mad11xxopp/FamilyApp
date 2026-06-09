// middleware/auth.js
// JWT authentication middleware

const jwt = require('jsonwebtoken');
const db = require('../database/db');
const familyService = require('../services/family-service');
const firebaseService = require('../services/firebase-service');

const JWT_SECRET = process.env.JWT_SECRET || 'family-hub-secret-key';

// Verify JWT token from Authorization header
async function authenticate(req, res, next) {
  const header = req.headers.authorization;
  if (!header || !header.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Access denied. No token provided.' });
  }

  const token = header.split(' ')[1];
  try {
    const decoded = jwt.verify(token, JWT_SECRET);
    req.user = decoded; // { id, email, role }
    return next();
  } catch (err) {
    return authenticateFirebaseToken(token, req, res, next);
  }
}

async function authenticateFirebaseToken(token, req, res, next) {
  try {
    const decoded = await firebaseService.verifyIdToken(token);
    const email = decoded.email;
    if (!email) {
      return res.status(401).json({ error: 'Firebase token has no email.' });
    }

    const userRow = db.prepare(`
      SELECT * FROM users
      WHERE firebase_uid = ? OR lower(email) = lower(?)
      LIMIT 1
    `).get(decoded.uid, email);

    const user = familyService.decorateUserWithFamily(userRow);
    if (!user) {
      return res.status(403).json({
        error: 'Firebase user is authenticated but is not linked to a backend family user.',
      });
    }

    if (!user.firebase_uid) {
      db.prepare(
        "UPDATE users SET firebase_uid = ?, updated_at = datetime('now') WHERE id = ?"
      ).run(decoded.uid, user.id);
    }

    req.user = {
      ...familyService.tokenPayload(user),
      firebase_uid: decoded.uid,
    };
    return next();
  } catch (error) {
    return res.status(401).json({ error: 'Invalid or expired token.' });
  }
}

// Require all non-auth routes to be scoped to one family.
function requireFamilyScope(req, res, next) {
  if (req.user?.role === 'Doctor') {
    return res.status(403).json({
      error: 'Doctors can only use approved child medical endpoints.',
    });
  }
  if (!req.user || !req.user.family_id) {
    return res.status(403).json({ error: 'Family scope is required.' });
  }
  next();
}

// Restrict access to certain roles
function authorize(...allowedRoles) {
  return (req, res, next) => {
    if (!req.user) {
      return res.status(401).json({ error: 'Not authenticated.' });
    }
    if (!allowedRoles.includes(req.user.role)) {
      return res.status(403).json({ error: 'Access denied. Insufficient permissions.' });
    }
    next();
  };
}

module.exports = { authenticate, authorize, requireFamilyScope, JWT_SECRET };
