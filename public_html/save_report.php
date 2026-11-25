<?php
declare(strict_types=1);
require_once __DIR__ . '/bootstrap.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    header('Allow: POST');
    send_json(['status' => 'error', 'message' => 'Method not allowed.'], 405);
}

require_admin_session();

$input = fopen('php://input', 'rb');
$raw = $input ? stream_get_contents($input, 12 * 1024 * 1024 + 1) : false;
if ($input) {
    fclose($input);
}
if ($raw === false || strlen($raw) > 12 * 1024 * 1024) {
    send_json(['status' => 'error', 'message' => 'Report is too large.'], 413);
}
$data = json_decode($raw, true);
$fields = ['reportNo', 'weight', 'species', 'variety', 'cut', 'dimensions', 'color', 'microscopic', 'gemImage', 'reportImage'];
if (!is_array($data)) {
    send_json(['status' => 'error', 'message' => 'Invalid report data.'], 400);
}
foreach ($fields as $field) {
    if (!isset($data[$field]) || !is_string($data[$field])) {
        send_json(['status' => 'error', 'message' => 'Invalid report data.'], 400);
    }
}
if (trim($data['reportNo']) === '' || strlen($data['reportNo']) > 50 ||
    !preg_match('/^data:image\/jpeg;base64,/', $data['reportImage']) ||
    ($data['gemImage'] !== '' && !preg_match('/^data:image\/(?:png|jpeg);base64,/', $data['gemImage']))) {
    send_json(['status' => 'error', 'message' => 'Invalid report data.'], 400);
}
$rawDate = $data['reportDate'] ?? '';
if (!is_string($rawDate)) {
    send_json(['status' => 'error', 'message' => 'Invalid report date.'], 400);
}
$rawDate = trim($rawDate);
$reportDate = null;
if ($rawDate !== '') {
    if (preg_match('/^(\d{1,2})[.\/-](\d{1,2})[.\/-](\d{4})$/', $rawDate, $parts)) {
        $day = (int)$parts[1];
        $month = (int)$parts[2];
        $year = (int)$parts[3];
    } elseif (preg_match('/^(\d{4})-(\d{2})-(\d{2})$/', $rawDate, $parts)) {
        $year = (int)$parts[1];
        $month = (int)$parts[2];
        $day = (int)$parts[3];
    } else {
        send_json(['status' => 'error', 'message' => 'Use DD.MM.YYYY for the report date.'], 400);
    }
    if (!checkdate($month, $day, $year)) {
        send_json(['status' => 'error', 'message' => 'Invalid report date.'], 400);
    }
    $reportDate = sprintf('%04d-%02d-%02d', $year, $month, $day);
}

$conn = db_connection();
$stmt = $conn->prepare(
    'INSERT INTO reports (reportNo, weight, species, variety, cut, dimensions, color, clarity, microscopic, gemImage, reportImage, reportPdf, reportDate) '
    . 'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) '
    . 'ON DUPLICATE KEY UPDATE weight=VALUES(weight), species=VALUES(species), variety=VALUES(variety), '
    . 'cut=VALUES(cut), dimensions=VALUES(dimensions), color=VALUES(color), '
    . 'microscopic=VALUES(microscopic), gemImage=VALUES(gemImage), reportImage=VALUES(reportImage), '
    . 'reportDate=COALESCE(VALUES(reportDate), reportDate)'
);
if (!$stmt) {
    send_json(['status' => 'error', 'message' => 'Unable to save report.'], 500);
}
$clarity = '';
$reportPdf = '';
$stmt->bind_param(
    'sssssssssssss',
    $data['reportNo'], $data['weight'], $data['species'], $data['variety'],
    $data['cut'], $data['dimensions'], $data['color'], $clarity,
    $data['microscopic'], $data['gemImage'], $data['reportImage'], $reportPdf, $reportDate
);
$saved = $stmt->execute();
$stmt->close();
$conn->close();
if (!$saved) {
    send_json(['status' => 'error', 'message' => 'Unable to save report.'], 500);
}
send_json(['status' => 'success', 'message' => 'Report saved successfully.']);
