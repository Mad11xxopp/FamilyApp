# Family Hub Backend API

Node.js + Express REST API for the Family Hub Large Family Support Platform.

## Tech Stack
- **Runtime:** Node.js
- **Framework:** Express
- **Database:** SQLite (via better-sqlite3)
- **Auth:** JWT (jsonwebtoken) + bcryptjs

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
| POST   | /auth/signup   | `{ email, password, name, role? }`          | Register user   |
| POST   | /auth/login    | `{ email, password }`                       | Login user      |

**Roles:** `Parent`, `Child`, `Caregiver`, `Admin` (default: `Parent`)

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
