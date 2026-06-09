# Family Hub Backend API

Node.js + Express REST API for the Family Hub Large Family Support Platform.

## Tech Stack
- **Runtime:** Node.js
- **Framework:** Express
- **Database:** SQLite for local/prototype (via better-sqlite3); PostgreSQL production schema in `migrations/postgres`
- **Auth:** JWT (jsonwebtoken) + bcryptjs
- **Scope:** all protected data is scoped by `family_id`

## Quick Start

```bash
cd backend
npm install
cp .env.example .env    # then edit .env with your secret
npm start               # production
npm run dev             # development with auto-reload
```

The server will start at `http://localhost:3000`.

## API Endpoints

### Authentication (no token required)

| Method | Endpoint       | Body                                        | Description     |
|--------|----------------|---------------------------------------------|-----------------|
| POST   | /auth/signup   | `{ email, password, name, firstName?, lastName?, birthYear?, phone?, role?, family_code?, family_name? }` | Register user and create/join family |
| POST   | /auth/login    | `{ email, password }`                       | Login user      |
| POST   | /auth/firebase-link | Firebase Bearer token + `{ name, firstName?, lastName?, birthYear?, phone?, role?, familyCode?, familyName? }` | Link Firebase Auth user to backend family scope |

### Logistics (token required)

| Method | Endpoint | Body | Description |
|--------|----------|------|-------------|
| POST | /logistics/route-plan | `{ parentLocation?, availableParents, stops, departureTime?, useMockMatrix? }` | Pick best parent, optimize stop order, validate deadlines, return offline emergency card |

Set `GOOGLE_MAPS_API_KEY` on the backend only. If it is missing or Maps is unavailable, route planning falls back to deterministic mock travel times for offline development.

**Roles:** `Parent`, `Child`, `Caregiver`, `Admin` (default: `Parent`)

Signup and login responses include `family_id`, `family_code`, and `family_name`. The JWT also carries `family_id`, and protected routes reject tokens without a family scope.

### Schedule (token required)

| Method | Endpoint       | Body                                                          | Description     |
|--------|----------------|---------------------------------------------------------------|-----------------|
| GET    | /schedule      | —                                                             | List all events |
| GET    | /schedule/:id  | —                                                             | Get one event   |
| POST   | /schedule      | `{ title, description?, date, time?, category?, child_name? }`| Create event    |
| PUT    | /schedule/:id  | `{ title?, description?, date?, time?, category?, child_name? }`| Update event  |
| DELETE | /schedule/:id  | —                                                             | Delete event    |

### Budget (token required)

| Method | Endpoint       | Body                                                  | Description      |
|--------|----------------|-------------------------------------------------------|------------------|
| GET    | /budget        | —                                                     | List all entries |
| GET    | /budget/:id    | —                                                     | Get one entry    |
| POST   | /budget        | `{ name, category?, amount, type?, date? }`           | Create entry     |
| PUT    | /budget/:id    | `{ name?, category?, amount?, type?, date? }`         | Update entry     |
| DELETE | /budget/:id    | —                                                     | Delete entry     |

**Types:** `expense`, `income`, `goal` (default: `expense`)

### Health (token required)

| Method | Endpoint       | Body                                                           | Description       |
|--------|----------------|----------------------------------------------------------------|-------------------|
| GET    | /health        | —                                                              | List all records  |
| GET    | /health/:id    | —                                                              | Get one record    |
| POST   | /health        | `{ child_name, record_type, title, description?, date? }`      | Create record     |
| PUT    | /health/:id    | `{ child_name?, record_type?, title?, description?, date? }`   | Update record     |
| DELETE | /health/:id    | —                                                              | Delete record     |

**Record types:** `medication`, `illness`, `appointment`, `note`

### Family Logistics and Safety (token required)

| Method | Endpoint                | Description                                |
|--------|-------------------------|--------------------------------------------|
| GET/POST/PUT/DELETE | /pickup-routes        | Child pickup/dropoff routes                |
| GET/POST/PUT/DELETE | /emergency-contacts   | Emergency contacts and authorized pickup   |
| GET/POST/PUT/DELETE | /allowance-limits     | Spending limits per child                  |
| GET/POST/DELETE     | /health-backups       | Encrypted health backups; ciphertext only  |
| GET/POST/PUT/DELETE | /documents            | Family document metadata and storage paths |
| GET/POST/PUT/DELETE | /notifications        | Push-ready reminders                       |
| POST                | /notifications/tokens | Register FCM device token                  |
| GET                 | /notifications/due    | Reminders due by timestamp                 |
| GET/POST            | /audit-log            | Append-only parent action journal          |

### Secure Sync API (token required)

| Method | Endpoint      | Body / Query                                      | Description                         |
|--------|---------------|----------------------------------------------------|-------------------------------------|
| POST   | /sync/push    | `{ device_id?, changes: [{ module, operation, local_id?, remote_id?, payload }] }` | Push offline changes |
| GET    | /sync/pull    | `?since=<iso-date>&limit=500`                     | Pull family-scoped remote changes   |
| GET    | /sync/status  | —                                                  | Sync counts and latest server time  |

Supported sync modules: `schedule`, `budget`, `health`, `chores`, `allowance`, `allowance_limits`, `pickup_routes`, `emergency_contacts`, `audit_log`, `health_backup`, `documents`, `notifications`.

### PostgreSQL Production Schema

SQLite is kept for local/offline prototype development. For production, create a PostgreSQL database and apply:

```bash
psql "$DATABASE_URL" -f backend/migrations/postgres/001_family_scope_schema.sql
```

The schema includes `family_id`, role membership, append-only `audit_log`, allowance limits, encrypted health backups, and a generic `sync_items` table.

## Authentication

All endpoints except `/auth/*` require a JWT token in the `Authorization` header:

```
Authorization: Bearer <your-token>
```

Tokens are returned by `/auth/login` and `/auth/signup` and are valid for 7 days.

## Project Structure

```
backend/
├── server.js            # Express app entry point
├── package.json
├── .env.example         # Environment variable template
├── database/
│   └── db.js            # SQLite setup & table creation
├── middleware/
│   └── auth.js          # JWT authenticate & authorize middleware
└── routes/
    ├── auth.js          # /auth/login, /auth/signup
    ├── schedule.js      # /schedule CRUD
    ├── budget.js        # /budget CRUD
    └── health.js        # /health CRUD
```

## Example Usage (cURL)

```bash
# Sign up
curl -X POST http://localhost:3000/auth/signup \
  -H "Content-Type: application/json" \
  -d '{"email":"parent@test.com","password":"123456","name":"Mom","role":"Parent"}'

# Login
curl -X POST http://localhost:3000/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"parent@test.com","password":"123456"}'

# Create a schedule event (use token from login response)
curl -X POST http://localhost:3000/schedule \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer <token>" \
  -d '{"title":"Doctor Visit","date":"2026-03-20","time":"10:00","category":"medical","child_name":"Ali"}'

# Get all budget entries
curl http://localhost:3000/budget \
  -H "Authorization: Bearer <token>"
```
