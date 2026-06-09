# User Creation Service - SQLite + Firebase Firestore Sync

## 📋 Overview

This implementation provides a service to create users and automatically sync them to both SQLite (local database) and Firebase Firestore (cloud database).

### Key Features

✅ **Dual Persistence**: Data saved to both SQLite and Firebase  
✅ **Smart Error Handling**: SQLite is primary; Firebase failure doesn't block signup  
✅ **Password Hashing**: bcryptjs with salt rounds 10  
✅ **Timestamps**: ISO 8601 format timestamps  
✅ **Role Validation**: Defaults to "Parent", validates against allowed roles  
✅ **Email Validation**: Checks for unique email, basic format validation  
✅ **Comprehensive Logging**: Detailed console output for debugging  

---

## 🏗️ Architecture

### File Structure

```
backend/
├── services/
│   ├── firebase-service.js      # Firebase Admin SDK wrapper
│   └── user-service.js          # User creation business logic
├── routes/
│   └── auth.js                  # Updated signup endpoint
├── database/
│   └── db.js                    # SQLite setup
├── server.js                    # Updated with Firebase init
├── package.json                 # Added firebase-admin
├── .env.example                 # Added Firebase config
└── .env                         # Create from .env.example
```

### Data Flow

```
User Signup Request
    ↓
POST /auth/signup {email, password, name, role}
    ↓
userService.createUser()
    ├─ Validate input (email, password, name)
    ├─ Check email uniqueness in SQLite
    ├─ Hash password with bcryptjs
    ├─ Get current timestamp (ISO 8601)
    ├─ INSERT into SQLite users table ✅
    │  (If fails → throw error, stop here)
    │
    ├─ IF Firebase ready:
    │  └─ saveUserToFirestore()
    │     └─ Set /users/{id} document in Firestore ✅
    │        (If fails → log warning but continue)
    │
    └─ Return user object to client
       └─ Send JWT token
```

---

## 🔧 Database Schema

### SQLite users table

```sql
CREATE TABLE users (
  id          INTEGER PRIMARY KEY AUTOINCREMENT,
  email       TEXT UNIQUE NOT NULL,
  password    TEXT NOT NULL,
  name        TEXT NOT NULL,
  role        TEXT DEFAULT 'Parent' CHECK(role IN ('Parent','Child','Caregiver','Admin')),
  created_at  TEXT DEFAULT (datetime('now')),
  updated_at  TEXT DEFAULT (datetime('now'))
);
```

### Firestore users collection

```javascript
/users/{id}
{
  id: 123,
  email: "parent@example.com",
  name: "John Parent",
  role: "Parent",
  createdAt: Timestamp(2026-05-05...),
  updatedAt: Timestamp(2026-05-05...),
  syncedFromSQLite: true
}
```

---

## 🚀 Implementation Steps

### Step 1: Install Dependencies

```bash
cd backend
npm install firebase-admin
```

### Step 2: Get Firebase Service Account Key

1. Go to [Firebase Console](https://console.firebase.google.com)
2. Select your project
3. Go to **Project Settings** → **Service Accounts**
4. Click **Generate New Private Key**
5. Save the JSON file to `backend/config/family-hub-firebase-key.json`

### Step 3: Configure Environment

Create `.env` file from `.env.example`:

```bash
cp .env.example .env
```

Edit `.env`:

```env
PORT=3000
JWT_SECRET=your-super-secret-random-string-here
FIREBASE_SERVICE_ACCOUNT_PATH=./config/family-hub-firebase-key.json
```

### Step 4: Start Server

```bash
npm start
# or
npm run dev  # with nodemon for development
```

---

## 📝 API Endpoint

### POST /auth/signup

Create a new user with automatic Firestore sync.

**Request:**
```json
{
  "email": "user@example.com",
  "password": "securePassword123",
  "name": "John Doe",
  "role": "Parent"  // Optional, defaults to "Parent"
}
```

**Success Response (201):**
```json
{
  "message": "User created successfully.",
  "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "user": {
    "id": 1,
    "email": "user@example.com",
    "name": "John Doe",
    "role": "Parent",
    "created_at": "2026-05-05T10:30:45.123Z"
  }
}
```

**Error Responses:**

- **400 Bad Request** - Missing fields or invalid password
```json
{ "error": "Email, password, and name are required." }
```

- **409 Conflict** - Email already exists
```json
{ "error": "User with email already exists." }
```

- **500 Internal Server Error** - Database or Firebase error
```json
{ "error": "Failed to create user in database: ..." }
```

---

## 🔍 Console Output

### Successful Creation

```
📝 Creating user: email=user@example.com, role=Parent
✓ Email is unique
✓ Password hashed successfully
⏰ Timestamp: 2026-05-05T10:30:45.123Z
✅ SQLite: User created with ID 1
✅ Firebase: User synced to Firestore
🎉 User creation complete: user@example.com
```

### With Firebase Warning (continues anyway)

```
📝 Creating user: email=user@example.com, role=Child
✓ Email is unique
✓ Password hashed successfully
⏰ Timestamp: 2026-05-05T10:30:45.123Z
✅ SQLite: User created with ID 2
⚠️  WARNING: Firebase sync failed (SQLite data preserved): Network timeout
ℹ️  User will need to be manually synced to Firestore later
🎉 User creation complete: user@example.com
```

### Firebase Not Initialized

```
📝 Creating user: email=user@example.com, role=Parent
✓ Email is unique
✓ Password hashed successfully
⏰ Timestamp: 2026-05-05T10:30:45.123Z
✅ SQLite: User created with ID 3
ℹ️  Firebase not initialized - skipping Firestore sync
🎉 User creation complete: user@example.com
```

---

## 🛡️ Error Handling Strategy

### Requirement 6: If SQLite fails → Don't save to Firebase

```javascript
try {
  // SQLite insert (CRITICAL - must succeed)
  const result = db.prepare(...).run(...);
  sqliteUserId = result.lastInsertRowid;
  console.log(`✅ SQLite: User created with ID ${sqliteUserId}`);
} catch (error) {
  console.error('❌ CRITICAL: SQLite insert failed:', error.message);
  throw error;  // ← Stop here, don't proceed to Firebase
}
```

### Requirement 7: If Firebase fails → Log but keep SQLite

```javascript
if (firebaseService.isFirebaseReady()) {
  try {
    await firebaseService.saveUserToFirestore(sqliteUserId, {...});
    console.log(`✅ Firebase: User synced to Firestore`);
  } catch (firebaseError) {
    // Non-blocking error - SQLite data is safe
    console.error(`⚠️  WARNING: Firebase sync failed: ${firebaseError.message}`);
    // Continue execution, return user to client
  }
}
```

---

## 🧪 Testing

### Test 1: Basic Signup

```bash
curl -X POST http://localhost:3000/auth/signup \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "TestPass123",
    "name": "Test User"
  }'
```

### Test 2: With Custom Role

```bash
curl -X POST http://localhost:3000/auth/signup \
  -H "Content-Type: application/json" \
  -d '{
    "email": "child@example.com",
    "password": "TestPass123",
    "name": "Child User",
    "role": "Child"
  }'
```

### Test 3: Duplicate Email (Should Fail)

```bash
curl -X POST http://localhost:3000/auth/signup \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "TestPass123",
    "name": "Another User"
  }'
# Response: 409 Conflict
```

### Test 4: Invalid Email (Should Fail)

```bash
curl -X POST http://localhost:3000/auth/signup \
  -H "Content-Type: application/json" \
  -d '{
    "email": "invalid-email",
    "password": "TestPass123",
    "name": "User"
  }'
# Response: 400 Bad Request
```

---

## 📊 Additional Service Functions

### Delete User (from both SQLite and Firebase)

```javascript
await userService.deleteUser(userId);
// Output:
// ✅ User 1 deleted from SQLite
// ✅ User 1 deleted from Firestore
```

### Update User (both databases)

```javascript
await userService.updateUser(userId, {
  name: "Updated Name",
  role: "Caregiver"
});
// Output:
// ✅ User 1 updated in SQLite
// ✅ User 1 updated in Firebase
```

---

## ⚙️ Configuration Reference

### firebase-service.js

**Function: `initializeFirebase()`**
- Reads Firebase service account from `FIREBASE_SERVICE_ACCOUNT_PATH`
- Initializes Firebase Admin SDK
- Returns `true` on success, `false` on failure
- Called automatically on server startup

**Function: `isFirebaseReady()`**
- Returns boolean indicating if Firebase is initialized
- Used to check before attempting Firestore operations

**Function: `saveUserToFirestore(sqliteUserId, userData)`**
- Saves user to Firestore `/users/{id}` collection
- UUID used: SQLite ID converted to string
- Throws error if Firebase not initialized or operation fails

### user-service.js

**Function: `createUser(email, password, name, role = 'Parent')`**

Parameters:
- `email` (string, required): User email - must be unique
- `password` (string, required): Raw password - hashed with bcryptjs
- `name` (string, required): User full name
- `role` (string, optional): User role - defaults to "Parent"

Returns: User object with fields {id, email, name, role, created_at}

Throws: Error with descriptive message if validation fails

---

## 🔐 Security Notes

1. **Password Hashing**: Uses bcryptjs with 10 salt rounds
2. **JWT Secret**: Should be long, random string in production
3. **Service Account Key**: Keep `config/family-hub-firebase-key.json` in `.gitignore`
4. **Email Uniqueness**: Enforced at database level (UNIQUE constraint)
5. **Role Validation**: Only allowed roles accepted, defaults to "Parent"

---

## 🐛 Troubleshooting

**Q: "Firebase not initialized" but FIREBASE_SERVICE_ACCOUNT_PATH is set**
- Check path is correct relative to `backend/` directory
- Verify JSON file contains valid service account credentials
- Check file permissions (readable)

**Q: User created but not in Firestore**
- Check console for `⚠️ WARNING` messages
- Ensure Firestore database is active in Firebase Console
- Verify Firebase credentials have Firestore permissions

**Q: Password hashing takes too long**
- Normal: bcryptjs with 10 rounds takes 100-200ms per signup
- If extremely slow: Check CPU availability

**Q: Error: "A user with this email already exists"**
- Email is already in database (unique constraint)
- Try signup with different email or check if user needs recovery

---

## 📚 Related Files

- `/backend/services/firebase-service.js` - Firebase wrapper
- `/backend/services/user-service.js` - User creation logic
- `/backend/routes/auth.js` - API endpoint
- `/backend/server.js` - Server initialization
- `/backend/database/db.js` - SQLite setup
- `/backend/package.json` - Dependencies
- `/backend/.env.example` - Environment template
