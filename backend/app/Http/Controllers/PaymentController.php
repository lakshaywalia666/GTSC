<?php

namespace App\Http\Controllers;

use App\Models\Order;
use App\Services\OrderService;
use App\Support\Demo;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;

class PaymentController extends Controller
{
    private function owned(Request $r, string $number): Order
    {
        return Order::where('user_id', $r->user()->id)->where('number', $number)->firstOrFail();
    }

    public function create(Request $r, string $number)
    {
        abort_unless(config('gtsc.payment_driver') === 'razorpay', 503, 'This payment method is unavailable. Use merchant UPI.');
        $o = $this->owned($r, $number);
        abort_unless($o->status === 'awaiting_payment' && $o->reservation_expires_at?->isFuture(), 422, 'This reservation has closed.');
        abort_unless(config('gtsc.razorpay_key') && config('gtsc.razorpay_secret'), 503, 'Live payment is not configured.');

        return Cache::lock('pay:'.$o->id, 30)->block(3, function () use ($o) {
            $o->refresh();
            abort_if($o->payment_status === 'setup_review', 409, 'Payment setup needs GTSC review. Please contact support before retrying.');
            if (! $o->provider_order_id) {
                // Record uncertainty before making an external call. Never blindly recreate an order after a network timeout.
                $o->update(['payment_status' => 'setup_review']);
                $res = Http::timeout(15)->withBasicAuth(config('gtsc.razorpay_key'), config('gtsc.razorpay_secret'))->post('https://api.razorpay.com/v1/orders', ['amount' => $o->total_paise, 'currency' => 'INR', 'receipt' => $o->number]);
                abort_unless($res->successful() && $res->json('id'), 502, 'Unable to start payment. Please contact GTSC.');
                $o->update(['provider_order_id' => $res->json('id'), 'payment_status' => 'pending']);
            }

            return ['key' => config('gtsc.razorpay_key'), 'provider_order_id' => $o->provider_order_id, 'amount' => $o->total_paise, 'currency' => 'INR'];
        });
    }

    public function verify(Request $r, string $number, OrderService $service)
    {
        $o = $this->owned($r, $number);
        $d = $r->validate(['payment_id' => 'required|string|max:80', 'signature' => 'required|string|size:64']);
        abort_unless($o->provider_order_id && config('gtsc.razorpay_secret'), 422);
        $expected = hash_hmac('sha256', $o->provider_order_id.'|'.$d['payment_id'], config('gtsc.razorpay_secret'));
        abort_unless(hash_equals($expected, $d['signature']), 422, 'Payment signature could not be verified.');
        $p = Http::timeout(12)->withBasicAuth(config('gtsc.razorpay_key'), config('gtsc.razorpay_secret'))->get('https://api.razorpay.com/v1/payments/'.rawurlencode($d['payment_id']))->throw()->json();
        abort_unless(($p['order_id'] ?? '') === $o->provider_order_id && ($p['amount'] ?? 0) === $o->total_paise && ($p['currency'] ?? '') === 'INR', 422);
        if (($p['status'] ?? '') === 'captured') {
            $service->paid($o, $d['payment_id']);
        }

        return ['data' => $o->fresh()->load(['items', 'events'])];
    }

    public function demo(Request $r, string $number, OrderService $service)
    {
        abort_unless(Demo::enabled(), 404);
        $o = $this->owned($r, $number);
        abort_unless($o->status === 'awaiting_payment' && $o->reservation_expires_at?->isFuture(), 422, 'This reservation has closed.');
        $service->paid($o, 'demo_'.$o->number);

        return ['data' => $o->fresh()->load(['items', 'events']), 'message' => 'Demo order confirmed. No money was collected.'];
    }

    public function webhook(Request $r, OrderService $service)
    {
        $secret = config('gtsc.razorpay_webhook_secret');
        abort_unless($secret && hash_equals(hash_hmac('sha256', $r->getContent(), $secret), $r->header('X-Razorpay-Signature', '')), 400, 'Invalid webhook signature.');
        $eventId = $r->header('X-Razorpay-Event-Id');
        abort_unless(is_string($eventId) && strlen($eventId) <= 150, 400);
        DB::transaction(function () use ($r, $service, $eventId) {
            if (! DB::table('payment_events')->insertOrIgnore(['provider_event_id' => $eventId, 'type' => $r->input('event', 'unknown'), 'created_at' => now(), 'updated_at' => now()])) {
                return;
            }
            if ($r->input('event') === 'payment.captured') {
                $p = $r->input('payload.payment.entity', []);
                $o = Order::where('provider_order_id', $p['order_id'] ?? '')->first();
                if ($o && ($p['currency'] ?? '') === 'INR' && ($p['amount'] ?? 0) === $o->total_paise) {
                    $service->paid($o, $p['id']);
                }
            }
            DB::table('payment_events')->where('provider_event_id', $eventId)->update(['processed_at' => now()]);
        });

        return ['received' => true];
    }
}
