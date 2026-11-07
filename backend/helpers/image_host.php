<?php
/**
 * Hosts chat images. Uploads to imgbb (key in app_settings "imgbb_api_key"); if imgbb is not
 * configured or refuses the request, saves the image under backend/uploads/chat instead.
 */

require_once __DIR__ . '/settings.php';
require_once __DIR__ . '/response.php';

class ImageHost {
    const MAX_BYTES = 8 * 1024 * 1024; // decoded size
    const ALLOWED = [IMAGETYPE_JPEG => 'jpg', IMAGETYPE_PNG => 'png', IMAGETYPE_WEBP => 'webp', IMAGETYPE_GIF => 'gif'];

    /**
     * Validates base64 image data and uploads it.
     * @return array{url: string, width: int, height: int, host: string}
     */
    public static function uploadBase64($base64) {
        $base64 = preg_replace('/^data:image\/[\w+.-]+;base64,/', '', (string)$base64);
        $bytes = base64_decode($base64, true);
        if ($bytes === false || $bytes === '') {
            ResponseHelper::error("Invalid image data.", 422);
        }
        if (strlen($bytes) > self::MAX_BYTES) {
            ResponseHelper::error("Image is too large (max 8 MB).", 422);
        }
        $info = @getimagesizefromstring($bytes);
        if (!$info || !isset(self::ALLOWED[$info[2]])) {
            ResponseHelper::error("Only JPG, PNG, WEBP or GIF images can be sent.", 422);
        }
        $ext = self::ALLOWED[$info[2]];

        $url = self::toImgbb($bytes);
        $host = 'imgbb';
        if (!$url) {
            $url = self::toLocal($bytes, $ext);
            $host = 'local';
        }
        return ['url' => $url, 'width' => intval($info[0]), 'height' => intval($info[1]), 'host' => $host];
    }

    private static function toImgbb($bytes) {
        $key = AppSettings::get('imgbb_api_key');
        if (!$key) return null;
        $ch = curl_init('https://api.imgbb.com/1/upload?key=' . urlencode($key));
        curl_setopt_array($ch, [
            CURLOPT_POST           => true,
            CURLOPT_POSTFIELDS     => ['image' => base64_encode($bytes)],
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT        => 45,
        ]);
        $res = json_decode((string)curl_exec($ch), true);
        $code = curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);
        if ($code === 200 && !empty($res['data']['url'])) {
            return $res['data']['url'];
        }
        error_log('ImageHost: imgbb upload failed (' . $code . '): ' . json_encode($res['error'] ?? $res));
        return null;
    }

    private static function toLocal($bytes, $ext) {
        $dir = __DIR__ . '/../uploads/chat';
        if (!is_dir($dir)) {
            @mkdir($dir, 0755, true);
        }
        $name = 'img_' . gmdate('Ymd') . '_' . bin2hex(random_bytes(12)) . '.' . $ext;
        if (file_put_contents("$dir/$name", $bytes) === false) {
            ResponseHelper::error("Could not store the image.", 500);
        }
        $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https');
        $base = ($https ? 'https://' : 'http://') . ($_SERVER['HTTP_HOST'] ?? 'localhost');
        $script = $_SERVER['SCRIPT_NAME'] ?? '';
        $prefix = strpos($script, '/backend/') !== false ? substr($script, 0, strpos($script, '/backend/')) . '/backend' : '';
        return $base . $prefix . '/uploads/chat/' . $name;
    }
}
