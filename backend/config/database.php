<?php
/**
 * Database Configuration & Connection Handler
 * Clarity Consultant Video Calling Platform
 */

class Database {
    private $host;
    private $db_name;
    private $username;
    private $password;
    private $charset;
    private $conn = null;

    public function __construct() {
        // When deployed on Hostinger server, MySQL is local ('localhost').
        // When connecting remotely from outside Hostinger, 'srv2109.hstgr.io' is used.
        $isWebServer = isset($_SERVER['HTTP_HOST']) || isset($_SERVER['SERVER_NAME']);
        $defaultHost = $isWebServer ? 'localhost' : 'srv2109.hstgr.io';

        $this->host = getenv('DB_HOST') ?: $defaultHost;
        $this->db_name = getenv('DB_NAME') ?: 'u527601478_clarity';
        $this->username = getenv('DB_USER') ?: 'u527601478_clarity';
        $this->password = getenv('DB_PASS') ?: 'Test@102030';
        $this->charset = 'utf8mb4';
    }

    public function getConnection() {
        if ($this->conn !== null) {
            return $this->conn;
        }

        $hostsToTry = array_unique([$this->host, 'localhost', '127.0.0.1', 'srv2109.hstgr.io']);
        $options = [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
            PDO::ATTR_TIMEOUT            => 3,
        ];

        foreach ($hostsToTry as $hostCandidate) {
            try {
                $dsn = "mysql:host={$hostCandidate};dbname={$this->db_name};charset={$this->charset}";
                $this->conn = new PDO($dsn, $this->username, $this->password, $options);
                $this->host = $hostCandidate;
                return $this->conn;
            } catch (PDOException $e) {
                // Try next candidate
                continue;
            }
        }

        error_log("Database Connection Error: All host candidates failed.");
        return null;
    }
}
