<?php

namespace App\Http\Controllers;

use App\Models\StoreSetting;
use App\Services\StoreSettings;
use App\Support\Demo;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class SettingsController extends Controller
{
    public function show()
    {
        $email = StoreSettings::email();
        $configured = ! empty($email['password']);
        unset($email['password']);

        return ['payment' => StoreSettings::payment(), 'delivery' => StoreSettings::delivery(), 'email' => [...$email, 'password_configured' => $configured], 'demo' => Demo::enabled()];
    }

    public function save(Request $r, OwnerController $owner)
    {
        $d = $r->validate(['current_password' => 'nullable|string|max:200', 'bank_checked' => 'required|accepted', 'payment.enabled' => 'required|boolean', 'payment.upi_id' => ['nullable', 'string', 'max:150', 'regex:/^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+$/'], 'payment.payee_name' => 'nullable|string|max:100', 'payment.mcc' => ['nullable', 'regex:/^[0-9]{4}$/'], 'delivery.enabled' => 'required|boolean', 'delivery.flat_paise' => 'required|integer|min:0|max:1000000', 'delivery.free_above_paise' => 'required|integer|min:0|max:100000000', 'email.live' => 'required|boolean', 'email.host' => 'required|in:smtp.hostinger.com,smtp.titan.email', 'email.username' => 'nullable|email|max:254', 'email.password' => 'nullable|string|max:1000', 'email.daily_limit' => 'required|integer|min:1|max:3000']);
        abort_unless(Demo::enabled() || Hash::check($d['current_password'] ?? '', $r->user()->password), 422, 'Confirm your owner password to change business settings.');
        if ($d['payment']['enabled']) {
            abort_unless(! empty($d['payment']['upi_id']) && ! empty($d['payment']['payee_name']), 422, 'Add the merchant UPI ID and bank-registered payee name first.');
        }
        $old = StoreSettings::email();
        $password = $d['email']['password'] ?? null;
        if (! $password && ($old['host'] ?? '') === $d['email']['host'] && ($old['username'] ?? '') === ($d['email']['username'] ?? '')) {
            $password = $old['password'] ?? null;
        }
        $d['email']['password'] = $password;
        if ($d['email']['live']) {
            abort_unless(! empty($d['email']['username']) && ! empty($password), 422, 'Enter the mailbox address and password before enabling live email.');
        }
        DB::transaction(function () use ($d, $r, $owner) {
            foreach (['payment', 'delivery', 'email'] as $key) {
                StoreSetting::updateOrCreate(['key' => $key], ['value' => $d[$key]]);
            }
            $owner->audit($r, 'owner.settings.saved', ['sections' => ['payment', 'delivery', 'email']]);
        });

        return $this->show();
    }
}
