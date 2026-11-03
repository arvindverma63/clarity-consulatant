<?php
/**
 * Clarity API Root & Documentation Endpoint
 */

require_once __DIR__ . '/helpers/response.php';
require_once __DIR__ . '/config/database.php';

ResponseHelper::initCors();

// If requested via browser with ?docs or ?html, redirect directly to Swagger UI
if (isset($_GET['docs']) || isset($_GET['swagger'])) {
    header("Location: swagger/index.php");
    exit();
}

$db = new Database();
$conn = $db->getConnection();
$dbStatus = ($conn !== null) ? "Connected" : "Disconnected (Check credentials / Remote MySQL access)";

ResponseHelper::json([
    "platform"      => "Clarity Consultant Video Calling API",
    "version"       => "1.0.0",
    "db_status"     => $dbStatus,
    "swagger_ui"    => "/swagger/index.php",
    "openapi_spec"  => "/swagger/openapi.json",
    "endpoints"     => [
        "docs" => [
            "GET  /swagger/index.php"     => "Interactive Swagger UI (Try out endpoints in browser)",
            "GET  /swagger/openapi.json"  => "OpenAPI 3.0 Specification JSON"
        ],
        "auth" => [
            "POST /api/auth/register.php" => "Register new user or consultant",
            "POST /api/auth/login.php"    => "Login with email & password",
            "GET  /api/auth/me.php"       => "Get current authenticated profile"
        ],
        "consultants" => [
            "GET  /api/consultants/index.php" => "List consultants (?category=...&search=...&is_online=1)",
            "GET  /api/consultants/detail.php" => "Get consultant profile & reviews (?id=...)"
        ],
        "calls" => [
            "POST /api/calls/initiate.php" => "Start new video call { receiver_id, call_type }",
            "POST /api/calls/respond.php"  => "Accept or decline incoming call { room_id, action }",
            "GET  /api/calls/status.php"   => "Check call status or poll incoming calls (?check_incoming=1)",
            "POST /api/calls/signal.php"   => "Send WebRTC SDP / ICE signals",
            "GET  /api/calls/signal.php"   => "Poll WebRTC signals (?room_id=...)",
            "POST /api/calls/end.php"      => "Hang up & calculate session cost { room_id }",
            "GET  /api/calls/history.php"  => "User's past call records"
        ],
        "setup" => [
            "GET  /setup_db.php" => "Execute schema migrations and insert sample seed data"
        ]
    ]
]);
