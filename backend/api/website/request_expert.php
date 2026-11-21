<?php
/**
 * Expert Request — from landing page
 * POST /api/website/request_expert.php
 * Body JSON: name, phone, email, category, language, message, preferred_slot
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error('Method Not Allowed', 405);
}

$raw  = file_get_contents('php://input');
$body = json_decode($raw, true);
if (!$body) ResponseHelper::error('Invalid JSON body.', 400);

$name     = trim($body['name']           ?? '');
$phone    = preg_replace('/\D/', '', $body['phone'] ?? '');
$email    = strtolower(trim($body['email'] ?? ''));
$category = trim($body['category']       ?? '');
$language = trim($body['language']       ?? '');
$message  = trim($body['message']        ?? '');
$slot     = trim($body['preferred_slot'] ?? '');

// Validate
$errors = [];
if (mb_strlen($name) < 2)                                              $errors[] = 'Name is required.';
if (!preg_match('/^[6-9]\d{9}$/', $phone))                            $errors[] = 'Valid 10-digit mobile number required.';
if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL))       $errors[] = 'Invalid email address.';
if (empty($category))                                                   $errors[] = 'Please select a category.';
if (mb_strlen($message) < 10)                                          $errors[] = 'Message must be at least 10 characters.';

if (!empty($errors)) ResponseHelper::error(implode(' ', $errors), 422);

$dbInstance = new Database();
$conn = $dbInstance->getConnection();
if (!$conn) ResponseHelper::error('Database unavailable.', 500);

try {
    $conn->exec("CREATE TABLE IF NOT EXISTS expert_requests (
        id             INT AUTO_INCREMENT PRIMARY KEY,
        name           VARCHAR(150)  NOT NULL,
        phone          VARCHAR(15)   NOT NULL,
        email          VARCHAR(200),
        category       VARCHAR(100)  NOT NULL,
        language       VARCHAR(100),
        message        TEXT          NOT NULL,
        preferred_slot VARCHAR(100),
        status         VARCHAR(30)   NOT NULL DEFAULT 'new',
        admin_note     TEXT,
        created_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
        INDEX idx_status   (status),
        INDEX idx_category (category)
    )");

    $stmt = $conn->prepare("INSERT INTO expert_requests
        (name, phone, email, category, language, message, preferred_slot)
        VALUES (:n, :p, :e, :c, :l, :m, :s)");
    $stmt->execute([
        ':n' => $name,
        ':p' => $phone,
        ':e' => $email !== '' ? $email : null,
        ':c' => $category,
        ':l' => $language !== '' ? $language : null,
        ':m' => $message,
        ':s' => $slot !== '' ? $slot : null,
    ]);

    ResponseHelper::success('Request received. We will contact you within 2 hours.', [
        'request_id' => (int)$conn->lastInsertId(),
    ]);

} catch (PDOException $e) {
    ResponseHelper::error('Database error.', 500);
}
