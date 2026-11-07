<?php
/**
 * Wallet Deduct Call Minutes API
 * Endpoint: POST /api/wallet/deduct.php
 * Accepts: { "room_id": "...", "duration_seconds": 180, "consultant_id": 2 }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$authUser = AuthHelper::requireAuth();
$callerId = intval($authUser['sub']); // token stores the user id in "sub"

$input = ResponseHelper::getJsonInput();
$roomId = trim($input['room_id'] ?? '');
$durationSeconds = intval($input['duration_seconds'] ?? 0);
$consultantId = intval($input['consultant_id'] ?? 0);

if ($durationSeconds <= 0) {
    ResponseHelper::success("No call time elapsed", ['deducted_minutes' => 0]);
}

$minutesSpent = max(1, intval(ceil($durationSeconds / 60)));

$dbInstance = new Database();
$conn = $dbInstance->getConnection();

if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    // Deduct minutes from caller
    $deductStmt = $conn->prepare("
        UPDATE users 
        SET available_minutes = CASE 
            WHEN available_minutes >= :mins THEN available_minutes - :mins 
            ELSE 0 
        END
        WHERE id = :id
    ");
    $deductStmt->execute([':mins' => $minutesSpent, ':id' => $callerId]);

    // Record caller transaction
    $txStmt = $conn->prepare("
        INSERT INTO wallet_transactions (user_id, type, amount_inr, minutes_added, description)
        VALUES (:user_id, 'debit', 0.00, :mins, :desc)
    ");
    $txStmt->execute([
        ':user_id' => $callerId,
        ':mins'    => $minutesSpent,
        ':desc'    => "Call session: {$minutesSpent} minutes deducted for consultation",
    ]);

    // Fetch caller remaining minutes
    $balStmt = $conn->prepare("SELECT available_minutes, wallet_balance FROM users WHERE id = :id");
    $balStmt->execute([':id' => $callerId]);
    $callerData = $balStmt->fetch();

    ResponseHelper::success("Minutes deducted successfully", [
        'deducted_minutes' => $minutesSpent,
        'remaining_minutes' => intval($callerData['available_minutes'] ?? 0),
        'currency_symbol' => '₹',
    ]);
} catch (PDOException $e) {
    ResponseHelper::error("Failed to deduct call minutes: " . $e->getMessage(), 500);
}
