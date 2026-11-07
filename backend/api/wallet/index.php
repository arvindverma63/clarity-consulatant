<?php
/**
 * Wallet & Call Minutes API
 * Endpoint: GET /api/wallet/index.php
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/wallet_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    ResponseHelper::error("Method Not Allowed. Use GET.", 405);
}

$authUser = AuthHelper::requireAuth();
$userId = intval($authUser['sub']); // token stores the user id in "sub"

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

// 1. Ensure wallet columns, transactions and orders tables exist
try {
    WalletHelper::ensureSchema($conn, $dbInstance->getDriver());
} catch (Exception $e) {
    // Already exists
}

try {
    // 2. Fetch User's Wallet & Available Minutes
    $stmt = $conn->prepare("SELECT id, name, email, wallet_balance, available_minutes FROM users WHERE id = :id");
    $stmt->execute([':id' => $userId]);
    $userWallet = $stmt->fetch();

    if (!$userWallet) {
        ResponseHelper::error("User not found", 404);
    }
    $balanceInr = floatval($userWallet['wallet_balance'] ?? 0);
    $availableMins = intval($userWallet['available_minutes'] ?? 0);

    // 3. Defined Calling Minutes Packages in Rupee (₹)
    $packages = WalletHelper::packages();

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
