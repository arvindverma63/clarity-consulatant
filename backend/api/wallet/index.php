<?php
/**
 * Wallet & Call Minutes API
 * Endpoint: GET /api/wallet/index.php
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    ResponseHelper::error("Method Not Allowed. Use GET.", 405);
}

$authUser = AuthHelper::requireAuth();
$userId = intval($authUser['user_id']);

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

// 1. Ensure wallet columns & transactions table exist
try {
    if ($dbInstance->getDriver() === 'sqlite') {
        @$conn->exec("ALTER TABLE users ADD COLUMN wallet_balance REAL DEFAULT 500.00");
        @$conn->exec("ALTER TABLE users ADD COLUMN available_minutes INTEGER DEFAULT 30");
        $conn->exec("
            CREATE TABLE IF NOT EXISTS wallet_transactions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL,
                type TEXT NOT NULL,
                amount_inr REAL NOT NULL,
                minutes_added INTEGER NOT NULL DEFAULT 0,
                description TEXT NOT NULL,
                created_at DATETIME DEFAULT CURRENT_TIMESTAMP
            );
        ");
    } else {
        @$conn->exec("ALTER TABLE users ADD COLUMN wallet_balance DECIMAL(10,2) NOT NULL DEFAULT 500.00");
        @$conn->exec("ALTER TABLE users ADD COLUMN available_minutes INT NOT NULL DEFAULT 30");
        $conn->exec("
            CREATE TABLE IF NOT EXISTS `wallet_transactions` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `user_id` INT NOT NULL,
                `type` ENUM('credit', 'debit') NOT NULL,
                `amount_inr` DECIMAL(10,2) NOT NULL,
                `minutes_added` INT NOT NULL DEFAULT 0,
                `description` VARCHAR(255) NOT NULL,
                `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                INDEX `idx_user` (`user_id`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
        ");
    }
} catch (Exception $e) {
    // Columns might already exist
}

try {
    // 2. Fetch User's Wallet & Available Minutes
    $stmt = $conn->prepare("SELECT id, name, email, wallet_balance, available_minutes FROM users WHERE id = :id");
    $stmt->execute([':id' => $userId]);
    $userWallet = $stmt->fetch();

    $balanceInr = isset($userWallet['wallet_balance']) ? floatval($userWallet['wallet_balance']) : 500.00;
    $availableMins = isset($userWallet['available_minutes']) ? intval($userWallet['available_minutes']) : 30;

    // 3. Defined Calling Minutes Packages in Rupee (₹)
    $packages = [
        [
            'id' => 'pack_15',
            'minutes' => 15,
            'price_inr' => 199,
            'title' => 'Starter Pack',
            'discount' => 'Popular for single consultation',
            'is_popular' => false,
        ],
        [
            'id' => 'pack_30',
            'minutes' => 30,
            'price_inr' => 349,
            'title' => 'Standard Pack',
            'discount' => 'Save 15% • Best Value',
            'is_popular' => true,
        ],
        [
            'id' => 'pack_60',
            'minutes' => 60,
            'price_inr' => 599,
            'title' => 'Professional Pack',
            'discount' => 'Save 25% • 1 Full Hour',
            'is_popular' => false,
        ],
        [
            'id' => 'pack_120',
            'minutes' => 120,
            'price_inr' => 999,
            'title' => 'Executive Pack',
            'discount' => 'Save 40% • 2 Full Hours',
            'is_popular' => false,
        ],
    ];

    // 4. Fetch Transactions History
    $txStmt = $conn->prepare("SELECT id, type, amount_inr, minutes_added, description, created_at FROM wallet_transactions WHERE user_id = :id ORDER BY id DESC LIMIT 10");
    $txStmt->execute([':id' => $userId]);
    $transactions = $txStmt->fetchAll();

    foreach ($transactions as &$tx) {
        $tx['id'] = intval($tx['id']);
        $tx['amount_inr'] = floatval($tx['amount_inr']);
        $tx['minutes_added'] = intval($tx['minutes_added']);
    }

    ResponseHelper::success("Wallet details retrieved", [
        'currency' => 'INR',
        'currency_symbol' => '₹',
        'wallet_balance_inr' => $balanceInr,
        'available_minutes' => $availableMins,
        'packages' => $packages,
        'transactions' => $transactions,
    ]);
} catch (PDOException $e) {
    ResponseHelper::error("Failed to fetch wallet: " . $e->getMessage(), 500);
}
