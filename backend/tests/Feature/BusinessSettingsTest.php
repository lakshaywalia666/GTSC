<?php

namespace Tests\Feature;

use App\Models\Product;
use App\Models\StoreSetting;
use App\Models\User;
use App\Services\MailboxQuota;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

class BusinessSettingsTest extends TestCase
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

    private function auth(User $user, array $abilities): void
    {
        app('auth')->forgetGuards();
        $this->withToken($user->createToken('test', $abilities)->plainTextToken);
    }

    private function settings(): array
    {
        return ['bank_checked' => true, 'payment' => ['enabled' => true, 'upi_id' => 'merchant@example', 'payee_name' => 'GTSC Test Merchant', 'mcc' => null], 'delivery' => ['enabled' => true, 'flat_paise' => 15000, 'free_above_paise' => 1000000], 'email' => ['live' => false, 'host' => 'smtp.hostinger.com', 'username' => 'login@example.test', 'password' => 'private-mailbox-password', 'daily_limit' => 90]];
    }

    public function test_settings_require_owner_access_and_never_expose_the_stored_mailbox_password(): void
    {
        $this->getJson('/api/v1/owner/settings')->assertUnauthorized();
        $this->auth($this->owner(), ['owner']);
        $this->postJson('/api/v1/owner/settings', $this->settings())->assertOk()->assertJsonMissingPath('email.password')->assertJsonPath('email.password_configured', true);
        $this->getJson('/api/v1/owner/settings')->assertJsonMissingPath('email.password');
        $this->assertStringNotContainsString('private-mailbox-password', DB::table('store_settings')->where('key', 'email')->value('value'));
        $this->assertSame('private-mailbox-password', StoreSetting::where('key', 'email')->first()->value['password']);
        $d = $this->settings();
        $d['email']['password'] = null;
        $this->postJson('/api/v1/owner/settings', $d)->assertOk()->assertJsonPath('email.password_configured', true);
    }

    public function test_business_changes_require_owner_password_outside_demo_mode(): void
    {
        $owner = $this->owner();
        $owner->update(['password' => 'a-private-owner-password']);
        $this->auth($owner, ['owner']);
        config(['gtsc.demo' => false]);
        $d = $this->settings();
        $this->postJson('/api/v1/owner/settings', $d)->assertUnprocessable();
        $d['current_password'] = 'a-private-owner-password';
        $this->postJson('/api/v1/owner/settings', $d)->assertOk();
    }

    public function test_an_existing_order_keeps_its_original_payment_destination(): void
    {
        $this->auth($this->owner(), ['owner']);
        $d = $this->settings();
        $this->postJson('/api/v1/owner/settings', $d)->assertOk();
        $customer = User::where('role', 'customer')->first();
        $this->auth($customer, ['customer']);
        $o = $this->postJson('/api/v1/orders', ['idempotency_key' => (string) Str::uuid(), 'items' => [['product_id' => Product::first()->id, 'quantity' => 1]], 'address' => ['name' => 'Test', 'phone' => '9876543210', 'line1' => 'Example address', 'city' => 'Pune', 'state' => 'Maharashtra', 'pincode' => '411001']])->assertCreated()->json('data');
        config(['gtsc.demo' => false]);
        $this->getJson('/api/v1/orders/'.$o['number'].'/upi')->assertOk()->assertJsonPath('upi_id', 'merchant@example');
        $this->auth($this->owner(), ['owner']);
        config(['gtsc.demo' => true]);
        $d['payment']['upi_id'] = 'newmerchant@example';
        $this->postJson('/api/v1/owner/settings', $d)->assertOk();
        $this->auth($customer, ['customer']);
        config(['gtsc.demo' => false]);
        $this->getJson('/api/v1/orders/'.$o['number'].'/upi')->assertOk()->assertJsonPath('upi_id', 'merchant@example');
    }

    public function test_the_email_allowance_is_a_rolling_24_hour_window(): void
    {
        config(['gtsc.email_daily_limit' => 1]);
        $this->assertTrue(MailboxQuota::reserve());
        $this->travel(23)->hours();
        $this->assertFalse(MailboxQuota::reserve());
        $this->travel(2)->hours();
        $this->assertTrue(MailboxQuota::reserve());
    }
}
