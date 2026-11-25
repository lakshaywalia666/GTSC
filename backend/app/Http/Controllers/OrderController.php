<?php

namespace App\Http\Controllers;

use App\Models\Category;
use App\Models\Order;
use App\Models\Product;
use App\Services\CouponService;
use App\Services\OrderService;
use App\Services\StoreSettings;
use App\Support\Demo;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class OrderController extends Controller
{
    public function index(Request $r)
    {
        return ['data' => Order::where('user_id', $r->user()->id)->with(['items', 'events'])->latest()->limit(100)->get()];
    }

    public function owned(Request $r, string $number): Order
    {
        return Order::where('user_id', $r->user()->id)->where('number', $number)->firstOrFail();
    }

    public function show(Request $r, string $number)
    {
        return ['data' => $this->owned($r, $number)->load(['items', 'events'])];
    }

    public function store(Request $r)
    {
        $d = $r->validate([
            'idempotency_key' => 'required|uuid', 'items' => 'required|array|min:1|max:30',
            'items.*.product_id' => 'required|integer|distinct', 'items.*.quantity' => 'required|integer|min:1|max:10',
            'address.name' => 'required|string|min:2|max:80', 'address.phone' => ['required', 'regex:/^[6-9]\d{9}$/'],
            'address.line1' => 'required|string|min:5|max:200', 'address.city' => 'required|string|max:80',
            'address.state' => 'required|string|max:80', 'address.pincode' => ['required', 'regex:/^[1-9]\d{5}$/'],
            'coupon_code' => 'nullable|string|max:32',
        ]);
        abort_unless(Demo::enabled() || (StoreSettings::delivery()['enabled'] && UpiController::ready()), 503, 'Checkout will open after GTSC activates merchant UPI and delivery.');
        $order = DB::transaction(function () use ($d, $r) {
            $old = Order::where('user_id', $r->user()->id)->where('idempotency_key', $d['idempotency_key'])->first();
            if ($old) {
                return $old;
            }
            $subtotal = 0;
            $lines = [];
            $items = collect($d['items'])->sortBy('product_id');
            foreach ($items as $line) {
                $p = Product::whereKey($line['product_id'])->where('published', true)->whereNotIn('category', Category::where('active', false)->pluck('name'))->lockForUpdate()->first();
                if (! $p || $p->stock < $line['quantity']) {
                    throw ValidationException::withMessages(['items' => ($p?->name ?? 'An item').' is no longer available in that quantity.']);
                }
                $updated = Product::whereKey($p->id)->where('stock', '>=', $line['quantity'])->decrement('stock', $line['quantity']);
                if (! $updated) {
                    throw ValidationException::withMessages(['items' => 'This piece was just reserved by another customer.']);
                }
                $subtotal += $p->price_paise * $line['quantity'];
                $lines[] = ['product_id' => $p->id, 'name' => $p->name, 'unit_price_paise' => $p->price_paise, 'quantity' => $line['quantity']];
            }
            $delivery = StoreSettings::delivery();
            $shipping = $subtotal >= $delivery['free_above_paise'] ? 0 : $delivery['flat_paise'];
            $offer = app(CouponService::class)->quote($d['coupon_code'] ?? null, $subtotal, $r->user()->id, true);
            $o = Order::create(['number' => 'GT-'.strtoupper(Str::random(10)), 'user_id' => $r->user()->id, 'idempotency_key' => $d['idempotency_key'], 'subtotal_paise' => $subtotal, 'shipping_paise' => $shipping, 'discount_paise' => $offer['discount_paise'], 'coupon_id' => $offer['coupon']?->id, 'coupon_code' => $offer['coupon']?->code, 'coupon_reserved' => $offer['coupon'] !== null, 'total_paise' => $subtotal + $shipping - $offer['discount_paise'], 'address' => $d['address'], 'reservation_expires_at' => now()->addMinutes(20)]);
            $o->items()->createMany($lines);
            $o->events()->create(['status' => 'awaiting_payment', 'message' => 'Order created. Your pieces are reserved for 20 minutes.']);

            return $o;
        }, 3);

        return response()->json(['data' => $order->load(['items', 'events'])], 201);
    }

    public function cancel(Request $r, string $number, OrderService $service)
    {
        $o = $this->owned($r, $number);
        abort_unless($o->status === 'awaiting_payment' && $o->payment_status === 'pending', 422, 'For paid orders, please submit a cancellation request.');
        $service->release($o, 'cancelled');

        return ['data' => $o->fresh()->load(['items', 'events'])];
    }

    public function requestService(Request $r, string $number)
    {
        $o = $this->owned($r, $number);
        $d = $r->validate(['type' => 'required|in:cancellation,return,support', 'reason' => 'required|string|min:10|max:2000']);
        DB::table('service_requests')->insert(['user_id' => $r->user()->id, 'order_id' => $o->id, ...$d, 'created_at' => now(), 'updated_at' => now()]);

        return response()->json(['message' => 'GTSC has received your request and will review it.'], 201);
    }
}
