<?php
/**
 * Dynamic OpenAPI Generator using zircote/swagger-php
 * CLI: php backend/swagger/generate.php
 * Web: http://your-server/backend/swagger/generate.php
 */

require_once __DIR__ . '/../vendor/autoload.php';

header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json; charset=UTF-8");

try {
    $openapi = \OpenApi\Generator::scan([
        __DIR__ . '/../docs_meta',
        __DIR__ . '/../api',
    ]);

    $json = $openapi->toJson();

    // Cache to openapi.json file
    file_put_contents(__DIR__ . '/openapi.json', $json);

    if (php_sapi_name() === 'cli') {
        echo "[SUCCESS] Generated openapi.json successfully using zircote/swagger-php!\n";
    } else {
        echo $json;
    }
} catch (\Exception $e) {
    // If scanning encountered an issue, fallback to existing static openapi.json
    if (file_exists(__DIR__ . '/openapi.json')) {
        echo file_get_contents(__DIR__ . '/openapi.json');
    } else {
        http_response_code(500);
        echo json_encode(["error" => $e->getMessage()]);
    }
}
