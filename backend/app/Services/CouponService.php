<?php

namespace App\Services;

use App\Models\Coupon;
use App\Models\Order;
use Illuminate\Validation\ValidationException;

class CouponService
{
    public function quote(?string $code, int $subtotal, int $userId, bool $lock = false): array
    {
        if (! $code) {
            return ['coupon' => null, 'discount_paise' => 0];
        }
        $q = Coupon::where('code', strtoupper(trim($code)));
        $c = ($lock ? $q->lockForUpdate() : $q)->first();
        $fail = fn ($message) => throw ValidationException::withMessages(['coupon_code' => $message]);
        if (! $c || ! $c->active || ($c->starts_at && now()->lt($c->starts_at)) || ($c->ends_at && now()->gte($c->ends_at))) {
            $fail('This coupon is unavailable or has expired.');
        }
        if ($subtotal < $c->min_subtotal_paise) {
            $fail('This order does not meet the coupon minimum.');
        }
        $uses = Order::where('coupon_id', $c->id)->where('coupon_reserved', true);
        if ($c->usage_limit && (clone $uses)->count() >= $c->usage_limit) {
            $fail('This coupon has reached its usage limit.');
        }
        if ((clone $uses)->where('user_id', $userId)->count() >= $c->per_customer_limit) {
            $fail('You have already used or reserved this coupon.');
        }
        $discount = $c->type === 'percent' ? intdiv($subtotal * $c->value, 100) : $c->value;
        if ($c->max_discount_paise) {
            $discount = min($discount, $c->max_discount_paise);
        }
        $discount = min($subtotal, $discount);
        if ($subtotal - $discount < 100) {
            $fail('The order must have at least ₹1 remaining after this coupon.');
        }

        return ['coupon' => $c, 'discount_paise' => $discount];
    }
}
