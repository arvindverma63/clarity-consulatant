<?php
/**
 * Minimal .env loader. Reads backend/.env (gitignored) once, falls back to real env vars.
 */

class Env {
    private static $values = null;

    public static function get($key, $default = null) {
        if (self::$values === null) {
            self::$values = [];
            $file = __DIR__ . '/../.env';
            if (is_readable($file)) {
                foreach (file($file, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) as $line) {
                    $line = trim($line);
                    if ($line === '' || $line[0] === '#' || strpos($line, '=') === false) continue;
                    list($k, $v) = explode('=', $line, 2);
                    self::$values[trim($k)] = trim(trim($v), "\"'");
                }
            }
        }
        if (array_key_exists($key, self::$values)) return self::$values[$key];
        $fromEnv = getenv($key);
        return $fromEnv !== false ? $fromEnv : $default;
    }
}
