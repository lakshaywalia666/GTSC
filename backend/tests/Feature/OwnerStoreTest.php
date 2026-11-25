<?php

namespace Tests\Feature;

use App\Mail\SignInCode;
use App\Models\Coupon;
use App\Models\ManualPayment;
use App\Models\MediaAsset;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use App\Services\OrderService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class OwnerStoreTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config(['gtsc.demo' => true]);
        $this->seed();
    }

    private function owner(): User
    {
        return User::where('role', 'owner')->firstOrFail();
    }

    private function customer(): User
    {
        return User::where('email', 'collector@gtsc.test')->firstOrFail();
    }

    private function ownerSession(): void
    {
        app('auth')->forgetGuards();
        $this->withToken($this->owner()->createToken('test-owner', ['owner'])->plainTextToken);
    }

    private function customerSession(): void
    {
        app('auth')->forgetGuards();
        $this->withToken($this->customer()->createToken('test-customer', ['customer'])->plainTextToken);
    }

    private function order(?string $coupon = null): array
    {
        $this->customerSession();

        return $this->postJson('/api/v1/orders', ['idempotency_key' => (string) Str::uuid(), 'items' => [['product_id' => Product::first()->id, 'quantity' => 1]], 'address' => ['name' => 'Test Collector', 'phone' => '9876543210', 'line1' => 'Test street address', 'city' => 'Pune', 'state' => 'Maharashtra', 'pincode' => '411001'], 'coupon_code' => $coupon])->assertCreated()->json('data');
    }

    public function test_customer_tokens_and_customer_otp_for_an_owner_do_not_grant_owner_access(): void
    {
        $this->customerSession();
        $this->getJson('/api/v1/owner/products')->assertForbidden();
        $token = $this->owner()->createToken('public-otp', ['customer'])->plainTextToken;
        app('auth')->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/owner/products')->assertForbidden();
        $this->ownerSession();
        $this->getJson('/api/v1/owner/products')->assertOk();
    }

    public function test_owner_demo_login_is_not_available_in_production(): void
    {
        $this->app->detectEnvironment(fn () => 'production');
        $this->postJson('/api/v1/owner/demo')->assertNotFound();
    }

    public function test_a_product_can_publish_five_ordered_photos_but_rejects_a_sixth(): void
    {
        Storage::fake('local');
        $this->ownerSession();
        $ids = [];
        for ($i = 0; $i < 6; $i++) {
            $ids[] = MediaAsset::create(['user_id' => $this->owner()->id, 'path' => 'media/test-'.$i.'.jpg', 'mime' => 'image/jpeg', 'bytes' => 100])->id;
        }
        $p = Product::first();
        $data = ['name' => $p->name, 'category' => $p->category, 'description' => $p->description, 'price_paise' => $p->price_paise, 'stock' => $p->stock, 'expected_stock' => $p->stock, 'color_hex' => $p->color_hex, 'shape' => $p->shape, 'published' => true, 'featured' => false, 'specifications' => $p->specifications, 'gallery_ids' => $ids];
        $this->postJson('/api/v1/owner/products/'.$p->id, $data)->assertUnprocessable();
        $data['gallery_ids'] = array_reverse(array_slice($ids, 0, 5));
        $this->postJson('/api/v1/owner/products/'.$p->id, $data)->assertOk()->assertJsonCount(5, 'data.images')->assertJsonPath('data.images.0', '/api/v1/media/'.$ids[4]);
    }

    public function test_a_late_upi_reference_requires_availability_review_after_receipt_is_confirmed(): void
    {
        $o = $this->order();
        app(OrderService::class)->release(Order::first(), 'expired');
        $this->postJson('/api/v1/orders/'.$o['number'].'/upi-reference', ['reference' => '323456789012'])->assertOk()->assertJsonPath('data.status', 'payment_review');
        $this->ownerSession();
        $p = ManualPayment::first();
        $this->postJson('/api/v1/owner/payments/'.$p->id.'/review', ['decision' => 'confirmed', 'bank_checked' => true, 'received_paise' => $o['total_paise'], 'bank_reference' => $p->reference, 'note' => 'Late bank credit checked. Availability needs review.'])->assertOk()->assertJsonPath('data.status', 'payment_review');
        $this->assertSame(1, Product::first()->stock);
    }

    public function test_live_email_never_returns_the_code_even_when_payments_are_in_demo(): void
    {
        config(['gtsc.email_live' => true, 'mail.default' => 'smtp', 'mail.mailers.smtp.username' => 'sender@example.test', 'mail.mailers.smtp.password' => 'test-password']);
        Mail::fake();
        $response = $this->postJson('/api/v1/auth/otp', ['identifier' => 'recipient@example.test'])->assertOk()->assertJsonMissingPath('demo_code');
        $challenge = DB::table('otp_challenges')->where('id', $response->json('challenge_id'))->first();
        Mail::assertSent(SignInCode::class, fn ($mail) => $mail->hasTo('recipient@example.test') && Hash::check($mail->code, $challenge->code_hash));
    }

    public function test_live_email_requires_smtp_and_honours_the_mailbox_allowance(): void
    {
        config(['gtsc.email_live' => true]);
        $this->postJson('/api/v1/auth/otp', ['identifier' => 'not-sent@example.test'])->assertStatus(503);
        config(['mail.default' => 'smtp', 'mail.mailers.smtp.username' => 'sender@example.test', 'mail.mailers.smtp.password' => 'test', 'gtsc.email_daily_limit' => 1]);
        Mail::fake();
        $this->postJson('/api/v1/auth/otp', ['identifier' => 'one@example.test'])->assertOk();
        $this->postJson('/api/v1/auth/otp', ['identifier' => 'two@example.test'])->assertTooManyRequests();
        Mail::assertSentCount(1);
    }

    public function test_disabling_live_email_blocks_customer_codes_even_with_smtp_credentials_in_production(): void
    {
        $this->app->detectEnvironment(fn () => 'production');
        config(['gtsc.email_live' => false, 'mail.default' => 'smtp', 'mail.mailers.smtp.host' => 'smtp.hostinger.com', 'mail.mailers.smtp.username' => 'sender@example.test', 'mail.mailers.smtp.password' => 'test-password']);
        Mail::fake();

        $this->postJson('/api/v1/auth/otp', ['identifier' => 'recipient@example.test'])->assertServiceUnavailable();

        Mail::assertNothingSent();
        $this->assertDatabaseCount('otp_challenges', 0);
        $this->assertDatabaseCount('otp_mail_sends', 0);
    }

    public function test_gallery_upload_is_private_until_a_product_is_published_and_stock_edits_are_guarded(): void
    {
        Storage::fake('local');
        $this->ownerSession();
        $id = $this->post('/api/v1/owner/media', ['image' => UploadedFile::fake()->image('gallery.jpg', 500, 500)], ['Accept' => 'application/json'])->assertCreated()->json('data.id');
        $this->get('/api/v1/media/'.$id)->assertNotFound();
        $this->get('/api/v1/owner/media/'.$id)->assertOk()->assertHeader('content-type', 'image/jpeg');
        $p = Product::first();
        $payload = ['name' => 'Gallery piece', 'category' => $p->category, 'description' => 'A gallery-uploaded piece.', 'price_paise' => 100000, 'stock' => 1, 'expected_stock' => 999, 'color_hex' => '#16765E', 'shape' => 'oval', 'published' => true, 'featured' => false, 'specifications' => ['Weight' => '1 ct'], 'gallery_ids' => [$id]];
        $this->postJson('/api/v1/owner/products/'.$p->id, $payload)->assertConflict();
        $payload['expected_stock'] = $p->stock;
        $this->postJson('/api/v1/owner/products/'.$p->id, $payload)->assertOk();
        $this->get('/api/v1/media/'.$id)->assertOk();
        $this->getJson('/api/v1/products')->assertJsonFragment(['name' => 'Gallery piece']);
    }

    public function test_reports_are_private_drafts_then_issued_pdfs_are_public_and_revocable(): void
    {
        Storage::fake('local');
        $this->ownerSession();
        $d = ['issued_at' => '2026-11-01', 'species' => 'Natural Beryl', 'variety' => 'Emerald', 'weight' => '2.5 ct', 'color' => 'Green', 'cut' => 'Oval', 'dimensions' => '8 x 6 mm', 'comments' => 'Demonstration gemstone record.'];
        $p = $this->postJson('/api/v1/owner/reports', $d)->assertOk()->json('data');
        $this->getJson('/api/v1/reports/'.$p['number'])->assertNotFound();
        $this->getJson('/get_report.php?id='.$p['number'])->assertNotFound();
        $preview = $this->get('/api/v1/owner/reports/'.$p['id'].'/preview')->assertOk();
        $this->assertStringStartsWith('%PDF-', $preview->getContent());
        $this->postJson('/api/v1/owner/reports/'.$p['id'].'/issue', ['reviewed' => true])->assertOk();
        $this->getJson('/api/v1/reports/'.$p['number'])->assertOk()->assertJsonPath('data.status', 'active');
        $this->get('/api/v1/reports/'.$p['number'].'/pdf')->assertOk();
        $this->postJson('/api/v1/owner/reports/'.$p['id'], $d)->assertUnprocessable();
        $this->postJson('/api/v1/owner/reports/'.$p['id'].'/status', ['status' => 'revoked'])->assertOk();
        $this->get('/api/v1/reports/'.$p['number'].'/pdf')->assertNotFound();
    }

    public function test_demo_qr_is_non_payable_and_real_qr_amount_comes_from_the_order(): void
    {
        $o = $this->order();
        $this->getJson('/api/v1/orders/'.$o['number'].'/upi')->assertOk()->assertJsonPath('upi_uri', null)->assertJsonPath('amount_paise', 2850000);
        config(['gtsc.demo' => false, 'gtsc.upi_id' => 'merchant@example', 'gtsc.upi_payee' => 'Test Merchant']);
        Order::first()->update(['upi_details' => null]);
        $payload = $this->getJson('/api/v1/orders/'.$o['number'].'/upi')->assertOk()->json();
        parse_str(parse_url($payload['upi_uri'], PHP_URL_QUERY), $parameters);
        $this->assertSame('28500.00', $parameters['am']);
        $this->assertSame($o['number'], $parameters['tr']);
    }

    public function test_a_reference_alone_does_not_mark_a_payment_paid_and_owner_checks_amount(): void
    {
        $o = $this->order();
        $this->postJson('/api/v1/orders/'.$o['number'].'/upi-reference', ['reference' => '123456789012'])->assertOk()->assertJsonPath('data.payment_status', 'submitted');
        $this->postJson('/api/v1/orders/'.$o['number'].'/upi-reference', ['reference' => '123456789012'])->assertOk();
        $p = ManualPayment::first();
        $this->assertSame(1, ManualPayment::count());
        $this->ownerSession();
        $d = ['decision' => 'confirmed', 'bank_checked' => true, 'received_paise' => 1, 'bank_reference' => '123456789012', 'note' => 'Bank checked for sample review.'];
        $this->postJson('/api/v1/owner/payments/'.$p->id.'/review', $d)->assertUnprocessable();
        $d['received_paise'] = $o['total_paise'];
        $this->postJson('/api/v1/owner/payments/'.$p->id.'/review', $d)->assertOk()->assertJsonPath('data.status', 'confirmed')->assertJsonPath('data.payment_status', 'paid');
        $this->postJson('/api/v1/owner/payments/'.$p->id.'/review', $d)->assertOk();
        $this->assertSame(1, DB::table('audit_logs')->where('action', 'owner.upi.confirmed')->count());
    }

    public function test_rejecting_a_reference_releases_stock_and_coupon_reservation_once(): void
    {
        Coupon::create(['code' => 'SAVE10', 'type' => 'percent', 'value' => 10, 'per_customer_limit' => 1, 'active' => true]);
        $o = $this->order('SAVE10');
        $this->assertSame(285000, $o['discount_paise']);
        $this->postJson('/api/v1/orders/'.$o['number'].'/upi-reference', ['reference' => '223456789012'])->assertOk();
        $this->ownerSession();
        $p = ManualPayment::first();
        $d = ['decision' => 'rejected', 'bank_checked' => true, 'received_paise' => 0, 'bank_reference' => $p->reference, 'note' => 'No matching credit found in the bank.'];
        $this->postJson('/api/v1/owner/payments/'.$p->id.'/review', $d)->assertOk();
        $this->postJson('/api/v1/owner/payments/'.$p->id.'/review', $d)->assertOk();
        $this->assertSame(1, Product::first()->stock);
        $this->assertFalse((bool) Order::first()->coupon_reserved);
    }

    public function test_tracking_requires_a_paid_order_and_an_https_courier_link(): void
    {
        $o = $this->order();
        $this->ownerSession();
        $this->postJson('/api/v1/owner/orders/'.$o['id'].'/tracking', ['status' => 'processing'])->assertUnprocessable();
        app(OrderService::class)->paid(Order::first(), 'demo_tracking');
        foreach (['processing', 'packed'] as $status) {
            $this->postJson('/api/v1/owner/orders/'.$o['id'].'/tracking', ['status' => $status])->assertOk();
        }
        $this->postJson('/api/v1/owner/orders/'.$o['id'].'/tracking', ['status' => 'shipped', 'tracking_number' => 'TEST123', 'tracking_url' => 'javascript:alert(1)'])->assertUnprocessable();
        $this->postJson('/api/v1/owner/orders/'.$o['id'].'/tracking', ['status' => 'shipped', 'tracking_number' => 'TEST123', 'tracking_url' => 'https://courier.example/track/TEST123'])->assertOk();
        $this->customerSession();
        $this->getJson('/api/v1/orders/'.$o['number'])->assertJsonPath('data.tracking_number', 'TEST123');
    }
}
