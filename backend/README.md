# Clarity Video Consultation - Backend API (PHP & MySQL)

A RESTful API built with PHP and PDO MySQL for the Clarity Video Calling & Consultant Consultation platform.

## Database Credentials & Configuration

Configured in `config/database.php`:
- **DB Host:** `srv2109.hstgr.io` (or `localhost` when hosted on Hostinger)
- **DB Name:** `u527601478_clarity`
- **Username:** `u527601478_clarity`
- **Password:** `Test@102030`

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

## API Endpoints

### 1. Authentication
- `POST /api/auth/register.php` - Register user or consultant (`name`, `email`, `password`, `role`, `title`, `hourly_rate`)
- `POST /api/auth/login.php` - Login with `email` and `password`
- `GET /api/auth/me.php` - Get authenticated profile (Requires Bearer token)

### 2. Consultants
- `GET /api/consultants/index.php` - Filter by `category`, `search`, and `is_online`
- `GET /api/consultants/detail.php?id={id}` - Consultant profile with reviews and ratings

### 3. Video Calling & WebRTC Signaling
- `POST /api/calls/initiate.php` - Start a call session (`receiver_id`, `call_type`)
- `POST /api/calls/respond.php` - Accept/Reject call (`room_id`, `action`: `accept` | `reject`)
- `GET /api/calls/status.php` - Check call status (`room_id`) or check incoming calls (`check_incoming=1`)
- `POST /api/calls/signal.php` - Send SDP offer/answer or ICE candidate
- `GET /api/calls/signal.php?room_id={room_id}` - Poll unconsumed signals for current user
- `POST /api/calls/end.php` - Hang up call, records duration and calculates billing
- `GET /api/calls/history.php` - Call history log
