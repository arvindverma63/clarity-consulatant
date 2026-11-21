<?php
/**
 * Check application status by phone number.
 * GET /api/consultants/application_status.php?phone=9876543210
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';

ResponseHelper::initCors();

$phone = preg_replace('/\D/', '', $_GET['phone'] ?? '');
if (!preg_match('/^\d{10,15}$/', $phone)) {
    ResponseHelper::error('Valid phone number required.', 422);
}

$dbInstance = new Database();
$conn = $dbInstance->getConnection();
if (!$conn) ResponseHelper::error('Database unavailable.', 500);

try {
    $stmt = $conn->prepare("SELECT id, name, status, admin_note, submitted_at, reviewed_at
        FROM consultant_applications WHERE phone = :p ORDER BY submitted_at DESC LIMIT 1");
    $stmt->execute([':p' => $phone]);
    $app = $stmt->fetch();

    if (!$app) {
        ResponseHelper::success('No application found.', ['status' => 'not_found']);
    }

    ResponseHelper::success('Application found.', [
        'application_id' => (int)$app['id'],
        'name'           => $app['name'],
        'status'         => $app['status'],
        'admin_note'     => $app['admin_note'],
        'submitted_at'   => $app['submitted_at'],
        'reviewed_at'    => $app['reviewed_at'],
    ]);

} catch (PDOException $e) {
    ResponseHelper::error('Database error.', 500);
}
