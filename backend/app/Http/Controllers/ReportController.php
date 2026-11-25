<?php

namespace App\Http\Controllers;

use App\Models\GemReport;
use App\Services\LegacyReportImporter;
use App\Support\Demo;
use Dompdf\Dompdf;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

class ReportController extends Controller
{
    private function report(string $number): GemReport
    {
        $report = app(LegacyReportImporter::class)->resolve($number);
        abort_unless($report, 404);

        return $report;
    }

    public function find(Request $request)
    {
        $data = $request->validate(['number' => 'required|string|max:50']);

        return $this->lookup($data['number']);
    }

    public function download(Request $request)
    {
        $data = $request->validate(['number' => 'required|string|max:50']);

        return $this->pdf($data['number']);
    }

    public function downloadImage(Request $request)
    {
        $data = $request->validate(['number' => 'required|string|max:50']);

        return $this->certificate($data['number']);
    }

    public function lookup(string $number)
    {
        abort_if(strlen($number) > 50, 422, 'Invalid report number.');
        $r = $this->report($number);
        abort_unless(in_array($r->status, ['active', 'revoked']), 404);

        return ['data' => $this->publicData($r)];
    }

    public function index(Request $request)
    {
        $userId = $request->user()->id;

        return ['data' => GemReport::where(fn ($q) => $q->where('user_id', $userId)->orWhereIn('id', DB::table('saved_reports')->where('user_id', $userId)->select('gem_report_id')))->whereIn('status', ['active', 'revoked'])->get()->map(fn ($r) => $this->publicData($r)),
            'claims' => DB::table('report_claims')->join('gem_reports', 'gem_reports.id', '=', 'report_claims.gem_report_id')->where('report_claims.user_id', $request->user()->id)->get(['report_claims.id', 'gem_reports.number', 'report_claims.status'])];
    }

    public function save(Request $request)
    {
        $data = $request->validate(['number' => 'required|string|max:50']);
        $report = $this->report($data['number']);
        abort_unless(in_array($report->status, ['active', 'revoked']), 404);
        DB::table('saved_reports')->insertOrIgnore(['user_id' => $request->user()->id, 'gem_report_id' => $report->id, 'created_at' => now(), 'updated_at' => now()]);

        return ['data' => $this->publicData($report), 'message' => 'Report added to your collection.'];
    }

    public function claim(Request $request)
    {
        $d = $request->validate(['number' => 'required|string|max:50', 'evidence' => 'required|string|min:10|max:2000']);
        $r = $this->report($d['number']);
        abort_if($r->user_id === $request->user()->id, 422, 'This report is already in your account.');
        $existing = DB::table('report_claims')->where('user_id', $request->user()->id)->where('gem_report_id', $r->id)->first();
        abort_if($existing, 409, 'A claim for this report already exists.');
        DB::table('report_claims')->insert(['user_id' => $request->user()->id, 'gem_report_id' => $r->id, 'evidence' => $d['evidence'], 'created_at' => now(), 'updated_at' => now()]);

        return response()->json(['message' => 'Your claim has been sent to GTSC for review.'], 201);
    }

    public function certificate(string $number)
    {
        $r = $this->report($number);
        abort_unless($r->status === 'active' && $r->certificate_path && Storage::disk('local')->exists($r->certificate_path), 404, 'Certificate unavailable.');

        return Storage::disk('local')->download($r->certificate_path, preg_replace('/[^A-Za-z0-9_-]/', '_', $r->number).'.jpg', ['Cache-Control' => 'no-store']);
    }

    public function photo(Request $request): StreamedResponse
    {
        $data = $request->validate(['number' => 'required|string|max:50']);
        $report = $this->report($data['number']);
        abort_unless($report->status === 'active' && $report->image_path && Storage::disk('local')->exists($report->image_path), 404, 'Gemstone photo unavailable.');

        return Storage::disk('local')->response($report->image_path, null, ['Cache-Control' => 'no-store']);
    }

    private function demoPdf(GemReport $r): ?string
    {
        $path = 'demo/'.$r->number.'.pdf';

        return Demo::enabled() && preg_match('/^GTSC-DEMO-\d{4}$/', $r->number) && Storage::disk('local')->exists($path) ? $path : null;
    }

    public function pdf(string $number)
    {
        $r = $this->report($number);
        abort_unless($r->status === 'active', 404, 'Downloads are unavailable for this report.');
        $name = preg_replace('/[^A-Za-z0-9_-]/', '_', $r->number).'.pdf';
        $path = $r->pdf_path ?: $this->demoPdf($r);
        if ($path && Storage::disk('local')->exists($path)) {
            return Storage::disk('local')->download($path, $name, ['Content-Type' => 'application/pdf', 'Cache-Control' => 'no-store']);
        }
        abort_unless($r->certificate_path && Storage::disk('local')->exists($r->certificate_path), 404, 'No digital copy is available yet.');
        $bytes = Storage::disk('local')->get($r->certificate_path);
        $size = @getimagesizefromstring($bytes);
        abort_unless($size && in_array($size['mime'], ['image/jpeg', 'image/png']), 404);
        $doc = new Dompdf(['isRemoteEnabled' => false, 'tempDir' => storage_path('framework/cache')]);
        $doc->loadHtml('<html><head><style>@page{margin:0}body{margin:0}img{width:100%;height:100%}</style></head><body><img src="data:'.$size['mime'].';base64,'.base64_encode($bytes).'"></body></html>');
        $scale = min(595.28 / $size[0], 841.89 / $size[1]);
        $doc->setPaper([0, 0, $size[0] * $scale, $size[1] * $scale]);
        $doc->render();

        return response($doc->output())->header('Content-Type', 'application/pdf')->header('Content-Disposition', 'attachment; filename="'.$name.'"')->header('Cache-Control', 'no-store');
    }

    public function publicData(GemReport $r): array
    {
        $simple = preg_match('/^[A-Za-z0-9_-]+$/', $r->number);
        $pdfUrl = $simple ? '/api/v1/reports/'.rawurlencode($r->number).'/pdf' : '/api/v1/reports/download?number='.rawurlencode($r->number);
        $imageUrl = $simple ? '/api/v1/reports/'.rawurlencode($r->number).'/certificate' : '/api/v1/reports/image?number='.rawurlencode($r->number);
        $photoUrl = $r->image_path ? '/api/v1/reports/photo?number='.rawurlencode($r->number) : ($r->photo_id ? '/api/v1/media/'.$r->photo_id : null);

        return [...$r->only(['number', 'status', 'issued_at', 'species', 'variety', 'weight', 'color', 'cut', 'dimensions', 'comments']),
            'issued_at' => $r->issued_at?->format('Y-m-d'),
            'photo_url' => $r->status === 'active' ? $photoUrl : null,
            'pdf_url' => $r->status === 'active' && ($r->pdf_path || $r->certificate_path || $this->demoPdf($r)) ? $pdfUrl : null,
            'certificate_url' => $r->status === 'active' && $r->certificate_path ? $imageUrl : null];
    }
}
