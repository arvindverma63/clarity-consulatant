<?php
/**
 * Delete the signed-in user's account.
 * Endpoint: POST /api/users/delete_account.php
 * Auth: Bearer token
 * Body: { "confirm": "DELETE" }
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/account_deletion_helper.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error("Method Not Allowed. Use POST.", 405);
}

$auth = AuthHelper::requireAuth();
$userId = intval($auth['sub']);

$input = ResponseHelper::getJsonInput();
if (($input['confirm'] ?? '') !== 'DELETE') {
    ResponseHelper::error('Confirmation missing. Send {"confirm": "DELETE"}.', 422);
}

$db = new Database();
$conn = $db->getConnection();
if (!$conn) {
    ResponseHelper::error("Database connection unavailable", 500);
}

try {
    AccountDeletionHelper::deleteAccount($conn, $userId);
    ResponseHelper::success("Your account has been deleted.");
} catch (AccountDeletionBlocked $e) {
    ResponseHelper::error($e->getMessage(), 409);
} catch (Throwable $e) {
    error_log('Account deletion failed for user ' . $userId . ': ' . $e->getMessage());
    ResponseHelper::error("We couldn't delete your account right now. Please try again or contact support@anktalks.in.", 500);
}
