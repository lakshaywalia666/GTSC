<?php
declare(strict_types=1);
require_once __DIR__ . '/bootstrap.php';

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    header('Allow: GET');
    send_json(['status' => 'error', 'message' => 'Method not allowed.'], 405);
}
$reportId = $_GET['id'] ?? null;
if (!is_string($reportId) || trim($reportId) === '' || strlen($reportId) > 50) {
    send_json(['status' => 'error', 'message' => 'Invalid report ID.'], 400);
}
$reportId = trim($reportId);

$conn = db_connection();
$stmt = $conn->prepare(
    'SELECT reportNo, reportDate, reportStatus, weight, species, variety, cut, dimensions, color, clarity, '
    . 'microscopic, gemImage, reportImage, reportPdf FROM reports WHERE reportNo = ? LIMIT 1'
);
if (!$stmt) {
    send_json(['status' => 'error', 'message' => 'Unable to load report.'], 500);
}
$stmt->bind_param('s', $reportId);
if (!$stmt->execute()) {
    send_json(['status' => 'error', 'message' => 'Unable to load report.'], 500);
}
$result = $stmt->get_result();
if (!$result) {
    send_json(['status' => 'error', 'message' => 'Unable to load report.'], 500);
}
$row = $result->fetch_assoc();
$stmt->close();
$conn->close();
if (!$row) {
    send_json(['status' => 'error', 'message' => 'Report not found.'], 404);
}
if ($row['reportStatus'] !== 'active') {
    $row['reportImage'] = '';
    $row['reportPdf'] = '';
}
send_json(['status' => 'success', 'data' => $row]);
