<?php

use App\Models\Order;
use App\Models\User;
use App\Services\OrderService;
use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schedule;

Artisan::command('gtsc:owner {email}', function () {
    $email = strtolower(trim($this->argument('email')));
    if (! filter_var($email, FILTER_VALIDATE_EMAIL)) {
        $this->error('Enter a valid email.');

        return 1;
    }
    $password = $this->secret('Owner password (at least 14 characters)');
    if (strlen($password ?? '') < 14) {
        $this->error('Use at least 14 characters.');

        return 1;
    }
    $u = User::firstOrNew(['email' => $email]);
    DB::transaction(function () use ($u, $password) {
        $u->forceFill(['name' => $u->name ?: 'GTSC Owner', 'role' => 'owner', 'password' => $password])->save();
        $u->tokens()->delete();
    });
    $this->info('Owner account configured. Previous sign-in sessions have been revoked.');
})->purpose('Configure an owner account');
Schedule::call(function () {
    Order::where('status', 'awaiting_payment')->where('payment_status', 'pending')->where('reservation_expires_at', '<', now())->each(fn ($o) => app(OrderService::class)->release($o, 'expired'));
    DB::table('otp_challenges')->where('expires_at', '<', now()->subDay())->delete();
    DB::table('otp_mail_sends')->where('created_at', '<', now()->subDays(2))->delete();
    DB::table('owner_login_challenges')->where('expires_at', '<', now()->subDay())->delete();
})->name('gtsc-maintenance')->everyMinute()->withoutOverlapping();

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');
