<?php

namespace Tests\Feature;

use App\Models\GemReport;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use App\Services\OrderService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class PlatformTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config(['gtsc.demo' => true]);
        $this->seed();
    }

    private function customer(): User
    {
        return User::where('email', 'collector@gtsc.test')->firstOrFail();
    }

    private function purchase(?string $key = null): array
    {
        return ['idempotency_key' => $key ?? (string) Str::uuid(), 'items' => [['product_id' => Product::first()->id, 'quantity' => 1]], 'address' => ['name' => 'Test Collector', 'phone' => '9876543210', 'line1' => 'Example test address', 'city' => 'Pune', 'state' => 'Maharashtra', 'pincode' => '411001']];
    }

    public function test_public_catalogue_only_contains_published_products(): void
    {
        Product::first()->update(['published' => false]);
        $this->getJson('/api/v1/products')->assertOk()->assertJsonCount(7, 'data');
    }

    public function test_private_reports_and_checkout_require_authentication(): void
    {
        $this->getJson('/api/v1/my/reports')->assertUnauthorized();
        $this->postJson('/api/v1/orders', $this->purchase())->assertUnauthorized();
        $this->postJson('/api/v1/my/report-claims', ['number' => 'GTSC-DEMO-1001', 'evidence' => 'An example invoice.'])->assertUnauthorized();
        $this->postJson('/api/v1/my/reports', ['number' => 'GTSC-DEMO-1001'])->assertUnauthorized();
    }

    public function test_saving_a_public_report_is_immediate_idempotent_and_does_not_change_its_owner(): void
    {
        $owner = $this->customer();
        $reader = User::factory()->create();
        $this->actingAs($reader, 'sanctum');
        for ($i = 0; $i < 2; $i++) {
            $this->postJson('/api/v1/my/reports', ['number' => 'gtsc-demo-2001'])->assertOk();
        }
        $this->getJson('/api/v1/my/reports')->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.number', 'GTSC-DEMO-2001');
        $this->assertSame(1, DB::table('saved_reports')->where('user_id', $reader->id)->count());
        $this->assertSame($owner->id, GemReport::where('number', 'GTSC-DEMO-2001')->first()->user_id);
        $this->assertSame(0, DB::table('report_claims')->count());
        $this->actingAs(User::factory()->create(), 'sanctum')->getJson('/api/v1/my/reports')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_an_unknown_report_cannot_be_saved(): void
    {
        $this->actingAs($this->customer(), 'sanctum')->postJson('/api/v1/my/reports', ['number' => 'UNKNOWN'])->assertNotFound();
        $this->assertSame(0, DB::table('saved_reports')->count());
    }

    public function test_guests_can_view_and_download_reports_without_exposing_account_data(): void
    {
        Storage::fake('local');
        Storage::disk('local')->put('certificates/test.pdf', "%PDF-1.4\nExample fixture");
        GemReport::where('number', 'GTSC-DEMO-2001')->update(['pdf_path' => 'certificates/test.pdf']);
        $this->getJson('/api/v1/reports/GTSC-DEMO-2001')->assertOk()
            ->assertJsonPath('data.pdf_url', '/api/v1/reports/GTSC-DEMO-2001/pdf')
            ->assertJsonMissingPath('data.user_id')->assertJsonMissingPath('data.email')->assertJsonMissingPath('data.pdf_path');
        $this->get('/api/v1/reports/GTSC-DEMO-2001/pdf')->assertOk()->assertDownload('GTSC-DEMO-2001.pdf')->assertHeader('content-type', 'application/pdf');
    }

    public function test_revoked_reports_show_status_but_cannot_be_downloaded(): void
    {
        Storage::fake('local');
        Storage::disk('local')->put('certificates/revoked.pdf', '%PDF-1.4');
        GemReport::where('number', 'GTSC-DEMO-2001')->update(['status' => 'revoked', 'pdf_path' => 'certificates/revoked.pdf']);
        $this->getJson('/api/v1/reports/GTSC-DEMO-2001')->assertOk()->assertJsonPath('data.status', 'revoked')->assertJsonPath('data.pdf_url', null);
        $this->get('/api/v1/reports/GTSC-DEMO-2001/pdf')->assertNotFound();
        $this->get('/api/v1/reports/GTSC-DEMO-2001/certificate')->assertNotFound();
    }

    public function test_public_download_does_not_fabricate_an_unavailable_certificate(): void
    {
        Storage::fake('local');
        $this->getJson('/api/v1/reports/GTSC-DEMO-1001')->assertOk()->assertJsonPath('data.pdf_url', null);
        $this->get('/api/v1/reports/GTSC-DEMO-1001/pdf')->assertNotFound();
    }

    public function test_an_existing_certificate_image_can_be_downloaded_as_a_pdf_by_a_guest(): void
    {
        Storage::fake('local');
        Storage::disk('local')->put('certificates/image.png', base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aX1sAAAAASUVORK5CYII='));
        GemReport::where('number', 'GTSC-DEMO-1001')->update(['certificate_path' => 'certificates/image.png']);
        $response = $this->get('/api/v1/reports/GTSC-DEMO-1001/pdf')->assertOk()->assertHeader('content-type', 'application/pdf');
        $this->assertStringStartsWith('%PDF-', $response->getContent());
    }

    public function test_otp_is_single_use_and_never_grants_owner_role(): void
    {
        $r = $this->postJson('/api/v1/auth/otp', ['identifier' => 'new@example.test'])->assertOk()->json();
        $payload = ['challenge_id' => $r['challenge_id'], 'code' => $r['demo_code']];
        $this->postJson('/api/v1/auth/verify', $payload)->assertOk()->assertJsonPath('user.role', 'customer');
        $this->postJson('/api/v1/auth/verify', $payload)->assertUnprocessable();
    }

    public function test_phone_numbers_are_not_used_for_email_sign_in(): void
    {
        $this->postJson('/api/v1/auth/otp', ['identifier' => '9876543210'])->assertUnprocessable();
    }

    public function test_wrong_codes_exhaust_the_challenge(): void
    {
        $r = $this->postJson('/api/v1/auth/otp', ['identifier' => 'attempt@example.test'])->json();
        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/v1/auth/verify', ['challenge_id' => $r['challenge_id'], 'code' => '000000'])->assertUnprocessable();
        }
        $this->postJson('/api/v1/auth/verify', ['challenge_id' => $r['challenge_id'], 'code' => $r['demo_code']])->assertUnprocessable();
    }

    public function test_claiming_a_report_does_not_assign_ownership(): void
    {
        $u = $this->customer();
        $this->actingAs($u, 'sanctum');
        $this->postJson('/api/v1/my/report-claims', ['number' => 'GTSC-DEMO-1001', 'evidence' => 'Invoice GT-123 from the showroom.'])->assertCreated();
        $this->assertNull(GemReport::where('number', 'GTSC-DEMO-1001')->first()->user_id);
        $this->getJson('/api/v1/my/reports')->assertJsonCount(1, 'data');
    }

    public function test_order_uses_server_prices_and_idempotently_reserves_last_piece(): void
    {
        $this->actingAs($this->customer(), 'sanctum');
        $d = $this->purchase();
        $d['total_paise'] = 1;
        $o = $this->postJson('/api/v1/orders', $d)->assertCreated()->json('data');
        $this->assertSame(2850000, $o['total_paise']);
        $this->assertSame(0, Product::first()->stock);
        $this->postJson('/api/v1/orders', $d)->assertCreated()->assertJsonPath('data.number', $o['number']);
        $this->assertSame(1, Order::count());
        $this->postJson('/api/v1/orders', $this->purchase())->assertUnprocessable();
    }

    public function test_unpaid_cancel_releases_stock_once(): void
    {
        $this->actingAs($this->customer(), 'sanctum');
        $o = $this->postJson('/api/v1/orders', $this->purchase())->json('data');
        $this->postJson('/api/v1/orders/'.$o['number'].'/cancel')->assertOk();
        $this->postJson('/api/v1/orders/'.$o['number'].'/cancel')->assertUnprocessable();
        $this->assertSame(1, Product::first()->stock);
    }

    public function test_users_cannot_read_another_accounts_orders(): void
    {
        $this->actingAs($this->customer(), 'sanctum');
        $o = $this->postJson('/api/v1/orders', $this->purchase())->json('data');
        $other = User::factory()->create();
        $this->actingAs($other, 'sanctum');
        $this->getJson('/api/v1/orders/'.$o['number'])->assertNotFound();
    }

    public function test_demo_payment_confirms_once_and_assigns_linked_report(): void
    {
        $u = $this->customer();
        $this->actingAs($u, 'sanctum');
        $o = $this->postJson('/api/v1/orders', $this->purchase())->json('data');
        $this->postJson('/api/v1/orders/'.$o['number'].'/demo-payment')->assertOk()->assertJsonPath('data.payment_status', 'paid');
        app(OrderService::class)->paid(Order::first(), 'demo_'.$o['number']);
        $this->assertSame(2, DB::table('order_events')->count());
        $this->assertSame($u->id, GemReport::where('number', 'GTSC-DEMO-1001')->first()->user_id);
    }

    public function test_late_payment_is_flagged_for_review_without_re_reserving_stock(): void
    {
        $this->actingAs($this->customer(), 'sanctum');
        $this->postJson('/api/v1/orders', $this->purchase());
        $o = Order::first();
        app(OrderService::class)->release($o, 'expired');
        app(OrderService::class)->paid($o, 'late_123');
        $this->assertSame('payment_review', $o->fresh()->status);
        $this->assertSame(1, Product::first()->stock);
    }

    public function test_demo_endpoints_are_disabled_in_production_even_if_flag_is_set(): void
    {
        $this->actingAs($this->customer(), 'sanctum');
        $o = $this->postJson('/api/v1/orders', $this->purchase())->json('data');
        $this->app->detectEnvironment(fn () => 'production');
        $this->postJson('/api/v1/orders/'.$o['number'].'/demo-payment')->assertNotFound();
    }

    public function test_payment_webhook_checks_signature_and_deduplicates_events(): void
    {
        $this->actingAs($this->customer(), 'sanctum');
        $this->postJson('/api/v1/orders', $this->purchase());
        $o = Order::first();
        $o->update(['provider_order_id' => 'order_test']);
        config(['gtsc.razorpay_webhook_secret' => 'test-secret']);
        $payload = ['event' => 'payment.captured', 'payload' => ['payment' => ['entity' => ['id' => 'pay_test', 'order_id' => 'order_test', 'amount' => $o->total_paise, 'currency' => 'INR']]]];
        $raw = json_encode($payload);
        $this->postJson('/api/v1/payments/webhook', $payload)->assertBadRequest();
        $headers = ['CONTENT_TYPE' => 'application/json', 'HTTP_ACCEPT' => 'application/json', 'HTTP_X_RAZORPAY_SIGNATURE' => hash_hmac('sha256', $raw, 'test-secret'), 'HTTP_X_RAZORPAY_EVENT_ID' => 'evt_test'];
        $this->call('POST', '/api/v1/payments/webhook', [], [], [], $headers, $raw)->assertOk();
        $this->call('POST', '/api/v1/payments/webhook', [], [], [], $headers, $raw)->assertOk();
        $this->assertSame(1, DB::table('payment_events')->count());
        $this->assertSame('paid', $o->fresh()->payment_status);
        $this->assertSame(2, DB::table('order_events')->count());
    }

    public function test_customers_cannot_open_owner_studio(): void
    {
        $this->actingAs($this->customer())->get('/admin')->assertForbidden();
    }

    public function test_legacy_report_url_remains_compatible_and_hides_owner(): void
    {
        $this->getJson('/get_report.php?id=GTSC-DEMO-2001')->assertOk()->assertJsonPath('status','success')->assertJsonPath('data.reportNo','GTSC-DEMO-2001')->assertJsonMissingPath('data.user_id');
    }
}
