<?php
/**
 * Consultant Self-Registration
 * POST /api/consultants/apply.php  (multipart/form-data)
 * Fields: name, email, phone, aadhar_number, title, category, bio,
 *         hourly_rate, experience_years, languages
 * File:   selfie (image/*)
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';

ResponseHelper::initCors();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    ResponseHelper::error('Method Not Allowed', 405);
}

$name       = trim($_POST['name']            ?? '');
$email      = strtolower(trim($_POST['email'] ?? ''));
$phone      = preg_replace('/\D/', '', $_POST['phone'] ?? '');
$aadhar     = preg_replace('/\D/', '', $_POST['aadhar_number'] ?? '');
$title      = trim($_POST['title']           ?? '');
$category   = trim($_POST['category']        ?? '');
$bio        = trim($_POST['bio']             ?? '');
$rate       = floatval($_POST['hourly_rate'] ?? 0);
$expYears   = intval($_POST['experience_years'] ?? 0);
$languages  = trim($_POST['languages']       ?? '');

// Validate
$errors = [];
if (mb_strlen($name) < 2)      $errors[] = 'Full name is required.';
if (!filter_var($email, FILTER_VALIDATE_EMAIL)) $errors[] = 'Valid email is required.';
if (!preg_match('/^[6-9]\d{9}$/', $phone))      $errors[] = 'Valid 10-digit Indian mobile number is required.';
if ($aadhar !== '' && strlen($aadhar) !== 12)   $errors[] = 'Aadhar number must be 12 digits.';
if ($rate < 1)                                  $errors[] = 'Hourly rate must be at least ₹1.';

if (!empty($errors)) ResponseHelper::error(implode(' ', $errors), 422);

// Selfie upload
$selfiePath = null;
if (isset($_FILES['selfie']) && $_FILES['selfie']['error'] === UPLOAD_ERR_OK) {
    $ext  = strtolower(pathinfo($_FILES['selfie']['name'], PATHINFO_EXTENSION));
    $allowed = ['jpg', 'jpeg', 'png', 'webp'];
    if (!in_array($ext, $allowed, true)) {
        ResponseHelper::error('Selfie must be a JPG, PNG or WebP image.', 422);
    }
    $dir = __DIR__ . '/../../../uploads/applications/selfies/';
    if (!is_dir($dir)) mkdir($dir, 0755, true);
    $filename = uniqid('selfie_', true) . '.' . $ext;
    if (move_uploaded_file($_FILES['selfie']['tmp_name'], $dir . $filename)) {
        $selfiePath = 'uploads/applications/selfies/' . $filename;
    }
}

$dbInstance = new Database();
$conn = $dbInstance->getConnection();
if (!$conn) ResponseHelper::error('Database unavailable.', 500);

try {
    $conn->exec("CREATE TABLE IF NOT EXISTS consultant_applications (
        id               INT AUTO_INCREMENT PRIMARY KEY,
        name             VARCHAR(150)    NOT NULL,
        email            VARCHAR(200)    NOT NULL,
        phone            VARCHAR(15)     NOT NULL,
        aadhar_number    VARCHAR(16),
        title            VARCHAR(200),
        category         VARCHAR(100),
        bio              TEXT,
        hourly_rate      DECIMAL(10,2)   NOT NULL DEFAULT 50,
        experience_years INT             NOT NULL DEFAULT 0,
        languages        VARCHAR(255),
        selfie_path      VARCHAR(255),
        status           VARCHAR(20)     NOT NULL DEFAULT 'pending',
        admin_note       TEXT,
        submitted_at     DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
        reviewed_at      DATETIME,
        user_id          INT,
        INDEX idx_phone  (phone),
        INDEX idx_status (status)
    )");

    // Check for duplicate phone in pending/approved apps
    $dup = $conn->prepare("SELECT id, status FROM consultant_applications WHERE phone = :p ORDER BY submitted_at DESC LIMIT 1");
    $dup->execute([':p' => $phone]);
    $existing = $dup->fetch();
    if ($existing) {
        if ($existing['status'] === 'pending') ResponseHelper::error('An application from this number is already under review.', 409);
        if ($existing['status'] === 'approved') ResponseHelper::error('This number is already approved as a consultant.', 409);
        // rejected → allow re-apply
    }

    $stmt = $conn->prepare("INSERT INTO consultant_applications
        (name, email, phone, aadhar_number, title, category, bio, hourly_rate, experience_years, languages, selfie_path)
        VALUES (:n, :e, :p, :a, :t, :c, :b, :r, :x, :l, :s)");
    $stmt->execute([
        ':n' => $name, ':e' => $email, ':p' => $phone,
        ':a' => $aadhar !== '' ? $aadhar : null,
        ':t' => $title, ':c' => $category, ':b' => $bio,
        ':r' => $rate, ':x' => $expYears, ':l' => $languages,
        ':s' => $selfiePath,
    ]);
    $appId = $conn->lastInsertId();

    ResponseHelper::success('Application submitted. You will be notified once reviewed.', [
        'application_id' => (int)$appId,
        'status'         => 'pending',
    ]);

} catch (PDOException $e) {
    ResponseHelper::error('Database error: ' . $e->getMessage(), 500);
}
