<?php

namespace App\Http\Controllers;

use App\Models\Category;
use App\Models\Coupon;
use App\Models\GemReport;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use App\Services\ReportPdf;
use App\Support\Demo;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class OwnerController extends Controller
{
    public function audit(Request $r, string $action, array $details): void
    {
        DB::table('audit_logs')->insert(['user_id' => $r->user()->id, 'action' => $action, 'details' => json_encode($details), 'created_at' => now(), 'updated_at' => now()]);
    }

    public function dashboard()
    {
        return ['products' => Product::count(), 'orders_to_pack' => Order::where('payment_status', 'paid')->whereIn('status', ['confirmed', 'processing', 'packed'])->count(), 'draft_reports' => GemReport::where('status', 'draft')->count(), 'payment_reviews' => DB::table('manual_payments')->where('status', 'pending')->count()];
    }

    public function products()
    {
        return ['data' => Product::latest()->limit(200)->get()];
    }

    public function categories()
    {
        return ['data' => Category::orderBy('sort_order')->get()];
    }

    public function coupons()
    {
        return ['data' => Coupon::latest()->get()];
    }

    public function orders()
    {
        return ['data' => Order::with(['items', 'events'])->latest()->limit(100)->get()];
    }

    public function reports()
    {
        return ['data' => GemReport::with('customer:id,email')->latest()->get()->map(fn ($report) => [...$report->toArray(), 'customer_email' => $report->customer?->email, 'photo_url' => $report->photo_id ? '/api/v1/owner/media/'.$report->photo_id : null])];
    }

    public function product(Request $r, ?Product $product = null)
    {
        $d = $r->validate(['name' => 'required|string|max:100', 'category' => 'required|string|max:40|exists:categories,name', 'description' => 'required|string|max:3000', 'price_paise' => 'required|integer|min:100|max:1000000000', 'stock' => 'required|integer|min:0|max:100000', 'expected_stock' => 'nullable|integer|min:0', 'color_hex' => ['required', 'regex:/^#[0-9a-fA-F]{6}$/'], 'shape' => 'required|in:oval,emerald,round,bracelet', 'published' => 'required|boolean', 'featured' => 'required|boolean', 'specifications' => 'required|array', 'specifications.*' => 'nullable|string|max:200', 'gallery_ids' => 'present|array|max:5', 'gallery_ids.*' => 'integer|distinct|exists:media_assets,id', 'report_number' => 'nullable|string|max:50|exists:gem_reports,number']);
        abort_unless(Category::where('name', $d['category'])->where('active', true)->exists(), 422, 'Choose an active category.');
        if ($d['published'] && ! Demo::enabled()) {
            abort_unless(count($d['gallery_ids']), 422, 'Add an actual product photograph before publishing.');
        }
        if ($d['published'] && ! empty($d['report_number'])) {
            abort_unless(GemReport::where('number', $d['report_number'])->where('status', 'active')->exists(), 422, 'Issue the linked report before publishing this piece.');
        }
        $saved = DB::transaction(function () use ($product, $d, $r) {
            $values = collect($d)->except('expected_stock')->all();
            if ($product?->exists) {
                $p = Product::whereKey($product->id)->lockForUpdate()->firstOrFail();
                abort_unless(isset($d['expected_stock']) && $p->stock === $d['expected_stock'], 409, 'Stock changed while you were editing. Refresh this product before saving.');
                $p->update($values);
            } else {
                $p = Product::create([...$values, 'slug' => Str::slug($d['name']).'-'.Str::lower(Str::random(6))]);
            }
            $this->audit($r, 'owner.product.saved', ['id' => $p->id, 'published' => $p->published]);

            return $p;
        });

        return ['data' => $saved];
    }

    public function category(Request $r, ?Category $category = null)
    {
        $d = $r->validate(['name' => ['required', 'string', 'max:40', Rule::unique('categories')->ignore($category?->id)], 'active' => 'required|boolean', 'sort_order' => 'required|integer|min:0|max:1000']);
        $c = DB::transaction(function () use ($category, $d, $r) {
            if ($category?->exists) {
                $old = $category->name;
                $category->update($d);
                Product::where('category', $old)->update(['category' => $d['name']]);
                $c = $category;
            } else {
                $c = Category::create([...$d, 'slug' => (Str::slug($d['name']) ?: 'category').'-'.Str::lower(Str::random(6))]);
            }
            $this->audit($r, 'owner.category.saved', ['id' => $c->id]);

            return $c;
        });

        return ['data' => $c];
    }

    public function coupon(Request $r, ?Coupon $coupon = null)
    {
        $r->merge(['code' => strtoupper(trim((string) $r->input('code')))]);
        $d = $r->validate(['code' => ['required', 'regex:/^[A-Z0-9_-]{3,32}$/', Rule::unique('coupons')->ignore($coupon?->id)], 'type' => 'required|in:percent,fixed', 'value' => 'required|integer|min:1|max:100000000', 'min_subtotal_paise' => 'required|integer|min:0', 'max_discount_paise' => 'nullable|integer|min:1', 'usage_limit' => 'nullable|integer|min:1', 'per_customer_limit' => 'required|integer|min:1|max:100', 'starts_at' => 'nullable|date', 'ends_at' => 'nullable|date', 'active' => 'required|boolean']);
        if (! empty($d['starts_at']) && ! empty($d['ends_at'])) {
            abort_unless(strtotime($d['ends_at']) > strtotime($d['starts_at']), 422, 'The expiry must be after the offer starts.');
        }
        abort_if($d['type'] === 'percent' && $d['value'] > 90, 422, 'Percentage coupons can be between 1% and 90%.');
        $c = $coupon?->exists ? tap($coupon)->update($d) : Coupon::create($d);
        $this->audit($r, 'owner.coupon.saved', ['id' => $c->id, 'code' => $c->code]);

        return ['data' => $c];
    }

    public function report(Request $r, ?GemReport $report = null)
    {
        $d = $r->validate(['number' => ['nullable', 'regex:/^[A-Z0-9-]{3,50}$/', Rule::unique('gem_reports')->ignore($report?->id)], 'issued_at' => 'required|date_format:Y-m-d', 'species' => 'required|string|max:100', 'variety' => 'required|string|max:100', 'weight' => 'required|string|max:80', 'color' => 'required|string|max:80', 'cut' => 'required|string|max:100', 'dimensions' => 'nullable|string|max:100', 'comments' => 'nullable|string|max:1000', 'photo_id' => 'nullable|integer|exists:media_assets,id', 'customer_email' => 'nullable|email|exists:users,email']);
        $saved = DB::transaction(function () use ($report, $d, $r) {
            $values = collect($d)->except(['customer_email', 'number'])->all();
            $values['user_id'] = empty($d['customer_email']) ? null : User::where('email', $d['customer_email'])->value('id');
            if ($report?->exists) {
                $p = GemReport::whereKey($report->id)->lockForUpdate()->firstOrFail();
                abort_unless($p->status === 'draft', 422, 'Issued report details are locked. Revoke it and create a new report to correct its details.');
                $p->update($values);
            } else {
                $p = GemReport::create([...$values, 'number' => $d['number'] ?? ((Demo::enabled() ? 'GTSC-DEMO-' : 'GTSC-').now()->format('Y').'-'.strtoupper(Str::random(8))), 'status' => 'draft', 'is_sample' => Demo::enabled()]);
            }
            $this->audit($r, 'owner.report.draft', ['id' => $p->id]);

            return $p;
        });

        return ['data' => $saved];
    }

    public function preview(GemReport $report, ReportPdf $pdf)
    {
        return response($pdf->bytes($report))->header('Content-Type', 'application/pdf')->header('Content-Disposition', 'inline; filename="report-preview.pdf"')->header('Cache-Control', 'no-store');
    }

    public function issue(Request $r, GemReport $report, ReportPdf $pdf)
    {
        $r->validate(['reviewed' => 'required|accepted']);
        $saved = DB::transaction(function () use ($report, $pdf, $r) {
            $p = GemReport::whereKey($report->id)->lockForUpdate()->firstOrFail();
            abort_unless($p->status === 'draft', 422, 'Only a reviewed draft can be issued.');
            $p->status = 'active';
            $path = 'reports/'.$p->id.'/'.Str::uuid().'.pdf';
            Storage::disk('local')->put($path, $pdf->bytes($p));
            $p->pdf_path = $path;
            $p->save();
            $this->audit($r, 'owner.report.issued', ['number' => $p->number, 'sample' => $p->is_sample]);

            return $p;
        });

        return ['data' => $saved];
    }

    public function reportStatus(Request $r, GemReport $report)
    {
        $r->validate(['status' => 'required|in:revoked']);
        $report = DB::transaction(function () use ($report, $r) {
            $current = GemReport::whereKey($report->id)->lockForUpdate()->firstOrFail();
            abort_unless($current->status === 'active', 422, 'Only issued active reports can be revoked.');
            $current->update(['status' => 'revoked']);
            if (Schema::hasTable('reports')) {
                DB::table('reports')->where('reportNo', $current->number)->update(['reportStatus' => 'revoked']);
            }
            $this->audit($r, 'owner.report.revoked', ['number' => $current->number]);

            return $current;
        }, 3);

        return ['data' => $report];
    }

    public function tracking(Request $r, Order $order)
    {
        $d = $r->validate(['status' => 'required|in:processing,packed,shipped,out_for_delivery,delivered', 'tracking_number' => 'nullable|string|max:100', 'tracking_url' => 'nullable|url:https|max:1000']);
        $saved = DB::transaction(function () use ($order, $d, $r) {
            $o = Order::whereKey($order->id)->lockForUpdate()->firstOrFail();
            $steps = ['confirmed', 'processing', 'packed', 'shipped', 'out_for_delivery', 'delivered'];
            $i = array_search($o->status, $steps, true);
            abort_unless($o->payment_status === 'paid' && $i !== false && ($steps[$i + 1] ?? null) === $d['status'], 422, 'Advance one step after payment is verified.');
            if ($d['status'] === 'shipped') {
                abort_unless(! empty($d['tracking_number']) && ! empty($d['tracking_url']), 422, 'Add a tracking number and HTTPS courier link.');
            }
            $o->update([...$d, 'tracking_number' => $d['tracking_number'] ?? $o->tracking_number, 'tracking_url' => $d['tracking_url'] ?? $o->tracking_url]);
            $o->events()->create(['status' => $o->status, 'message' => 'GTSC updated your order to '.str_replace('_', ' ', $o->status).'.']);
            $this->audit($r, 'owner.tracking.updated', ['order' => $o->number, 'status' => $o->status]);

            return $o->load(['items', 'events']);
        });

        return ['data' => $saved];
    }
}
