<?php
/**
 * Create a Razorpay order for a minutes package.
 * Endpoint: POST /api/wallet/create_order.php
 * Body: { "package_id": "pack_30" }
 * Returns: { order_id, amount (paise), currency, key_id, package }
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

$input = ResponseHelper::getJsonInput();
$package = WalletHelper::findPackage(trim($input['package_id'] ?? ''));
if (!$package) {
    ResponseHelper::error("Unknown package.", 422);
}

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}
WalletHelper::ensureSchema($conn, $db->getDriver());

$amountPaise = intval(round($package['price_inr'] * 100));
list($status, $order) = WalletHelper::razorpayPost('orders', [
    'amount'   => $amountPaise,
    'currency' => 'INR',
    'receipt'  => 'u' . $userId . '_' . time(),
    'notes'    => ['user_id' => (string)$userId, 'package_id' => $package['id']],
]);

if ($status < 200 || $status >= 300 || empty($order['id'])) {
    $msg = $order['error']['description'] ?? 'Could not create payment order.';
    ResponseHelper::error($msg, 502);
}

try {
    $conn->prepare("
        INSERT INTO wallet_orders (razorpay_order_id, user_id, package_id, minutes, amount_inr, status)
        VALUES (:oid, :uid, :pid, :mins, :amt, 'created')
    ")->execute([
        ':oid'  => $order['id'],
        ':uid'  => $userId,
        ':pid'  => $package['id'],
        ':mins' => $package['minutes'],
        ':amt'  => $package['price_inr'],
    ]);
} catch (PDOException $e) {
    ResponseHelper::error("Could not save order: " . $e->getMessage(), 500);
}

list($keyId) = WalletHelper::razorpayKeys();
ResponseHelper::success("Order created", [
    'order_id' => $order['id'],
    'amount'   => $amountPaise,
    'currency' => 'INR',
    'key_id'   => $keyId,
    'package'  => $package,
]);
