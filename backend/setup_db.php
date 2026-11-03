<?php
/**
 * Clarity Database Migration & Setup Tool
 * Supports Interactive Browser UI & CLI execution
 */

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers/response.php';

ResponseHelper::initCors();

$statusMsg = '';
$statusType = 'info';

// Handle Form Submission from Browser UI
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $setupToken = getenv('SETUP_DB_TOKEN') ?: '';
    $providedToken = (string)($_POST['setup_token'] ?? '');

    if ($setupToken === '' || !hash_equals($setupToken, $providedToken)) {
        $statusMsg = 'Browser setup is disabled or the setup token is invalid. Configure SETUP_DB_TOKEN on the server or run this script from the command line.';
        $statusType = 'error';
    } else {
    $dbHost = trim($_POST['db_host'] ?? 'localhost');
    $dbName = trim($_POST['db_name'] ?? 'u527601478_clarity');
    $dbUser = trim($_POST['db_user'] ?? 'u527601478_clarity');
    $dbPass = trim($_POST['db_pass'] ?? '');

    try {
        $dsn = "mysql:host={$dbHost};dbname={$dbName};charset=utf8mb4";
        $pdo = new PDO($dsn, $dbUser, $dbPass, [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_TIMEOUT => 4,
        ]);

        // Save valid credentials
        $credFile = __DIR__ . '/config/db_credentials.json';
        file_put_contents($credFile, json_encode([
            'host' => $dbHost,
            'db_name' => $dbName,
            'username' => $dbUser,
            'password' => $dbPass,
            'updated_at' => date('c')
        ], JSON_PRETTY_PRINT));

        // Execute MySQL Schema
        $sql = file_get_contents(__DIR__ . '/schema.sql');
        $pdo->exec($sql);

        // Ensure all seed users have valid bcrypt hash for 'password123'
        $validHash = '$2y$10$d5ak8mxuV.AmOHZT6W3LIOlO3Ky2TnGv6ozXu6eMQ1cxwPa7pTXpa';
        $pdo->prepare("UPDATE users SET password_hash = ? WHERE email IN ('client@clarity.com','sarah.jenkins@clarity.com','alex.rivera@clarity.com','marcus.vance@clarity.com','elena.rostova@clarity.com','david.kim@clarity.com')")->execute([$validHash]);

        $statusMsg = "SUCCESS! Connected to MySQL ({$dbHost}), initialized all tables, and verified demo user passwords!";
        $statusType = 'success';
    } catch (PDOException $e) {
        $statusMsg = "Connection Failed: " . $e->getMessage();
        $statusType = 'error';
    }
    }
}

// Current Connection Status Check
$dbInstance = new Database();
$conn = $dbInstance->getConnection();
$driverUsed = $dbInstance->getDriver();
$tableCount = 0;
$userCount = 0;

if ($conn) {
    try {
        if ($driverUsed === 'sqlite') {
            $stmt = $conn->query("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'");
            $tables = $stmt->fetchAll(PDO::FETCH_COLUMN);
            $tableCount = count($tables);
            $userCount = $conn->query("SELECT COUNT(*) FROM users")->fetchColumn();
        } else {
            $stmt = $conn->query("SHOW TABLES");
            $tables = $stmt->fetchAll(PDO::FETCH_COLUMN);
            $tableCount = count($tables);
            $userCount = $conn->query("SELECT COUNT(*) FROM users")->fetchColumn();
        }
    } catch (Exception $e) {
        // Tables might not be initialized yet
    }
}

// If accessed via CLI
if (php_sapi_name() === 'cli') {
    echo "=============================================\n";
    echo "   Clarity Database Migration & Setup Tool    \n";
    echo "=============================================\n";
    if ($conn) {
        echo "[OK] Connected using driver: " . strtoupper($driverUsed) . "\n";
        echo "Tables found: $tableCount | Seed users: $userCount\n";
    } else {
        echo "[ERROR] Database connection failed.\n";
    }
    exit(0);
}
?>
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <title>Clarity Database Setup & Diagnostics</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <style>
    :root {
      --primary: #0f766e;
      --primary-dark: #115e59;
      --primary-light: #14b8a6;
      --bg: #f8fafc;
      --text: #0f172a;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      background: var(--bg);
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      color: var(--text);
      display: flex;
      justify-content: center;
      padding: 32px 16px;
    }
    .card {
      background: #ffffff;
      border-radius: 16px;
      max-width: 680px;
      width: 100%;
      padding: 32px;
      box-shadow: 0 10px 25px rgba(0,0,0,0.06);
      border: 1px solid #e2e8f0;
    }
    .header {
      display: flex;
      align-items: center;
      gap: 14px;
      margin-bottom: 24px;
      border-bottom: 1px solid #f1f5f9;
      padding-bottom: 18px;
    }
    .logo-badge {
      width: 44px;
      height: 44px;
      border-radius: 12px;
      background: linear-gradient(135deg, #0f766e, #14b8a6);
      display: flex;
      align-items: center;
      justify-content: center;
      color: #fff;
      font-size: 22px;
      font-weight: bold;
    }
    h1 { font-size: 20px; font-weight: 700; color: #0f172a; }
    p.subtitle { font-size: 13px; color: #64748b; margin-top: 2px; }
    
    .status-badge {
      display: flex;
      align-items: center;
      gap: 10px;
      padding: 14px 18px;
      border-radius: 10px;
      margin-bottom: 24px;
      font-size: 14px;
      font-weight: 600;
    }
    .status-badge.success { background: #ecfdf5; color: #047857; border: 1px solid #a7f3d0; }
    .status-badge.warning { background: #fffbeb; color: #b45309; border: 1px solid #fde68a; }
    .status-badge.error { background: #fef2f2; color: #b91c1c; border: 1px solid #fecaca; }

    .form-group { margin-bottom: 16px; }
    label { display: block; font-size: 13px; font-weight: 600; color: #334155; margin-bottom: 6px; }
    input[type="text"], input[type="password"] {
      width: 100%;
      padding: 10px 14px;
      border-radius: 8px;
      border: 1px solid #cbd5e1;
      font-size: 14px;
      outline: none;
      transition: border 0.2s;
    }
    input:focus { border-color: var(--primary); }
    
    .btn {
      width: 100%;
      background: linear-gradient(135deg, #0f766e, #115e59);
      color: #fff;
      border: none;
      padding: 12px 18px;
      border-radius: 8px;
      font-size: 14px;
      font-weight: 600;
      cursor: pointer;
      transition: opacity 0.2s;
      margin-top: 10px;
    }
    .btn:hover { opacity: 0.9; }

    .help-box {
      background: #f1f5f9;
      border-radius: 10px;
      padding: 16px;
      margin-top: 24px;
      font-size: 13px;
      color: #475569;
      line-height: 1.6;
    }
    .help-box h3 { font-size: 14px; color: #1e293b; margin-bottom: 8px; }
    .help-box ol { margin-left: 20px; }
  </style>
</head>
<body>

<div class="card">
  <div class="header">
    <div class="logo-badge">✦</div>
    <div>
      <h1>Clarity Database Manager & Setup</h1>
      <p class="subtitle">Real-time database connection validator & migration tool</p>
    </div>
  </div>

  <?php if ($statusMsg): ?>
    <div class="status-badge <?= $statusType ?>">
      <?= $statusType === 'success' ? '✅' : '❌' ?> <?= htmlspecialchars($statusMsg) ?>
    </div>
  <?php endif; ?>

  <div class="status-badge <?= $conn ? 'success' : 'error' ?>">
    <?= $conn ? '⚡' : '⚠️' ?>
    Active Database: <strong><?= strtoupper($driverUsed) ?></strong> 
    <?php if ($conn): ?>
      (<?= $tableCount ?> tables, <?= $userCount ?> registered users)
    <?php else: ?>
      (Connection Unavailable)
    <?php endif; ?>
  </div>

  <form method="POST">
    <div class="form-group">
      <label>MySQL Host</label>
      <input type="text" name="db_host" value="localhost" required>
    </div>
    <div class="form-group">
      <label>Database Name</label>
      <input type="text" name="db_name" value="u527601478_clarity" required>
    </div>
    <div class="form-group">
      <label>Database Username</label>
      <input type="text" name="db_user" value="u527601478_clarity" required>
    </div>
    <div class="form-group">
      <label>Database Password</label>
      <input type="password" name="db_pass" value="" placeholder="Enter Hostinger MySQL Password" autocomplete="new-password" required>
    </div>
    <div class="form-group">
      <label>Setup Access Token (SETUP_DB_TOKEN)</label>
      <input type="password" name="setup_token" value="" placeholder="Enter server setup token" autocomplete="off" required>
    </div>
    <button type="submit" class="btn">Test & Connect MySQL Database</button>
  </form>

  <div class="help-box">
    <h3>ℹ️ How to set password in Hostinger hPanel:</h3>
    <ol>
      <li>Log in to <strong>Hostinger hPanel</strong> ➔ <strong>Databases</strong> ➔ <strong>MySQL Databases</strong>.</li>
      <li>Locate database <code>u527601478_clarity</code>.</li>
      <li>Click the three dots (<code>...</code>) next to user <code>u527601478_clarity</code> ➔ <strong>Change Password</strong>.</li>
      <li>Use the current database password from Hostinger hPanel. Never place it in source code or share it publicly.</li>
      <li>Browser setup also requires a server-side <code>SETUP_DB_TOKEN</code>. If it is not configured, run this setup script from the command line.</li>
    </ol>
  </div>
</div>

</body>
</html>
