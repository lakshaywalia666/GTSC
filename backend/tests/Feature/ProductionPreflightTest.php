<?php

namespace Tests\Feature;

use App\Models\StoreSetting;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ProductionPreflightTest extends TestCase
{
    use RefreshDatabase;

    public function test_preflight_accepts_deliberately_disabled_payment_and_delivery_features(): void
    {
        config(['gtsc.upi_id' => null, 'gtsc.shipping_enabled' => false]);
        $this->artisan('gtsc:preflight')
            ->expectsOutput('PASS  Merchant UPI configured or payments disabled')
            ->expectsOutput('PASS  Delivery configured or checkout disabled')
            ->assertFailed();
    }

    public function test_preflight_rejects_enabled_payments_without_a_merchant_destination(): void
    {
        StoreSetting::create(['key' => 'payment', 'value' => ['enabled' => true, 'upi_id' => null, 'payee_name' => null]]);
        $this->artisan('gtsc:preflight')->expectsOutput('FAIL  Merchant UPI configured or payments disabled')->assertFailed();
    }

    public function test_preflight_rejects_open_checkout_when_payments_are_unavailable(): void
    {
        config(['gtsc.upi_id' => null]);
        StoreSetting::create(['key' => 'delivery', 'value' => ['enabled' => true, 'flat_paise' => 0, 'free_above_paise' => 10000]]);
        $this->artisan('gtsc:preflight')->expectsOutput('FAIL  Delivery configured or checkout disabled')->assertFailed();
    }
}
