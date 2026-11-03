# clarity-consulatant

A complete, full-stack on-demand video consultation platform featuring a high-performance **Flutter** mobile/web application and a scalable **PHP & MySQL REST API** with real-time WebRTC audio/video calling.

---

## 🌟 Key Features

- **Real-Time Video & Audio Calling**: WebRTC-powered high-definition 1-on-1 video consultations with local Picture-in-Picture (PIP) camera preview, audio muting, camera switching, and speaker controls.
- **Consultant Marketplace**: Browse expert consultants across diverse industries (Technology, Healthcare, Legal, Finance, Career Coaching, Business).
- **Direct & Instant Calling**: Clients can discover available/online consultants and initiate immediate video consultation sessions with one click.
- **Incoming Call Alerts**: In-app incoming call alerts with ringing animation, caller profiles, and Accept/Decline responses.
- **Consultant Studio Dashboard**: Consultants can toggle online/offline availability, monitor incoming calls in real-time, track total earnings, and inspect session metrics.
- **Automated Billing & Logs**: Precise consultation duration tracking and automatic per-hour session cost calculation.
- **RESTful PHP Backend**: Clean architecture with JWT-based authentication, PDO MySQL database layer, WebRTC signaling endpoints, and CORS middleware.
- **Interactive Swagger Documentation**: Built-in Swagger UI with live "Try it out" API testing and Bearer Token authentication.

---

## 📖 Interactive Swagger API Documentation

The backend includes a fully-featured Swagger UI console for inspecting and testing every endpoint:
* **Swagger UI:** `http://your-server/backend/swagger/index.php`
* **OpenAPI 3.0 Spec:** `http://your-server/backend/swagger/openapi.json`

---

## 🗄️ Database Credentials & Configuration

The PHP API is preconfigured with the provided database credentials:
- **Host:** `srv2109.hstgr.io` (or `localhost` when hosted on Hostinger)
- **Database:** `u527601478_clarity`
- **Username:** `u527601478_clarity`
- **Password:** Configure `DB_PASS` securely on the server; do not commit it.

### Database Setup
1. **Automated Migration**: Visit `http://your-server/backend/setup_db.php` in your browser or run `php backend/setup_db.php` via CLI.
2. **Manual SQL Import**: Import `backend/schema.sql` via phpMyAdmin or MySQL client.

### Pre-Configured Test Accounts (Password: `password123`)
| Role | Name | Email | Specialty / Title |
|---|---|---|---|
| **Client** | Demo Client | `client@clarity.com` | Tech Founder & Client |
| **Consultant** | Dr. Sarah Jenkins | `sarah.jenkins@clarity.com` | Healthcare & Wellness Advisor |
| **Consultant** | Alex Rivera | `alex.rivera@clarity.com` | Principal Cloud & AI Architect |
| **Consultant** | Marcus Vance | `marcus.vance@clarity.com` | Corporate Attorney & IP Specialist |
| **Consultant** | Elena Rostova | `elena.rostova@clarity.com` | Venture Strategist & Financial Analyst |
| **Consultant** | David Kim | `david.kim@clarity.com` | Executive Career & Leadership Coach |

---

## 📁 Repository Architecture

```
clarity/
├── backend/                       # PHP REST API & Database
│   ├── api/
│   │   ├── auth/                  # Register, Login, Me endpoints
│   │   ├── consultants/           # Consultant listing & profiles
│   │   └── calls/                 # Video call initiate, respond, status, signaling & logs
│   ├── config/
│   │   └── database.php           # PDO MySQL Database connection
│   ├── helpers/
│   │   ├── auth_helper.php        # JWT token generation and validation
│   │   └── response.php           # Standard JSON response & CORS helper
│   ├── swagger/                   # Interactive Swagger & OpenAPI
│   │   ├── index.php              # Swagger UI web console
│   │   └── openapi.json           # Complete OpenAPI 3.0 specification
│   ├── schema.sql                 # Complete SQL schema & seed records
│   ├── setup_db.php               # One-click database migration script
│   ├── index.php                  # API overview & health status
│   └── README.md
│
├── clarity_app/                   # Flutter Video Calling Application
│   ├── android/                   # Android native config & permissions
│   ├── ios/                       # iOS native config & permissions
│   ├── lib/
│   │   ├── models/                # UserModel, CallSessionModel
│   │   ├── screens/               # Splash, Auth, Home, Dashboard, VideoCall, IncomingCall
│   │   ├── services/              # ApiService, WebRtcService
│   │   ├── constants.dart         # Colors, endpoints, and STUN/TURN ICE config
│   │   └── main.dart              # Application bootstrap
│   └── pubspec.yaml               # Flutter dependencies (flutter_webrtc, http, etc.)
│
└── README.md
```

---

## 🚀 Getting Started

### 1. Running the PHP Backend & Swagger
Place the `backend/` folder on your PHP 8+ web server (e.g., Hostinger, Apache, Nginx, or XAMPP):
```bash
cd backend
php -S 0.0.0.0:8000
```
- Open Swagger: `http://localhost:8000/swagger/index.php`
- Run DB Migration: `http://localhost:8000/setup_db.php`

### 2. Running the Flutter App
Ensure Flutter is installed:
```bash
cd clarity_app
flutter pub get
flutter run
```

> **Tip:** You can adjust the API Base URL directly inside the application by tapping the Settings icon on the Sign In screen.

---

## 🔒 Hostinger Remote MySQL Setup
If you are developing locally and connecting to the remote Hostinger database `srv2109.hstgr.io`:
1. Log in to **Hostinger hPanel**.
2. Navigate to **Databases > Remote MySQL**.
3. Add your current public IP address (or `%` for all IPs) to allow incoming connections to port `3306`.
