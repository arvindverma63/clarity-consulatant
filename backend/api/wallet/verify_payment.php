<?php
/**
 * Verify a Razorpay payment and credit the wallet (idempotent).
 * Endpoint: POST /api/wallet/verify_payment.php
 * Body: { "razorpay_order_id", "razorpay_payment_id", "razorpay_signature" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/wallet_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$input     = ResponseHelper::getJsonInput();
$orderId   = trim($input['razorpay_order_id'] ?? '');
$paymentId = trim($input['razorpay_payment_id'] ?? '');
$signature = trim($input['razorpay_signature'] ?? '');

if ($orderId === '' || $paymentId === '' || $signature === '') {
    ResponseHelper::error("Missing payment details.", 422);
}

// 1. Signature check: HMAC_SHA256(order_id|payment_id, key_secret)
list(, $secret) = WalletHelper::razorpayKeys();
$expected = hash_hmac('sha256', $orderId . '|' . $paymentId, $secret);
if (!hash_equals($expected, $signature)) {
    ResponseHelper::error("Payment verification failed.", 400);
}

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}
WalletHelper::ensureSchema($conn, $db->getDriver());

try {
    $conn->beginTransaction();

    $stmt = $conn->prepare("SELECT * FROM wallet_orders WHERE razorpay_order_id = :oid AND user_id = :uid LIMIT 1"
        . ($db->getDriver() === 'mysql' ? " FOR UPDATE" : ""));
    $stmt->execute([':oid' => $orderId, ':uid' => $userId]);
    $order = $stmt->fetch();

    if (!$order) {
        $conn->rollBack();
        ResponseHelper::error("Order not found.", 404);
    }

    // 2. Credit only once.
    if ($order['status'] !== 'paid') {
        $conn->prepare("UPDATE wallet_orders SET status = 'paid', razorpay_payment_id = :pay, paid_at = CURRENT_TIMESTAMP WHERE id = :id")
             ->execute([':pay' => $paymentId, ':id' => $order['id']]);

        $conn->prepare("
            UPDATE users
            SET available_minutes = COALESCE(available_minutes, 0) + :mins,
                wallet_balance = COALESCE(wallet_balance, 0) + :amt
            WHERE id = :uid
        ")->execute([':mins' => $order['minutes'], ':amt' => $order['amount_inr'], ':uid' => $userId]);

        $conn->prepare("
            INSERT INTO wallet_transactions (user_id, type, amount_inr, minutes_added, description)
            VALUES (:uid, 'credit', :amt, :mins, :desc)
        ")->execute([
            ':uid'  => $userId,
            ':amt'  => $order['amount_inr'],
            ':mins' => $order['minutes'],
            ':desc' => "Purchased {$order['minutes']} minutes (Razorpay {$paymentId})",
        ]);
    }

    $conn->commit();

    $bal = $conn->prepare("SELECT available_minutes, wallet_balance FROM users WHERE id = :id");
    $bal->execute([':id' => $userId]);
    $row = $bal->fetch();

    ResponseHelper::success("Payment successful. {$order['minutes']} minutes added.", [
        'available_minutes'  => intval($row['available_minutes'] ?? 0),
        'wallet_balance_inr' => floatval($row['wallet_balance'] ?? 0),
        'minutes_added'      => intval($order['minutes']),
    ]);
} catch (PDOException $e) {
    if ($conn->inTransaction()) $conn->rollBack();
    ResponseHelper::error("Could not record payment: " . $e->getMessage(), 500);
}
