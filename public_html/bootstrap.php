<?php
declare(strict_types=1);

function send_json(array $body, int $status = 200): void
{
    http_response_code($status);
    header('Content-Type: application/json; charset=UTF-8');
    header('Cache-Control: no-store');
    echo json_encode($body);
    exit;
}

function start_admin_session(): void
{
    ini_set('session.use_strict_mode', '1');
    session_set_cookie_params([
        'httponly' => true,
        'secure' => true,
        'samesite' => 'Strict',
        'path' => '/',
    ]);
    session_start();
}

function require_admin_session(): void
{
    start_admin_session();
    if (empty($_SESSION['gtsc_authenticated']) || empty($_SESSION['gtsc_csrf'])) {
        send_json(['status' => 'error', 'message' => 'Please sign in again.'], 401);
    }
    $csrf = $_SERVER['HTTP_X_CSRF_TOKEN'] ?? '';
    if (!is_string($csrf) || !hash_equals($_SESSION['gtsc_csrf'], $csrf)) {
        send_json(['status' => 'error', 'message' => 'Invalid session token.'], 403);
    }
}

function config_value(string $name)
{
    static $private = null;
    if ($private === null) {
        $file = dirname(__DIR__) . '/gtsc-private.php';
        $private = is_file($file) ? require $file : [];
        if (!is_array($private)) {
            $private = [];
        }
    }
    $environment = getenv($name);
    return $environment !== false ? $environment : ($private[$name] ?? false);
}

function db_connection(): mysqli
{
    $host = config_value('GTSC_DB_HOST') ?: 'localhost';
    $user = config_value('GTSC_DB_USER');
    $password = config_value('GTSC_DB_PASSWORD');
    $database = config_value('GTSC_DB_NAME');

    if ($user === false || $password === false || $database === false) {
        send_json(['status' => 'error', 'message' => 'Database configuration is unavailable.'], 503);
    }

    mysqli_report(MYSQLI_REPORT_OFF);
    $connection = new mysqli($host, $user, $password, $database);
    if ($connection->connect_errno || !$connection->set_charset('utf8mb4')) {
        send_json(['status' => 'error', 'message' => 'Database connection failed.'], 503);
    }
    return $connection;
}
