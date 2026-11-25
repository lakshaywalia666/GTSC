<?php
declare(strict_types=1);
require_once __DIR__ . '/bootstrap.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    header('Allow: POST');
    send_json(['status' => 'error', 'message' => 'Method not allowed.'], 405);
}

start_admin_session();
$data = json_decode(file_get_contents('php://input'), true);
$password = is_array($data) && isset($data['password']) && is_string($data['password'])
    ? $data['password'] : '';
$passwordHash = config_value('GTSC_MAKER_PASSWORD_HASH');

if ($passwordHash === false || $passwordHash === '') {
    send_json(['status' => 'error', 'message' => 'Login is unavailable.'], 503);
}
if ($password === '' || !password_verify($password, $passwordHash)) {
    send_json(['status' => 'error', 'message' => 'Incorrect password.'], 401);
}

session_regenerate_id(true);
$_SESSION['gtsc_authenticated'] = true;
$_SESSION['gtsc_csrf'] = bin2hex(random_bytes(32));
send_json(['status' => 'success', 'csrfToken' => $_SESSION['gtsc_csrf']]);
