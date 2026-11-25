<?php

namespace App\Services;

use App\Models\GemReport;
use App\Models\MediaAsset;
use chillerlan\QRCode\Output\QRGdImagePNG;
use chillerlan\QRCode\QRCode;
use chillerlan\QRCode\QROptions;
use Dompdf\Dompdf;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;

class ReportPdf
{
    public function bytes(GemReport $report): string
    {
        $photo = $report->photo_id ? MediaAsset::find($report->photo_id) : null;
        $photoData = $photo && Storage::disk('local')->exists($photo->path) ? 'data:image/jpeg;base64,'.base64_encode(Storage::disk('local')->get($photo->path)) : null;
        $url = rtrim(config('app.url'), '/').'/?id='.rawurlencode($report->number);
        $qr = (new QRCode(new QROptions(['outputInterface' => QRGdImagePNG::class, 'outputBase64' => true, 'scale' => 6])))->render($url);
        $pdf = new Dompdf(['isRemoteEnabled' => false, 'tempDir' => storage_path('framework/cache')]);
        $pdf->setPaper('a4');
        $pdf->loadHtml(view('reports.certificate', ['report' => $report, 'photo' => $photoData, 'qr' => $qr, 'verifyUrl' => $url])->render());
        $pdf->render();
        if ($pdf->getCanvas()->get_page_count() !== 1) {
            throw ValidationException::withMessages(['comments' => 'This report does not fit on one page. Shorten comments or field text, then preview it again.']);
        }

        return $pdf->output();
    }
}
