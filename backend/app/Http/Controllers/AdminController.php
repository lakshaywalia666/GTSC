<?php

namespace App\Http\Controllers;

use App\Models\GemReport;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use App\Support\Demo;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class AdminController extends Controller
{
    public function login()
    {
        return view('admin-login', ['demo' => Demo::enabled()]);
    }

    public function authenticate(Request $r)
    {
        $d = $r->validate(['email' => 'required|email', 'password' => 'required|string']);
        if (! Auth::attempt([...$d, 'role' => 'owner'])) {
            return back()->withErrors(['email' => 'Incorrect owner credentials.']);
        }
        $r->session()->regenerate();

        return redirect('/admin');
    }

    public function demo(Request $r)
    {
        abort_unless(Demo::enabled(), 404);
        Auth::login(User::where('email', 'owner@gtsc.test')->where('role', 'owner')->firstOrFail());
        $r->session()->regenerate();

        return redirect('/admin');
    }

    public function index()
    {
        return view('admin', ['products' => Product::orderBy('id')->get(), 'orders' => Order::with(['items', 'events'])->latest()->limit(100)->get(), 'reports' => GemReport::latest()->limit(100)->get(), 'demo' => Demo::enabled(),
            'claims' => DB::table('report_claims')->join('users', 'users.id', '=', 'report_claims.user_id')->join('gem_reports', 'gem_reports.id', '=', 'report_claims.gem_report_id')->where('report_claims.status', 'pending')->get(['report_claims.*', 'users.name', 'users.email', 'users.phone', 'gem_reports.number']),
            'requests' => DB::table('service_requests')->join('orders', 'orders.id', '=', 'service_requests.order_id')->select('service_requests.*', 'orders.number')->latest('service_requests.created_at')->limit(50)->get()]);
    }

    private function audit(Request $r, string $action, array $details): void
    {
        DB::table('audit_logs')->insert(['user_id' => $r->user()->id, 'action' => $action, 'details' => json_encode($details), 'created_at' => now(), 'updated_at' => now()]);
    }

    public function product(Request $r, ?Product $product = null)
    {
        $d = $r->validate(['name' => 'required|string|max:100', 'category' => 'required|string|max:40', 'description' => 'required|string|max:3000', 'price_rupees' => 'required|numeric|min:1|max:10000000', 'stock' => 'required|integer|min:0|max:100000', 'color_hex' => ['required', 'regex:/^#[0-9a-fA-F]{6}$/'], 'shape' => 'required|in:oval,emerald,round,bracelet', 'published' => 'nullable|boolean', 'featured' => 'nullable|boolean', 'weight' => 'nullable|string|max:80', 'origin' => 'nullable|string|max:100', 'treatment' => 'nullable|string|max:200', 'report_number' => 'nullable|string|max:50']);
        $a = collect($d)->except(['price_rupees', 'weight', 'origin', 'treatment'])->all();
        $a['price_paise'] = (int) round($d['price_rupees'] * 100);
        $a['specifications'] = ['Weight' => $d['weight'] ?? '', 'Origin' => $d['origin'] ?? '', 'Treatment' => $d['treatment'] ?? ''];
        $a['published'] = $r->boolean('published');
        $a['featured'] = $r->boolean('featured');
        $a['report_number'] = ! empty($d['report_number']) ? strtoupper(trim($d['report_number'])) : null;
        if (! $product?->exists) {
            $a['slug'] = Str::slug($d['name']).'-'.Str::lower(Str::random(5));
            $product = Product::create($a);
        } else {
            $product->update($a);
        }
        $this->audit($r, 'product.saved', ['id' => $product->id]);

        return back()->with('notice', 'Product saved.');
    }

    public function order(Request $r, Order $order)
    {
        $d = $r->validate(['status' => 'required|in:processing,packed,shipped,out_for_delivery,delivered', 'tracking_number' => 'nullable|string|max:100', 'tracking_url' => 'nullable|url:https|max:1000']);
        DB::transaction(function () use ($r, $order, $d) {
            $steps = ['confirmed', 'processing', 'packed', 'shipped', 'out_for_delivery', 'delivered'];
            $o = Order::whereKey($order->id)->lockForUpdate()->firstOrFail();
            $i = array_search($o->status, $steps, true);
            abort_unless($o->payment_status === 'paid' && $i !== false && ($steps[$i + 1] ?? '') === $d['status'], 422, 'Orders must progress one step at a time after verified payment.');
            if ($d['status'] === 'shipped') {
                abort_unless(! empty($d['tracking_number']) && ! empty($d['tracking_url']), 422, 'Add courier tracking details.');
            }
            $o->update($d);
            $o->events()->create(['status' => $d['status'], 'message' => 'GTSC updated your order to '.str_replace('_', ' ', $d['status']).'.']);
            $this->audit($r, 'order.updated', ['number' => $o->number, 'status' => $d['status']]);
        });

        return back()->with('notice', 'Order updated.');
    }

    public function claim(Request $r, int $claim)
    {
        $d = $r->validate(['decision' => 'required|in:approved,rejected']);
        DB::transaction(function () use ($r, $claim, $d) {
            $c = DB::table('report_claims')->where('id', $claim)->lockForUpdate()->first();
            abort_unless($c && $c->status === 'pending', 422);
            $report = GemReport::whereKey($c->gem_report_id)->lockForUpdate()->firstOrFail();
            if ($d['decision'] === 'approved') {
                abort_if($report->user_id && $report->user_id !== $c->user_id, 409, 'Resolve existing ownership before approving.');
                $report->update(['user_id' => $c->user_id]);
            }
            DB::table('report_claims')->where('id', $claim)->update(['status' => $d['decision'], 'updated_at' => now()]);
            $this->audit($r, 'report.claim.'.$d['decision'], ['claim' => $claim]);
        });

        return back()->with('notice', 'Claim reviewed.');
    }

    public function reportStatus(Request $r, GemReport $report)
    {
        $d = $r->validate(['status' => 'required|in:active,revoked']);
        $report->update($d);
        $this->audit($r, 'report.status', ['number' => $report->number, ...$d]);

        return back()->with('notice', 'Report updated.');
    }

    public function logout(Request $r)
    {
        Auth::logout();
        $r->session()->invalidate();
        $r->session()->regenerateToken();

        return redirect('/admin/login');
    }
}
