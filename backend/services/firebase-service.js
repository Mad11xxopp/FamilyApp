// services/firebase-service.js
// Firebase Admin SDK integration for Firestore sync

const admin = require('firebase-admin');
const path = require('path');

// Initialize Firebase Admin SDK
let db = null;

function initializeFirebase() {
  try {
    // Read service account key from environment
    const serviceAccountPath = process.env.FIREBASE_SERVICE_ACCOUNT_PATH;
    
    if (!serviceAccountPath) {
      console.warn('⚠️  FIREBASE_SERVICE_ACCOUNT_PATH not set. Firebase sync disabled.');
      return false;
    }

    const serviceAccount = require(path.resolve(serviceAccountPath));

    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
    });

    db = admin.firestore();
    console.log('✅ Firebase Admin SDK initialized successfully');
    return true;
  } catch (error) {
    console.error('❌ Failed to initialize Firebase:', error.message);
    return false;
  }
}

/**
 * Check if Firebase is properly initialized
 */
function isFirebaseReady() {
  return db !== null;
}

function getAdmin() {
  return admin;
}

function getMessaging() {
  if (!isFirebaseReady()) {
    return null;
  }
  return admin.messaging();
}

async function verifyIdToken(token) {
  if (!isFirebaseReady()) {
    throw new Error('Firebase not initialized');
  }
  return admin.auth().verifyIdToken(token);
}

/**
 * Save user data to Firestore
 * @param {number} sqliteUserId - User ID from SQLite
 * @param {object} userData - User data object
 * @returns {Promise<string>} Firestore document ID
 */
async function saveUserToFirestore(sqliteUserId, userData) {
  if (!isFirebaseReady()) {
    throw new Error('Firebase not initialized');
  }

  try {
    const userDocRef = db.collection('users').doc(sqliteUserId.toString());
    
    await userDocRef.set({
      id: sqliteUserId,
      email: userData.email,
      name: userData.name,
      firstName: userData.first_name || userData.firstName || null,
      lastName: userData.last_name || userData.lastName || null,
      birthYear: userData.birth_year || userData.birthYear || null,
      phone: userData.phone || null,
      role: userData.role,
      familyId: userData.family_id || userData.familyId || null,
      familyCode: userData.family_code || userData.familyCode || null,
      createdAt: new Date(),
      updatedAt: new Date(),
      syncedFromSQLite: true,
    });

    console.log(`✅ User ${userData.email} saved to Firestore (doc: ${sqliteUserId})`);
    return sqliteUserId.toString();
  } catch (error) {
    throw new Error(`Firestore save failed: ${error.message}`);
  }
}

/**
 * Delete user from Firestore
 */
async function deleteUserFromFirestore(sqliteUserId) {
  if (!isFirebaseReady()) {
    return; // Silently skip if Firebase not ready
  }

  try {
    await db.collection('users').doc(sqliteUserId.toString()).delete();
    console.log(`✅ User ${sqliteUserId} deleted from Firestore`);
  } catch (error) {
    console.error(`⚠️  Failed to delete user from Firestore: ${error.message}`);
  }
}

/**
 * Update user in Firestore
 */
async function updateUserInFirestore(sqliteUserId, userData) {
  if (!isFirebaseReady()) {
    return; // Silently skip if Firebase not ready
  }

  try {
    await db.collection('users').doc(sqliteUserId.toString()).update({
      ...userData,
      updatedAt: new Date(),
    });
    console.log(`✅ User ${sqliteUserId} updated in Firestore`);
  } catch (error) {
    console.error(`⚠️  Failed to update user in Firestore: ${error.message}`);
  }
}

module.exports = {
  initializeFirebase,
  isFirebaseReady,
  getAdmin,
  getMessaging,
  verifyIdToken,
  saveUserToFirestore,
  deleteUserFromFirestore,
  updateUserInFirestore,
};
