<?php
/**
 * Wallet Top-up & Buy Minutes API
 * Endpoint: POST /api/wallet/topup.php
 * Accepts: { "package_id": "pack_30", "minutes": 30, "amount_inr": 349, "payment_method": "UPI / Card" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$authUser = AuthHelper::requireAuth();
$userId = intval($authUser['user_id']);

$input = ResponseHelper::getJsonInput();

$packageId     = trim($input['package_id'] ?? '');
$minutes       = intval($input['minutes'] ?? 0);
$amountInr     = floatval($input['amount_inr'] ?? 0.0);
$paymentMethod = trim($input['payment_method'] ?? 'UPI');

if ($minutes <= 0 || $amountInr <= 0) {
    ResponseHelper::error("Invalid package or minutes amount.", 422);
}

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    // 1. Update user available minutes and wallet balance
    $stmt = $conn->prepare("
        UPDATE users 
        SET available_minutes = COALESCE(available_minutes, 0) + :minutes,
            wallet_balance = COALESCE(wallet_balance, 0) + :amount
        WHERE id = :id
    ");
    $stmt->execute([
        ':minutes' => $minutes,
        ':amount'  => $amountInr,
        ':id'      => $userId,
    ]);

    // 2. Record Transaction
    $desc = "Recharge: Purchased {$minutes} video consultation minutes via {$paymentMethod}";
    $txStmt = $conn->prepare("
        INSERT INTO wallet_transactions (user_id, type, amount_inr, minutes_added, description)
        VALUES (:user_id, 'credit', :amount, :minutes, :desc)
    ");
    $txStmt->execute([
        ':user_id' => $userId,
        ':amount'  => $amountInr,
        ':minutes' => $minutes,
        ':desc'    => $desc,
    ]);

    // 3. Fetch fresh balances
    $getStmt = $conn->prepare("SELECT available_minutes, wallet_balance FROM users WHERE id = :id");
    $getStmt->execute([':id' => $userId]);
    $updated = $getStmt->fetch();

    ResponseHelper::success("Wallet recharged successfully! {$minutes} minutes added to your account.", [
        'available_minutes' => intval($updated['available_minutes']),
        'wallet_balance_inr' => floatval($updated['wallet_balance']),
        'currency_symbol' => '₹',
    ]);
} catch (PDOException $e) {
    ResponseHelper::error("Recharge transaction failed: " . $e->getMessage(), 500);
}
