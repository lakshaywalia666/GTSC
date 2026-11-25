<?php

namespace App\Services;

use App\Models\StoreSetting;

class StoreSettings
{
    public static function payment(): array
    {
        return StoreSetting::where('key', 'payment')->first()?->value ?? ['enabled' => (bool) config('gtsc.upi_id'), 'upi_id' => config('gtsc.upi_id'), 'payee_name' => config('gtsc.upi_payee'), 'mcc' => config('gtsc.upi_mcc')];
    }

    public static function delivery(): array
    {
        return StoreSetting::where('key', 'delivery')->first()?->value ?? ['enabled' => (bool) config('gtsc.shipping_enabled'), 'flat_paise' => (int) config('gtsc.shipping_paise'), 'free_above_paise' => (int) config('gtsc.free_shipping_paise')];
    }

    public static function email(): array
    {
        return StoreSetting::where('key', 'email')->first()?->value ?? ['live' => (bool) config('gtsc.email_live'), 'host' => in_array(config('mail.mailers.smtp.host'), ['smtp.hostinger.com', 'smtp.titan.email']) ? config('mail.mailers.smtp.host') : 'smtp.hostinger.com', 'username' => config('mail.mailers.smtp.username'), 'daily_limit' => (int) config('gtsc.email_daily_limit'), 'password' => config('mail.mailers.smtp.password')];
    }

    public static function applyEmail(): void
    {
        $stored = StoreSetting::where('key', 'email')->first();
        if (! $stored) {
            return;
        }
        $e = $stored->value;
        config(['gtsc.email_live' => $e['live'], 'gtsc.email_daily_limit' => $e['daily_limit'], 'mail.default' => 'smtp', 'mail.mailers.smtp.url' => null, 'mail.mailers.smtp.scheme' => 'smtps', 'mail.mailers.smtp.host' => $e['host'], 'mail.mailers.smtp.port' => 465, 'mail.mailers.smtp.username' => $e['username'], 'mail.mailers.smtp.password' => $e['password'] ?? null, 'mail.from.address' => $e['username'], 'mail.from.name' => 'GTSC']);
    }
}
