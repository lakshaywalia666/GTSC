<?php

namespace Tests\Feature;

use App\Models\GemReport;
use App\Models\User;
use App\Services\LegacyReportImporter;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class LegacyMakerTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('local');
        config(['gtsc.demo' => false, 'gtsc.legacy_maker_password_hash' => Hash::make('legacy-maker-test-password')]);
        Schema::create('reports', function (Blueprint $table) {
            $table->id();
            $table->string('reportNo', 50)->unique();
            foreach (['weight', 'species', 'variety', 'cut', 'dimensions', 'color', 'clarity'] as $field) {
                $table->string($field)->nullable();
            }
            foreach (['microscopic', 'gemImage', 'reportImage', 'reportPdf'] as $field) {
                $table->longText($field)->nullable();
            }
            $table->date('reportDate')->nullable();
            $table->string('reportStatus')->default('active');
            $table->timestamp('created_at')->useCurrent();
        });
    }

    private function row(string $number = '000001ab/2026'): array
    {
        $image = UploadedFile::fake()->image('certificate.jpg', 100, 100);

        return ['reportNo' => $number, 'weight' => '1 ct', 'species' => 'Beryl', 'variety' => 'Emerald', 'cut' => 'Oval', 'dimensions' => '8 x 6 mm', 'color' => 'Green', 'clarity' => 'Transparent', 'microscopic' => 'Original comments', 'gemImage' => '', 'reportImage' => 'data:image/jpeg;base64,'.base64_encode(file_get_contents($image->getRealPath())), 'reportPdf' => '', 'reportDate' => '2026-11-01', 'reportStatus' => 'active'];
    }

    private function makerSession(): void
    {
        $this->withSession(['gtsc_authenticated' => true, 'gtsc_csrf' => 'test-maker-csrf']);
        $this->withHeader('X-CSRF-Token', 'test-maker-csrf');
    }

    public function test_original_maker_login_requires_its_password_and_does_not_grant_owner_api_access(): void
    {
        $this->postJson('/auth.php', ['password' => 'wrong-password'])->assertUnauthorized();
        $this->postJson('/auth.php', ['password' => 'legacy-maker-test-password'])
            ->assertOk()->assertJsonPath('status', 'success')->assertJsonStructure(['csrfToken'])
            ->assertSessionHas('gtsc_authenticated', true);
        $this->getJson('/api/v1/owner/dashboard')->assertUnauthorized();
    }

    public function test_original_maker_pages_are_served_from_the_preserved_private_copy(): void
    {
        Storage::disk('local')->put('legacy-site/maker.html', '<h1>Original maker</h1>');
        Storage::disk('local')->put('legacy-site/index.html', '<h1>Original checker</h1>');
        config(['gtsc.legacy_path' => Storage::disk('local')->path('legacy-site')]);
        $this->get('/maker.html')->assertOk()->assertHeader('cache-control', 'no-store, private');
        $this->get('/index.html')->assertOk();
    }

    public function test_legacy_writes_require_both_an_authenticated_session_and_its_csrf_token(): void
    {
        $this->postJson('/save_report.php', $this->row())->assertUnauthorized();
        $this->withSession(['gtsc_authenticated' => true, 'gtsc_csrf' => 'test-maker-csrf']);
        $this->postJson('/save_report.php', $this->row())->assertForbidden();
        $this->postJson('/set_report_status.php', ['reportNo' => '000001ab/2026', 'reportStatus' => 'revoked'])->assertForbidden();
        $this->assertDatabaseCount('reports', 0);
    }

    public function test_original_maker_saves_edits_and_revocations_update_both_report_views(): void
    {
        $this->makerSession();
        $row = $this->row();
        $this->postJson('/save_report.php', $row)->assertOk()->assertJsonPath('status', 'success');
        $this->assertDatabaseHas('reports', ['reportNo' => $row['reportNo'], 'reportDate' => '2026-11-01']);
        $this->getJson('/api/v1/reports/lookup?number=000001AB%2F2026')->assertOk()->assertJsonPath('data.number', $row['reportNo']);
        $this->getJson('/get_report.php?id=000001AB%2F2026')->assertOk()->assertJsonPath('data.reportImage', $row['reportImage']);
        $customer = User::factory()->create();
        $report = GemReport::firstOrFail();
        $report->update(['user_id' => $customer->id]);
        $row['weight'] = '2 ct';
        $row['reportDate'] = '';
        $this->postJson('/save_report.php', $row)->assertOk();
        $this->assertSame($customer->id, $report->fresh()->user_id);
        $this->assertSame('2026-11-01', $report->fresh()->issued_at->format('Y-m-d'));
        $this->getJson('/api/v1/reports/lookup?number=000001AB%2F2026')->assertJsonPath('data.weight', '2 ct');
        $this->postJson('/set_report_status.php', ['reportNo' => $row['reportNo'], 'reportStatus' => 'revoked'])->assertOk();
        $this->assertDatabaseHas('reports', ['reportNo' => $row['reportNo'], 'reportStatus' => 'revoked']);
        $this->getJson('/api/v1/reports/lookup?number=000001AB%2F2026')->assertJsonPath('data.status', 'revoked')->assertJsonPath('data.pdf_url', null);
        $this->getJson('/get_report.php?id=000001AB%2F2026')->assertJsonPath('data.reportImage', '');
        $this->get('/api/v1/reports/image?number=000001AB%2F2026')->assertNotFound();
        $this->postJson('/set_report_status.php', ['reportNo' => $row['reportNo'], 'reportStatus' => 'active'])->assertOk();
        $this->getJson('/api/v1/reports/lookup?number=000001AB%2F2026')->assertJsonPath('data.status', 'active');
        $this->assertDatabaseCount('gem_reports', 1);
    }

    public function test_existing_original_rows_remain_public_and_late_legacy_updates_preserve_customer_assignment(): void
    {
        $row = $this->row();
        DB::table('reports')->insert($row);
        app(LegacyReportImporter::class)->import($row, true);
        $customer = User::factory()->create();
        GemReport::firstOrFail()->update(['user_id' => $customer->id]);
        DB::table('reports')->where('reportNo', $row['reportNo'])->update(['weight' => '3 ct']);
        $this->getJson('/api/v1/reports/lookup?number=000001AB%2F2026')->assertOk()->assertJsonPath('data.weight', '3 ct');
        $this->assertSame($customer->id, GemReport::firstOrFail()->user_id);
        $this->getJson('/get_report.php?id=000001AB%2F2026')->assertJsonPath('data.clarity', 'Transparent')->assertJsonPath('data.reportImage', $row['reportImage']);
        $this->assertDatabaseHas('reports', ['reportNo' => $row['reportNo'], 'microscopic' => 'Original comments']);
    }

    public function test_the_legacy_maker_cannot_overwrite_a_report_created_in_the_owner_dashboard(): void
    {
        $report = GemReport::create(['number' => 'OWNER-NEW-123', 'status' => 'draft', 'species' => 'Natural Sapphire']);
        $this->makerSession();
        $this->postJson('/save_report.php', $this->row('OWNER-NEW-123'))->assertConflict();
        $this->assertSame('draft', $report->fresh()->status);
        $this->assertSame('Natural Sapphire', $report->fresh()->species);
        $this->assertDatabaseCount('reports', 0);
    }

    public function test_owner_revocation_updates_the_original_register_and_owner_lists_include_reports_after_two_hundred(): void
    {
        $row = $this->row();
        DB::table('reports')->insert($row);
        app(LegacyReportImporter::class)->import($row, true);
        $original = GemReport::firstOrFail();
        $owner = User::factory()->create(['role' => 'owner']);
        $this->withToken($owner->createToken('test-owner', ['owner'])->plainTextToken);
        $this->postJson('/api/v1/owner/reports/'.$original->id.'/status', ['status' => 'revoked'])->assertOk();
        $this->assertDatabaseHas('reports', ['reportNo' => $row['reportNo'], 'reportStatus' => 'revoked']);
        $rows = [];
        foreach (range(1, 205) as $index) {
            $rows[] = ['number' => 'HISTORICAL-'.$index, 'status' => 'active', 'created_at' => now(), 'updated_at' => now()];
        }
        GemReport::insert($rows);
        $this->getJson('/api/v1/owner/reports')->assertOk()->assertJsonCount(206, 'data');
    }

    public function test_invalid_certificate_bytes_never_enter_either_register(): void
    {
        $this->makerSession();
        $row = $this->row();
        $row['reportImage'] = 'data:image/jpeg;base64,'.base64_encode('not-an-image');
        $this->postJson('/save_report.php', $row)->assertBadRequest();
        $this->assertDatabaseCount('reports', 0);
        $this->assertDatabaseCount('gem_reports', 0);
    }
}
