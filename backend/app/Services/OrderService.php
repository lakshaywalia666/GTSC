<?php

namespace App\Services;

use App\Models\GemReport;
use App\Models\Order;
use App\Models\Product;
use Illuminate\Support\Facades\DB;

class OrderService
{
    public function release(Order $order, string $status): void
    {
        DB::transaction(function () use ($order, $status) {
            $locked = Order::whereKey($order->id)->lockForUpdate()->firstOrFail();
            if (! in_array($locked->status, ['awaiting_payment', 'awaiting_verification']) || ! in_array($locked->payment_status, ['pending', 'submitted'])) {
                return;
            }
            foreach ($locked->items as $item) {
                Product::whereKey($item->product_id)->increment('stock', $item->quantity);
            }
            $locked->update(['status' => $status, 'payment_status' => $locked->payment_status === 'submitted' ? 'rejected' : 'pending', 'coupon_reserved' => false, 'reservation_expires_at' => null]);
            $locked->events()->create(['status' => $status, 'message' => $status === 'cancelled' ? 'Order cancelled. Reserved stock released.' : 'Payment reservation expired.']);
        });
    }

    public function paid(Order $order, string $paymentId): void
    {
        DB::transaction(function () use ($order, $paymentId) {
            $o = Order::whereKey($order->id)->lockForUpdate()->firstOrFail();
            if ($o->payment_status === 'paid') {
                return;
            }
            if ($o->status !== 'awaiting_payment') {
                $o->update(['payment_status' => 'paid', 'provider_payment_id' => $paymentId, 'status' => 'payment_review']);
                $o->events()->create(['status' => 'payment_review', 'message' => 'Payment received after the reservation closed. GTSC will confirm availability or arrange a refund.']);

                return;
            }
            $o->update(['status' => 'confirmed', 'payment_status' => 'paid', 'provider_payment_id' => $paymentId, 'reservation_expires_at' => null]);
            $o->events()->create(['status' => 'confirmed', 'message' => str_starts_with($paymentId, 'demo_') ? 'Demo order confirmed. No money was collected.' : 'Payment verified. Your order is confirmed.']);
            foreach ($o->items as $item) {
                $p = Product::find($item->product_id);
                if ($p?->report_number) {
                    GemReport::where('number', $p->report_number)->whereNull('user_id')->update(['user_id' => $o->user_id]);
                }
            }
        });
    }
}
