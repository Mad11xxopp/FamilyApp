// routes/auth.js
// Authentication routes: signup and login

const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const db = require('../database/db');
const { JWT_SECRET } = require('../middleware/auth');
const userService = require('../services/user-service');
const familyService = require('../services/family-service');
const firebaseService = require('../services/firebase-service');
const doctorService = require('../services/doctor-service');
const telegramDoctorBot = require('../services/telegram-doctor-bot-service');

const router = express.Router();

// ── POST /auth/signup ──────────────────────────────────────────
// Create new user with SQLite + Firebase Firestore sync
router.post('/signup', async (req, res) => {
  const {
    email,
    password,
    name,
    role,
    family_code,
    familyCode,
    family_name,
    familyName,
    firstName,
    first_name,
    lastName,
    last_name,
    birthYear,
    birth_year,
    phone,
  } = req.body;

  try {
    if (role === 'Doctor') {
      return res.status(400).json({
        error: 'Use /auth/register-doctor for doctor accounts.',
      });
    }

    // Use the new user service which handles both SQLite and Firebase
    const createdUser = await userService.createUser(
      email,
      password,
      name,
      role,
      family_code || familyCode,
      family_name || familyName,
      {
        firstName: firstName || first_name,
        lastName: lastName || last_name,
        birthYear: birthYear || birth_year,
        phone,
      }
    );

    // Generate JWT token
    const token = jwt.sign(
      familyService.tokenPayload(createdUser),
      JWT_SECRET,
      { expiresIn: '7d' }
    );

    res.status(201).json({
      message: 'User created successfully.',
      token,
      user: createdUser,
    });
  } catch (error) {
    console.error('❌ Signup error:', error.message);
    
    // Determine HTTP status code
    let statusCode = 500;
    if (error.message.includes('already exists')) {
      statusCode = 409; // Conflict
    } else if (error.message.includes('required') || error.message.includes('Invalid')) {
      statusCode = 400; // Bad Request
    }

    res.status(statusCode).json({ error: error.message });
  }
});

// Doctors register through a separate verification workflow.
// They are created without family scope and cannot access medical data
// until an admin approves the account.
router.post('/register-doctor', async (req, res) => {
  try {
    const firebaseUser = await doctorService.verifyFirebaseFromHeader(
      req.headers.authorization
    );
    const doctor = await doctorService.registerDoctor({
      body: req.body,
      firebaseUser,
    });

    await telegramDoctorBot.notifyDoctorVerificationRequest(doctor);

    res.status(201).json({
      message: 'Doctor registration submitted for verification.',
      doctor: {
        id: doctor.user_id,
        fullName: doctor.full_name,
        email: doctor.email,
        status: doctor.status,
        doctorStatus: doctor.status,
        clinicName: doctor.clinic_name,
        specialization: doctor.specialization,
      },
    });
  } catch (error) {
    console.error('Doctor registration error:', error.message);
    res.status(error.statusCode || 500).json({ error: error.message });
  }
});

// Create or update the backend user using a Firebase Auth token.
// This lets the Flutter app keep Firebase Auth as login while the backend
// still has family_id, roles, profile fields, and audit scope.
router.post('/firebase-link', async (req, res) => {
  const header = req.headers.authorization;
  if (!header || !header.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Firebase token is required.' });
  }

  if (!firebaseService.isFirebaseReady()) {
    return res.status(503).json({ error: 'Firebase Admin SDK is not configured.' });
  }

  try {
    const decoded = await firebaseService.verifyIdToken(header.split(' ')[1]);
    const {
      name,
      role,
      family_code,
      familyCode,
      family_name,
      familyName,
      firstName,
      first_name,
      lastName,
      last_name,
      birthYear,
      birth_year,
      phone,
    } = req.body;

    if (role === 'Doctor') {
      return res.status(400).json({
        error: 'Use /auth/register-doctor for doctor accounts.',
      });
    }

    const linkedUser = await userService.upsertFirebaseUser({
      firebaseUid: decoded.uid,
      email: decoded.email || req.body.email,
      name: name || decoded.name,
      role,
      familyCode: family_code || familyCode,
      familyName: family_name || familyName,
      firstName: firstName || first_name,
      lastName: lastName || last_name,
      birthYear: birthYear || birth_year,
      phone,
    });

    const token = jwt.sign(
      familyService.tokenPayload(linkedUser),
      JWT_SECRET,
      { expiresIn: '7d' }
    );

    res.json({
      message: 'Firebase user linked successfully.',
      token,
      user: linkedUser,
    });
  } catch (error) {
    console.error('Firebase link error:', error.message);
    let statusCode = 500;
    if (error.message.includes('required') || error.message.includes('Invalid')) {
      statusCode = 400;
    }
    res.status(statusCode).json({ error: error.message });
  }
});

// ── POST /auth/login ───────────────────────────────────────────
router.post('/login', (req, res) => {
  const { email, password } = req.body;

  if (!email || !password) {
    return res.status(400).json({ error: 'Email and password are required.' });
  }

  // Find user
  const user = familyService.decorateUserWithFamily(
    db.prepare('SELECT * FROM users WHERE email = ?').get(email)
  );
  if (!user) {
    return res.status(401).json({ error: 'Invalid email or password.' });
  }

  // Verify password
  const validPassword = bcrypt.compareSync(password, user.password);
  if (!validPassword) {
    return res.status(401).json({ error: 'Invalid email or password.' });
  }

  if (user.role === 'Doctor') {
    const profile = doctorService.doctorProfileByUserId(user.id);
    const status = profile?.status || user.doctor_status || 'pending_verification';
    if (status !== 'approved') {
      return res.status(403).json({
        error: 'Doctor account is not approved yet.',
        doctorStatus: status,
      });
    }
  }

  // Generate token
  const token = jwt.sign(
    familyService.tokenPayload(user),
    JWT_SECRET,
    { expiresIn: '7d' }
  );

  res.json({
    message: 'Login successful.',
    token,
    user: {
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
      family_name: user.family_name,
    }
  });
});

module.exports = router;
