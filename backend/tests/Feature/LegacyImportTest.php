<?php

namespace Tests\Feature;

use App\Models\GemReport;
use App\Models\MediaAsset;
use App\Models\User;
use App\Services\LegacyReportImporter;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;
use Tests\TestCase;

class LegacyImportTest extends TestCase
{
    use RefreshDatabase;

    public function test_a_guest_can_view_the_original_gem_photo_without_private_storage_paths(): void
    {
        Storage::fake('local');
        $photo = UploadedFile::fake()->image('gem.png', 48, 32);
        $bytes = file_get_contents($photo->getRealPath());
        (new LegacyReportImporter)->import(['reportNo' => '000001ab/2026', 'gemImage' => 'data:image/png;base64,'.base64_encode($bytes)], true);
        $url = '/api/v1/reports/photo?number=000001ab%2F2026';
        $this->getJson('/api/v1/reports/lookup?number=000001ab%2F2026')->assertOk()
            ->assertJsonPath('data.photo_url', $url)->assertJsonMissingPath('data.image_path');
        $response = $this->get($url)->assertOk()->assertHeader('Content-Type', 'image/png')->assertHeader('Cache-Control', 'no-store, private');
        $this->assertSame($bytes, $response->streamedContent());
        $report = GemReport::firstOrFail();
        $report->update(['status' => 'revoked']);
        $this->getJson('/api/v1/reports/lookup?number=000001ab%2F2026')->assertOk()->assertJsonPath('data.photo_url', null);
        $this->get($url)->assertNotFound();
        $report->update(['status' => 'draft']);
        $this->get($url)->assertNotFound();
        $report->update(['status' => 'active']);
        Storage::disk('local')->delete($report->image_path);
        $this->get($url)->assertNotFound();
    }

    public function test_public_lookup_exposes_the_photo_uploaded_for_an_issued_owner_report(): void
    {
        Storage::fake('local');
        $photo = UploadedFile::fake()->image('gem.jpg', 32, 32);
        $bytes = file_get_contents($photo->getRealPath());
        Storage::disk('local')->put('media/gem.jpg', $bytes);
        $asset = MediaAsset::create(['user_id' => User::factory()->create()->id, 'path' => 'media/gem.jpg', 'mime' => 'image/jpeg', 'bytes' => strlen($bytes)]);
        (new LegacyReportImporter)->import(['reportNo' => 'OWNER-PHOTO'], true);
        GemReport::firstOrFail()->update(['photo_id' => $asset->id]);
        $url = '/api/v1/media/'.$asset->id;
        $this->getJson('/api/v1/reports/OWNER-PHOTO')->assertOk()->assertJsonPath('data.photo_url', $url);
        $this->assertSame($bytes, $this->get($url)->assertOk()->getContent());
        GemReport::firstOrFail()->update(['status' => 'draft']);
        $this->get($url)->assertNotFound();
    }

    public function test_import_preserves_mixed_case_numbers_and_nullable_files_for_public_lookup(): void
    {
        $service = new LegacyReportImporter;
        $row = ['reportNo' => '000001ab/2026', 'reportDate' => null, 'reportImage' => null, 'gemImage' => null, 'reportPdf' => null];
        $this->assertSame('imported', $service->import($row, true));
        $this->assertSame('000001ab/2026', GemReport::first()->number);
        $this->assertSame('existing', $service->import($row, true));
        $this->getJson('/api/v1/reports/lookup?number=000001AB%2F2026')->assertOk()->assertJsonPath('data.number', '000001ab/2026');
        $this->getJson('/get_report.php?id=000001AB%2F2026')->assertOk()->assertJsonPath('data.reportNo', '000001ab/2026');
        $this->assertDatabaseCount('gem_reports', 1);
    }

    public function test_dry_run_rejects_fields_that_exceed_production_column_limits_without_writing_records(): void
    {
        $service = new LegacyReportImporter;
        $this->assertSame('validated', $service->import(['reportNo' => 'LENGTH-VALID', 'species' => str_repeat('अ', 255)]));

        try {
            $service->import(['reportNo' => 'LENGTH-INVALID', 'species' => str_repeat('अ', 256)]);
            $this->fail('Oversized report text should be rejected during validation.');
        } catch (ValidationException $exception) {
            $this->assertSame('The species field is too long for LENGTH-INVALID. Review the export before importing.', $exception->errors()['legacy'][0]);
        }

        $this->assertDatabaseCount('gem_reports', 0);
    }

    public function test_import_preserves_leading_zeros_dates_and_original_certificates_and_is_idempotent(): void
    {
        Storage::fake('local');
        $fixture = UploadedFile::fake()->image('certificate.jpg', 100, 100);
        $bytes = file_get_contents($fixture->getRealPath());
        $row = ['reportNo' => '0000123/2026', 'reportStatus' => 'active', 'reportDate' => '01.11.2026', 'species' => 'Beryl', 'variety' => 'Emerald', 'weight' => '1 ct', 'reportImage' => 'data:image/jpeg;base64,'.base64_encode($bytes)];
        $service = new LegacyReportImporter;
        $this->assertSame('validated', $service->import($row));
        $this->assertSame(0, GemReport::count());
        $this->assertSame('imported', $service->import($row, true));
        $this->assertSame('existing', $service->import($row, true));
        $report = GemReport::first();
        $this->assertSame('0000123/2026', $report->number);
        $this->assertSame('2026-11-01', $report->issued_at->format('Y-m-d'));
        $this->assertSame($bytes, Storage::disk('local')->get($report->certificate_path));
        $this->assertNull($report->user_id);
        $this->getJson('/api/v1/reports/lookup?number=0000123%2F2026')->assertOk()->assertJsonPath('data.pdf_url', '/api/v1/reports/download?number=0000123%2F2026');
        $this->get('/api/v1/reports/download?number=0000123%2F2026')->assertOk()->assertHeader('content-type', 'application/pdf');
        $row['weight'] = '2 ct';
        $this->expectException(ValidationException::class);
        $service->import($row, true);
    }
}
