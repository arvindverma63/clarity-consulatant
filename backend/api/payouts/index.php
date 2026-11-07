<?php
/**
 * Consultant earnings + payout requests.
 * GET  /api/payouts/index.php  -> { balance, requests[] }
 * POST /api/payouts/index.php  { "amount_inr": 500, "method": "upi"|"bank", "account_details": "name@okaxis" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/payout_helper.php';

ResponseHelper::initCors();

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);
if (($auth['role'] ?? '') !== 'consultant') {
    ResponseHelper::error("Payouts are only available to consultants.", 403);
}

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    PayoutHelper::ensureSchema($conn, $db->getDriver());

    if ($_SERVER['REQUEST_METHOD'] === 'POST') {
        $input = ResponseHelper::getJsonInput();
        $amount = round(floatval($input['amount_inr'] ?? 0), 2);
        $method = strtolower(trim($input['method'] ?? ''));
        $details = trim((string)($input['account_details'] ?? ''));

        if (!in_array($method, ['upi', 'bank'], true)) {
            ResponseHelper::error("Choose UPI or bank transfer.", 422);
        }
        if ($method === 'upi' && !preg_match('/^[\w.\-]{2,}@[a-zA-Z][\w]{1,}$/', $details)) {
            ResponseHelper::error("Enter a valid UPI ID, for example name@okaxis.", 422);
        }
        if ($method === 'bank' && (mb_strlen($details) < 8 || mb_strlen($details) > 255)) {
            ResponseHelper::error("Enter account holder name, account number and IFSC.", 422);
        }
        if ($amount < PayoutHelper::MIN_AMOUNT) {
            ResponseHelper::error("Minimum payout is ₹" . PayoutHelper::MIN_AMOUNT . ".", 422);
        }

        $conn->beginTransaction();
        $balance = PayoutHelper::balance($conn, $userId);
        if ($amount > $balance['available']) {
            $conn->rollBack();
            ResponseHelper::error("You can request up to ₹" . number_format($balance['available'], 2) . ".", 422);
        }
        $conn->prepare("INSERT INTO payout_requests (consultant_id, amount_inr, method, account_details, status, created_at)
                        VALUES (:c, :a, :m, :d, 'pending', :t)")
             ->execute([':c' => $userId, ':a' => $amount, ':m' => $method, ':d' => $details, ':t' => gmdate('Y-m-d H:i:s')]);
        $conn->commit();
    } elseif ($_SERVER['REQUEST_METHOD'] !== 'GET') {
        ResponseHelper::error("Method Not Allowed.", 405);
    }

    $list = $conn->prepare("SELECT * FROM payout_requests WHERE consultant_id = :c ORDER BY id DESC LIMIT 50");
    $list->execute([':c' => $userId]);

    ResponseHelper::success(
        $_SERVER['REQUEST_METHOD'] === 'POST' ? "Payout requested" : "Payouts",
        [
            'balance'    => PayoutHelper::balance($conn, $userId),
            'min_amount' => PayoutHelper::MIN_AMOUNT,
            'requests'   => array_map(['PayoutHelper', 'toApi'], $list->fetchAll()),
        ],
        $_SERVER['REQUEST_METHOD'] === 'POST' ? 201 : 200
    );
} catch (PDOException $e) {
    if ($conn->inTransaction()) $conn->rollBack();
    ResponseHelper::error("Payout error: " . $e->getMessage(), 500);
}
