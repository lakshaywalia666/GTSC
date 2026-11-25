<?php
declare(strict_types=1);
require_once __DIR__ . '/bootstrap.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    header('Allow: POST');
    send_json(['status' => 'error', 'message' => 'Method not allowed.'], 405);
}
require_admin_session();
$data = json_decode(file_get_contents('php://input'), true);
$reportNo = is_array($data) ? ($data['reportNo'] ?? null) : null;
$reportStatus = is_array($data) ? ($data['reportStatus'] ?? null) : null;
if (!is_string($reportNo) || trim($reportNo) === '' || strlen($reportNo) > 50 ||
    !is_string($reportStatus) || !in_array($reportStatus, ['active', 'revoked'], true)) {
    send_json(['status' => 'error', 'message' => 'Invalid status request.'], 400);
}
$reportNo = trim($reportNo);
$conn = db_connection();
$find = $conn->prepare('SELECT reportStatus FROM reports WHERE reportNo = ? LIMIT 1');
if (!$find) {
    send_json(['status' => 'error', 'message' => 'Unable to update status.'], 500);
}
$find->bind_param('s', $reportNo);
if (!$find->execute()) {
    send_json(['status' => 'error', 'message' => 'Unable to update status.'], 500);
}
$row = $find->get_result()->fetch_assoc();
$find->close();
if (!$row) {
    send_json(['status' => 'error', 'message' => 'Report not found.'], 404);
}
if ($row['reportStatus'] === $reportStatus) {
    $conn->close();
    send_json(['status' => 'success', 'reportStatus' => $reportStatus]);
}
$update = $conn->prepare('UPDATE reports SET reportStatus = ? WHERE reportNo = ?');
if (!$update) {
    send_json(['status' => 'error', 'message' => 'Unable to update status.'], 500);
}
$update->bind_param('ss', $reportStatus, $reportNo);
$saved = $update->execute();
$update->close();
$conn->close();
if (!$saved) {
    send_json(['status' => 'error', 'message' => 'Unable to update status.'], 500);
}
send_json(['status' => 'success', 'reportStatus' => $reportStatus]);
