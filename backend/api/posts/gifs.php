<?php
/**
 * GIF search for comments, through Giphy (key in app_settings "giphy_api_key", set in Admin -> API keys).
 * The key stays on the server. Without a key, "configured" is false and the app offers GIFs from the phone.
 * Endpoint: GET /api/posts/gifs.php?q=happy   (empty q = trending)
 */

require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_helper.php';
require_once __DIR__ . '/../../helpers/settings.php';
require_once __DIR__ . '/../../helpers/posts_helper.php';

ResponseHelper::initCors();
if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    ResponseHelper::error("Method Not Allowed. Use GET.", 405);
}

AuthHelper::requireAuth();

$key = trim((string)AppSettings::get('giphy_api_key', ''));
if ($key === '') {
    ResponseHelper::success("GIF search is not set up", ['configured' => false, 'gifs' => []]);
}

$q = mb_substr(trim((string)($_GET['q'] ?? '')), 0, 50);
$query = ['api_key' => $key, 'limit' => 30, 'rating' => 'pg-13', 'bundle' => 'messaging_non_clips'];
if ($q !== '') {
    $query['q'] = $q;
}
$url = 'https://api.giphy.com/v1/gifs/' . ($q !== '' ? 'search' : 'trending') . '?' . http_build_query($query);

$ch = curl_init($url);
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 12]);
$res = json_decode((string)curl_exec($ch), true);
$code = curl_getinfo($ch, CURLINFO_HTTP_CODE);
curl_close($ch);

if ($code !== 200 || !isset($res['data']) || !is_array($res['data'])) {
    error_log("gifs.php: Giphy request failed ($code)");
    ResponseHelper::error($code === 401 || $code === 403 ? "The Giphy API key was rejected." : "Could not load GIFs. Try again.", 502);
}

$gifs = [];
foreach ($res['data'] as $g) {
    $small = $g['images']['fixed_width'] ?? null;
    if (!$small || empty($small['url'])) continue;
    $full = $g['images']['downsized']['url'] ?? '';
    if (!PostsHelper::isGiphyUrl($full)) $full = $small['url'];
    if (!PostsHelper::isGiphyUrl($full)) continue;
    $gifs[] = [
        'id'          => (string)($g['id'] ?? ''),
        'preview_url' => $small['url'],
        'url'         => $full,
        'width'       => intval($small['width'] ?? 0),
        'height'      => intval($small['height'] ?? 0),
    ];
}

ResponseHelper::success("GIFs", ['configured' => true, 'gifs' => $gifs]);
