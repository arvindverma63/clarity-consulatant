<?php
/**
 * Clarity Database Migration & Setup Tool
 * Run this in browser: http://your-domain/backend/setup_db.php
 * Or via CLI: php backend/setup_db.php
 */

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers/response.php';

ResponseHelper::initCors();

echo "<pre>\n";
echo "=============================================\n";
echo "   Clarity Database Migration & Setup Tool    \n";
echo "=============================================\n\n";

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    echo "[ERROR] Could not connect to database!\n";
    echo "Please verify credentials in config/database.php\n";
    echo "If running remotely on Hostinger, ensure your IP or '%' is added in Hostinger > Remote MySQL.\n";
    exit(1);
}

echo "[OK] Connected to database successfully!\n\n";

$sqlFile = __DIR__ . '/schema.sql';
if (!file_exists($sqlFile)) {
    echo "[ERROR] schema.sql file not found at: $sqlFile\n";
    exit(1);
}

$sql = file_get_contents($sqlFile);

try {
    // Execute SQL script
    $conn->exec($sql);
    echo "[SUCCESS] Schema executed successfully!\n";
    echo "- Table 'users' created / verified\n";
    echo "- Table 'call_sessions' created / verified\n";
    echo "- Table 'call_signals' created / verified\n";
    echo "- Table 'reviews' created / verified\n";
    echo "- Seed consultants and demo accounts inserted\n\n";

    // Count records
    $stmt = $conn->query("SELECT COUNT(*) as cnt FROM users");
    $userCount = $stmt->fetch()['cnt'];
    echo "Total registered users / consultants in DB: $userCount\n\n";

    echo "Default consultant accounts:\n";
    echo "1. sarah.jenkins@clarity.com (password: password123)\n";
    echo "2. alex.rivera@clarity.com (password: password123)\n";
    echo "3. marcus.vance@clarity.com (password: password123)\n";
    echo "4. elena.rostova@clarity.com (password: password123)\n";
    echo "5. david.kim@clarity.com (password: password123)\n";
    echo "\nDefault client account:\n";
    echo "6. client@clarity.com (password: password123)\n";
    echo "=============================================\n";
} catch (PDOException $e) {
    echo "[ERROR] Failed executing schema: " . $e->getMessage() . "\n";
}
echo "</pre>";
