<?php
/**
 * Database Configuration & Connection Handler
 * Clarity Consultant Video Calling Platform
 * Supports MySQL with automatic SQLite fallback for zero-downtime reliability
 */

class Database {
    private $host;
    private $db_name;
    private $username;
    private $password;
    private $charset;
    private $conn = null;
    private $driver = 'mysql';

    public function __construct() {
        // 1. Check custom saved credentials if present
        $customConfig = __DIR__ . '/db_credentials.json';
        if (file_exists($customConfig)) {
            $data = json_decode(file_get_contents($customConfig), true);
            if (is_array($data)) {
                $this->host = $data['host'] ?? 'localhost';
                $this->db_name = $data['db_name'] ?? 'u527601478_clarity';
                $this->username = $data['username'] ?? 'u527601478_clarity';
                $this->password = $data['password'] ?? 'Test@102030';
                $this->charset = 'utf8mb4';
                return;
            }
        }

        // 2. Default credentials
        $this->host = getenv('DB_HOST') ?: 'localhost';
        $this->db_name = getenv('DB_NAME') ?: 'u527601478_clarity';
        $this->username = getenv('DB_USER') ?: 'u527601478_clarity';
        $this->password = getenv('DB_PASS') ?: 'Test@102030';
        $this->charset = 'utf8mb4';
    }

    public function getConnection() {
        if ($this->conn !== null) {
            return $this->conn;
        }

        // Step 1: Try MySQL hosts
        $hostsToTry = array_unique([$this->host, 'localhost', '127.0.0.1', 'srv2109.hstgr.io']);
        $mysqlOptions = [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
            PDO::ATTR_TIMEOUT            => 2,
        ];

        foreach ($hostsToTry as $candidate) {
            try {
                $dsn = "mysql:host={$candidate};dbname={$this->db_name};charset={$this->charset}";
                $this->conn = new PDO($dsn, $this->username, $this->password, $mysqlOptions);
                $this->host = $candidate;
                $this->driver = 'mysql';
                return $this->conn;
            } catch (PDOException $e) {
                // Try next host candidate
                continue;
            }
        }

        // Step 2: MySQL failed -> Fallback to SQLite so the app NEVER crashes
        error_log("Database: MySQL unavailable, activating SQLite fallback.");
        try {
            $dataDir = __DIR__ . '/../data';
            if (!is_dir($dataDir)) {
                @mkdir($dataDir, 0777, true);
            }
            $sqliteFile = $dataDir . '/clarity.sqlite';
            $isNew = !file_exists($sqliteFile);

            $this->conn = new PDO("sqlite:" . $sqliteFile, null, null, [
                PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
                PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            ]);
            $this->driver = 'sqlite';

            if ($isNew || filesize($sqliteFile) === 0) {
                $this->initSqliteSchema();
            }

            return $this->conn;
        } catch (Exception $ex) {
            error_log("Database: SQLite fallback failed: " . $ex->getMessage());
            return null;
        }
    }

    public function getDriver() {
        return $this->driver;
    }

    private function initSqliteSchema() {
        if (!$this->conn) return;

        $schema = "
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE,
            password_hash TEXT NOT NULL,
            role TEXT NOT NULL DEFAULT 'client',
            avatar TEXT,
            title TEXT,
            category TEXT,
            bio TEXT,
            hourly_rate REAL NOT NULL DEFAULT 50.00,
            rating REAL NOT NULL DEFAULT 5.00,
            reviews_count INTEGER NOT NULL DEFAULT 0,
            is_online INTEGER NOT NULL DEFAULT 1,
            device_token TEXT,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );

        CREATE TABLE IF NOT EXISTS call_sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            room_id TEXT NOT NULL UNIQUE,
            caller_id INTEGER NOT NULL,
            receiver_id INTEGER NOT NULL,
            call_type TEXT NOT NULL DEFAULT 'video',
            status TEXT NOT NULL DEFAULT 'pending',
            start_time DATETIME,
            end_time DATETIME,
            duration_seconds INTEGER NOT NULL DEFAULT 0,
            total_cost REAL NOT NULL DEFAULT 0.00,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );

        CREATE TABLE IF NOT EXISTS call_signals (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            room_id TEXT NOT NULL,
            sender_id INTEGER NOT NULL,
            receiver_id INTEGER NOT NULL,
            type TEXT NOT NULL,
            payload TEXT NOT NULL,
            is_consumed INTEGER NOT NULL DEFAULT 0,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );

        CREATE TABLE IF NOT EXISTS reviews (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            consultant_id INTEGER NOT NULL,
            client_id INTEGER NOT NULL,
            call_id INTEGER,
            rating INTEGER NOT NULL,
            comment TEXT,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );

        CREATE TABLE IF NOT EXISTS statuses (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            consultant_id INTEGER NOT NULL,
            media_type TEXT NOT NULL DEFAULT 'image',
            media_url TEXT,
            caption TEXT,
            bg_color TEXT DEFAULT '#075E54',
            font_style TEXT DEFAULT 'default',
            views_count INTEGER NOT NULL DEFAULT 0,
            created_at DATETIME NOT NULL,
            expires_at DATETIME NOT NULL,
            deleted_at DATETIME
        );

        CREATE TABLE IF NOT EXISTS status_views (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            status_id INTEGER NOT NULL,
            viewer_id INTEGER NOT NULL,
            viewed_at DATETIME NOT NULL,
            UNIQUE (status_id, viewer_id)
        );
        ";

        $this->conn->exec($schema);

        // Seed default users (password: password123)
        $hash = password_hash('password123', PASSWORD_BCRYPT);
        
        $insert = $this->conn->prepare("
            INSERT OR IGNORE INTO users (name, email, password_hash, role, avatar, title, category, bio, hourly_rate, rating, reviews_count, is_online)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ");

        $seedUsers = [
            ['Dr. Sarah Jenkins', 'sarah.jenkins@clarity.com', $hash, 'consultant', 'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?w=400', 'Senior AI & Architecture Strategist', 'Technology', '15+ years advising Fortune 500 tech leaders on scalable infrastructure, cloud transformation, and generative AI deployments.', 120.00, 4.95, 128, 1],
            ['Alex Rivera', 'alex.rivera@clarity.com', $hash, 'consultant', 'https://images.unsplash.com/photo-1560250097-0b93528c311a?w=400', 'Venture Capital & Growth Advisor', 'Business', 'Former YC founder, ex-tier 1 VC partner helping startups scale from Series A to Series C with data-backed go-to-market strategies.', 95.00, 4.88, 86, 1],
            ['Marcus Vance, Esq.', 'marcus.vance@clarity.com', $hash, 'consultant', 'https://images.unsplash.com/photo-1519085360753-af0119f7cbe7?w=400', 'Corporate Tech & IP Attorney', 'Legal', 'Specializing in international intellectual property, SaaS compliance, GDPR, AI licensing, and cross-border commercial transactions.', 150.00, 4.98, 214, 1],
            ['Elena Rostova', 'elena.rostova@clarity.com', $hash, 'consultant', 'https://images.unsplash.com/photo-1580489944761-15a19d654956?w=400', 'Certified Wealth & Financial Consultant', 'Finance', 'Registered CFA providing comprehensive portfolio management, tax efficiency planning, and corporate capitalization structuring.', 85.00, 4.82, 64, 1],
            ['David Kim', 'david.kim@clarity.com', $hash, 'consultant', 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=400', 'VP of Product & UX Specialist', 'Design', 'Design systems lead and product strategist with deep expertise in fintech and consumer app engagement optimization.', 90.00, 4.91, 102, 1],
            ['Demo Client User', 'client@clarity.com', $hash, 'client', 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=400', 'Tech Founder & Client', 'Client', 'Clarity client account for testing consultant video calling bookings.', 0.00, 5.00, 0, 1]
        ];

        foreach ($seedUsers as $u) {
            $insert->execute($u);
        }
    }
}
