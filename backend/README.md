# Clarity Video Consultation - Backend API (PHP & MySQL)

A RESTful API built with PHP and PDO MySQL for the Clarity Video Calling & Consultant Consultation platform.

## 📖 Interactive Swagger Documentation

Interactive Swagger UI documentation is available directly in the backend:
* **Swagger UI URL:** `http://your-server/backend/swagger/index.php`
* **OpenAPI 3.0 Spec:** `http://your-server/backend/swagger/openapi.json`

Features:
* Complete interactive endpoint testing ("Try it out" button).
* Built-in JWT Bearer Token authorization (`Authorize` button).
* Full schema models, parameter documentation, and response status codes.

---

## Database Credentials & Configuration

Configured in `config/database.php`:
- **DB Host:** `srv2109.hstgr.io` (or `localhost` when hosted on Hostinger)
- **DB Name:** `u527601478_clarity`
- **Username:** `u527601478_clarity`
- **Password:** Configure `DB_PASS` securely on the server; do not commit it.

> **Security:** Never store database passwords in source control. Set `DB_PASS` in the server environment or use the ignored `config/db_credentials.json` file.
>
> **Hostinger Remote MySQL Note:**
> If you connect remotely from your local development machine, you must whitelist your external IP address or `%` (allow all) in Hostinger hPanel under **Databases > Remote MySQL**.
> When the PHP backend is uploaded directly to your Hostinger server (e.g. `public_html/api/`), it connects via `localhost` without needing Remote MySQL.

## Database Setup & Migration

You can initialize the database tables and seed consultants in two ways:

1. **Via Browser:**
   Navigate to `http://your-server/backend/setup_db.php`
2. **Via phpMyAdmin / MySQL CLI:**
   Import the `backend/schema.sql` file directly.

### Pre-seeded Demo Accounts
- **Consultants (password: `password123`):**
  - `sarah.jenkins@clarity.com` (Healthcare & Wellness)
  - `alex.rivera@clarity.com` (Technology & AI)
  - `marcus.vance@clarity.com` (Legal & IP)
  - `elena.rostova@clarity.com` (Finance & Venture)
  - `david.kim@clarity.com` (Career & Executive)
- **Client (password: `password123`):**
  - `client@clarity.com`

## API Endpoints Summary

### 1. Interactive Documentation
- `GET /swagger/index.php` - Interactive Swagger UI console
- `GET /swagger/openapi.json` - OpenAPI 3.0 specification

### 2. Authentication
- `POST /api/auth/register.php` - Register user or consultant (`name`, `email`, `password`, `role`, `title`, `hourly_rate`)
- `POST /api/auth/login.php` - Login with `email` and `password`
- `GET /api/auth/me.php` - Get authenticated profile (Requires Bearer token)

### 3. Consultants
- `GET /api/consultants/index.php` - Filter by `category`, `search`, and `is_online`
- `GET /api/consultants/detail.php?id={id}` - Consultant profile with reviews and ratings

### 4. Audio / Video Calling & WebRTC Signaling
- `POST /api/calls/initiate.php` - Start a call session (`receiver_id`, `call_type`: `video` | `audio`)
- `POST /api/calls/respond.php` - Accept/Reject call (`room_id`, `action`: `accept` | `reject`)
- `GET /api/calls/status.php` - Check call status (`room_id`) or check incoming calls (`check_incoming=1`)
- `POST /api/calls/signal.php` - Send SDP offer/answer or ICE candidate
- `GET /api/calls/signal.php?room_id={room_id}` - Poll unconsumed signals for current user
- `POST /api/calls/end.php` - Hang up call, records duration and calculates billing
- `GET /api/calls/history.php` - Call history log

### 5. In-Call Security Text & Audit Transcripts
- `POST /api/calls/send_message.php` - Archive in-call text, message, or note during consultation (`room_id`, `message`, `call_type`: `audio` | `video`)
- `GET /api/calls/messages.php?room_id={room_id}` - Fetch complete transcript history for any consultation session

### 6. Executive Light Mode Admin Console & Operations Monitor
- `GET /admin/login.php` - Administrator login portal (default: `admin@clarity.com` / `admin123`)
- `GET /admin/index.php` - Responsive Light Mode Executive Dashboard with Sidebar:
  - **Dashboard Overview:** KPI metrics (Total Clients, Active Advisors, Online, In-Flight Calls, Transcripts)
  - **User Presence & Control:** Real-time online/offline presence toggling and account management
  - **Live Active Calls Monitor:** Live consultation monitor with emergency termination
  - **Security & Call Transcripts Archive:** Filterable audio/video consultation transcripts with audit inspection modal & print export
  - **Call History Ledger:** Permanent consultation records and billing ledger in ₹
  - **System Diagnostics:** Live Hostinger MariaDB, PHP, and WebRTC status
- `GET /admin/api.php?action=live_stats` - Real-time JSON stats stream
- `GET /admin/api.php?action=transcripts` - Filterable transcripts list (`type`: `audio` | `video`, `search`)
- `GET /admin/api.php?action=transcript_detail&room_id={room_id}` - Full transcript inspection
- `POST /admin/api.php?action=toggle_online` - Toggle user availability
- `POST /admin/api.php?action=terminate_call` - Emergency end active consultation
- `POST /admin/api.php?action=delete_user` - Remove user from platform
