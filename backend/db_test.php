<?php
header('Content-Type: text/plain');

echo "Available PDO Drivers: " . implode(', ', PDO::getAvailableDrivers()) . "\n\n";

$dbname = 'u527601478_clarity';
$user = 'u527601478_clarity';
$pass = 'Test@102030';

$hosts = ['localhost', '127.0.0.1', 'srv2109.hstgr.io'];

foreach ($hosts as $h) {
    echo "Testing host: $h ...\n";
    try {
        $dsn = "mysql:host=$h;dbname=$dbname;charset=utf8mb4";
        $pdo = new PDO($dsn, $user, $pass, [
            PDO::ATTR_TIMEOUT => 3,
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION
        ]);
        echo " -> SUCCESS: Connected to $h!\n";
        
        // Check tables
        $tables = $pdo->query("SHOW TABLES")->fetchAll(PDO::FETCH_COLUMN);
        echo " -> Tables found: " . implode(', ', $tables) . "\n\n";
    } catch (PDOException $e) {
        echo " -> FAILED: " . $e->getMessage() . "\n\n";
    }
}

