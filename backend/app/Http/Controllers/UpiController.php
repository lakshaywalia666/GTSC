<?php

namespace App\Http\Controllers;

use App\Models\ManualPayment;
use App\Models\Order;
use App\Services\OrderService;
use App\Services\StoreSettings;
use App\Support\Demo;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class UpiController extends Controller
{
    public static function ready(): bool
    {
        $p = StoreSettings::payment();

        return config('gtsc.payment_driver') === 'manual_upi' && ! empty($p['enabled']) && ! empty($p['upi_id']) && ! empty($p['payee_name']);
    }

    public function details(Request $r, string $number, OrderController $orders)
    {
        $o = $orders->owned($r, $number);
        abort_unless(Demo::enabled() || self::ready(), 503, 'GTSC has not activated merchant UPI yet.');
        abort_unless($o->status === 'awaiting_payment' && $o->payment_status === 'pending' && $o->reservation_expires_at?->isFuture(), 422, 'The payment window has closed. Check this order before paying.');
        $demo = Demo::enabled();
        $payee = DB::transaction(function () use ($o, $demo) {
            $locked = Order::whereKey($o->id)->lockForUpdate()->firstOrFail();
            if ($locked->upi_details) {
                return $locked->upi_details;
            }
            $p = $demo ? ['upi_id' => null, 'payee_name' => 'GTSC demonstration', 'mcc' => null, 'demo' => true] : [...StoreSettings::payment(), 'demo' => false];
            $locked->update(['upi_details' => $p]);

            return $p;
        });
        $demo = $demo || ($payee['demo'] ?? false);
        $payload = ['pa' => $payee['upi_id'], 'pn' => $payee['payee_name'], 'tr' => $o->number, 'tn' => 'GTSC order '.$o->number, 'am' => number_format($o->total_paise / 100, 2, '.', ''), 'cu' => 'INR'];
        if (! empty($payee['mcc'])) {
            $payload['mc'] = $payee['mcc'];
        }
        $uri = $demo ? null : 'upi://pay?'.http_build_query($payload, '', '&', PHP_QUERY_RFC3986);

        return ['demo' => $demo, 'payee' => $payee['payee_name'], 'upi_id' => $payee['upi_id'], 'amount_paise' => $o->total_paise, 'order_number' => $o->number, 'expires_at' => $o->reservation_expires_at, 'upi_uri' => $uri, 'qr_payload' => $demo ? 'GTSC DEMO | '.$o->number.' | INR '.number_format($o->total_paise / 100, 2, '.', '').' | NOT PAYABLE' : $uri];
    }

    public function submit(Request $r, string $number, OrderController $orders)
    {
        abort_unless(Demo::enabled() || self::ready(), 503, 'Merchant UPI is not active yet.');
        $d = $r->validate(['reference' => ['required', 'regex:/^[0-9]{12}$/']]);
        $owned = $orders->owned($r, $number);
        $o = DB::transaction(function () use ($owned, $d) {
            $o = Order::whereKey($owned->id)->lockForUpdate()->firstOrFail();
            $old = ManualPayment::where('order_id', $o->id)->first();
            if ($old) {
                abort_unless($old->reference === $d['reference'], 409, 'A payment reference has already been submitted for this order.');

                return $o;
            }
            abort_unless($o->payment_status === 'pending' && in_array($o->status, ['awaiting_payment', 'expired', 'cancelled']), 422, 'This order cannot accept a payment reference.');
            if (ManualPayment::where('reference', $d['reference'])->exists()) {
                throw ValidationException::withMessages(['reference' => 'This reference is already attached to an order. Contact GTSC if you need help.']);
            }
            $onTime = $o->status === 'awaiting_payment' && $o->reservation_expires_at?->isFuture();
            if ($o->status === 'awaiting_payment' && ! $onTime) {
                app(OrderService::class)->release($o, 'expired');
            }
            ManualPayment::create(['order_id' => $o->id, 'reference' => $d['reference'], 'expected_paise' => $o->total_paise]);
            $o->update(['status' => $onTime ? 'awaiting_verification' : 'payment_review', 'payment_status' => 'submitted', 'reservation_expires_at' => null]);
            $o->events()->create(['status' => $o->status, 'message' => $onTime ? 'Payment reference received. GTSC will check the bank receipt before confirming.' : 'Payment reference received after the reservation closed. GTSC will check receipt and availability.']);

            return $o;
        }, 3);

        return ['data' => $o->load(['items', 'events'])];
    }

    public function pending()
    {
        return ['data' => ManualPayment::with('order.items')->latest()->limit(100)->get()];
    }

    public function review(Request $r, ManualPayment $payment, OwnerController $owner, OrderService $service)
    {
        $d = $r->validate(['decision' => 'required|in:confirmed,rejected', 'bank_checked' => 'required|accepted', 'received_paise' => 'required|integer|min:0', 'bank_reference' => ['required', 'regex:/^[0-9]{12}$/'], 'note' => 'required|string|min:5|max:1000']);
        $o = DB::transaction(function () use ($r, $payment, $owner, $service, $d) {
            $o = Order::whereKey($payment->order_id)->lockForUpdate()->firstOrFail();
            $p = ManualPayment::whereKey($payment->id)->lockForUpdate()->firstOrFail();
            if ($p->status !== 'pending') {
                abort_unless($p->status === $d['decision'], 409, 'This payment has already been reviewed.');

                return $o;
            }
            abort_unless($d['bank_reference'] === $p->reference, 422, 'Match the submitted reference with the bank transaction.');
            if ($d['decision'] === 'confirmed') {
                abort_unless($d['received_paise'] === $o->total_paise, 422, 'The received amount must match this order. Record a review note for mismatches and resolve them before confirmation.');
                if ($o->status === 'awaiting_verification') {
                    $o->update(['status' => 'awaiting_payment']);
                }
                $service->paid($o, 'upi_'.$p->reference);
            } else {
                if ($o->status === 'awaiting_verification') {
                    $service->release($o, 'cancelled');
                } else {
                    $o->update(['payment_status' => 'rejected']);
                }
            }
            $p->update(['status' => $d['decision'], 'received_paise' => $d['received_paise'], 'reviewed_by' => $r->user()->id, 'review_note' => $d['note'], 'reviewed_at' => now()]);
            $owner->audit($r, 'owner.upi.'.$d['decision'], ['order' => $o->number, 'reference' => $p->reference, 'received_paise' => $d['received_paise']]);

            return $o->fresh();
        }, 3);

        return ['data' => $o->load(['items', 'events'])];
    }
}
