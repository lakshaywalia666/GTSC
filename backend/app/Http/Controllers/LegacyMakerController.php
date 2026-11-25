<?php

namespace App\Http\Controllers;

use App\Models\GemReport;
use App\Services\LegacyReportImporter;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

class LegacyMakerController extends Controller
{
    public function page(string $file = 'maker.html'): BinaryFileResponse
    {
        $root = config('gtsc.legacy_path');
        abort_unless(is_string($root) && in_array($file, ['maker.html', 'index.html']) && is_file($root.'/'.$file), 404);

        return response()->file($root.'/'.$file, ['Content-Type' => 'text/html; charset=UTF-8', 'Cache-Control' => 'no-store'])->setPrivate();
    }

    public function authenticate(Request $request): JsonResponse
    {
        $data = json_decode($request->getContent(), true);
        $password = $data['password'] ?? null;
        $hash = config('gtsc.legacy_maker_password_hash');
        abort_unless(is_string($hash) && $hash !== '', 503, 'Login is unavailable.');
        abort_unless(is_string($password) && password_verify($password, $hash), 401, 'Incorrect password.');
        $request->session()->regenerate();
        $csrf = Str::random(64);
        $request->session()->put(['gtsc_authenticated' => true, 'gtsc_csrf' => $csrf]);

        return response()->json(['status' => 'success', 'csrfToken' => $csrf])->header('Cache-Control', 'no-store');
    }

    private function authorizeMaker(Request $request): void
    {
        abort_unless($request->session()->get('gtsc_authenticated'), 401, 'Please sign in again.');
        $token = $request->session()->get('gtsc_csrf');
        abort_unless(is_string($token) && hash_equals($token, $request->header('X-CSRF-Token', '')), 403, 'Invalid session token.');
    }

    public function save(Request $request, LegacyReportImporter $importer): JsonResponse
    {
        $this->authorizeMaker($request);
        abort_if(strlen($request->getContent()) > 12 * 1024 * 1024, 413, 'Report is too large.');
        $input = json_decode($request->getContent(), true);
        abort_unless(is_array($input), 400, 'Invalid report data.');
        $fields = ['reportNo', 'weight', 'species', 'variety', 'cut', 'dimensions', 'color', 'microscopic', 'gemImage', 'reportImage'];
        foreach ($fields as $field) {
            abort_unless(isset($input[$field]) && is_string($input[$field]), 400, 'Invalid report data.');
        }
        abort_unless(preg_match('~^data:image/jpeg;base64,~', $input['reportImage']) && ($input['gemImage'] === '' || preg_match('~^data:image/(?:png|jpeg);base64,~', $input['gemImage'])), 400, 'Invalid report data.');
        $data = array_intersect_key($input, array_flip([...$fields, 'reportDate']));
        abort_unless(! isset($data['reportDate']) || is_string($data['reportDate']), 400, 'Invalid report date.');
        try {
            [$prepared] = $importer->prepare($data);
            $number = $prepared['number'];
            DB::transaction(function () use ($importer, $data, $prepared, $number) {
                $existing = GemReport::number($number)->lockForUpdate()->first();
                $legacy = $importer->registered($number, true);
                abort_if($existing && ! $legacy, 409, 'This report belongs to the owner dashboard. Manage it there.');
                $values = array_intersect_key($data, array_flip(['weight', 'species', 'variety', 'cut', 'dimensions', 'color', 'microscopic', 'gemImage', 'reportImage']));
                $values['reportDate'] = $prepared['issued_at'] ?: ($legacy['reportDate'] ?? null);
                if ($legacy) {
                    DB::table('reports')->where('id', $legacy['id'])->update($values);
                } else {
                    DB::table('reports')->insert([...$values, 'reportNo' => $number, 'clarity' => '', 'reportPdf' => '', 'reportStatus' => 'active']);
                }
                $importer->synchronize($importer->registered($number, true), $existing);
            }, 3);
        } catch (ValidationException $error) {
            return response()->json(['status' => 'error', 'message' => $error->errors()['legacy'][0]], 400);
        }

        return response()->json(['status' => 'success', 'message' => 'Report saved successfully.'])->header('Cache-Control', 'no-store');
    }

    public function status(Request $request, LegacyReportImporter $importer): JsonResponse
    {
        $this->authorizeMaker($request);
        $input = json_decode($request->getContent(), true);
        $number = $input['reportNo'] ?? null;
        $status = $input['reportStatus'] ?? null;
        abort_unless(is_string($number) && trim($number) !== '' && strlen($number) <= 50 && in_array($status, ['active', 'revoked'], true), 400, 'Invalid status request.');
        DB::transaction(function () use ($importer, $number, $status) {
            $report = GemReport::number($number)->lockForUpdate()->first();
            $legacy = $importer->registered($number, true);
            abort_unless($legacy, 404, 'Report not found.');
            DB::table('reports')->where('id', $legacy['id'])->update(['reportStatus' => $status]);
            $legacy['reportStatus'] = $status;
            $importer->synchronize($legacy, $report);
        }, 3);

        return response()->json(['status' => 'success', 'reportStatus' => $status])->header('Cache-Control', 'no-store');
    }

    public function report(Request $request, LegacyReportImporter $importer, ReportController $reports): JsonResponse
    {
        $number = $request->query('id');
        abort_unless(is_string($number) && trim($number) !== '' && strlen($number) <= 50, 400, 'Invalid report ID.');
        $report = $importer->resolve($number);
        if (! $report || ! in_array($report->status, ['active', 'revoked'])) {
            return response()->json(['status' => 'error', 'message' => 'Report not found.'], 404)->header('Cache-Control', 'no-store');
        }
        $legacy = $importer->registered($number);
        if ($legacy) {
            $data = array_intersect_key($legacy, array_flip(['reportNo', 'reportDate', 'reportStatus', 'weight', 'species', 'variety', 'cut', 'dimensions', 'color', 'clarity', 'microscopic', 'gemImage', 'reportImage', 'reportPdf']));
        } else {
            $data = ['reportNo' => $report->number, 'reportDate' => $report->issued_at?->format('Y-m-d'), 'reportStatus' => $report->status, ...$report->only(['weight', 'species', 'variety', 'cut', 'dimensions', 'color']), 'clarity' => '', 'microscopic' => $report->comments, 'gemImage' => '', 'reportImage' => '', 'reportPdf' => ''];
            if ($report->status === 'active') {
                foreach (['image_path' => 'gemImage', 'certificate_path' => 'reportImage', 'pdf_path' => 'reportPdf'] as $path => $field) {
                    if ($report->$path && Storage::disk('local')->exists($report->$path)) {
                        $mime = Storage::disk('local')->mimeType($report->$path);
                        $data[$field] = 'data:'.$mime.';base64,'.base64_encode(Storage::disk('local')->get($report->$path));
                    }
                }
            }
        }
        if ($report->status !== 'active') {
            $data['reportImage'] = '';
            $data['reportPdf'] = '';
        }
        $data['certificateUrl'] = $reports->publicData($report)['certificate_url'];

        return response()->json(['status' => 'success', 'data' => $data])->header('Cache-Control', 'no-store');
    }
}
