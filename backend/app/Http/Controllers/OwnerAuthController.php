<?php

namespace App\Http\Controllers;

use App\Mail\SignInCode;
use App\Models\User;
use App\Services\MailboxQuota;
use App\Services\StoreSettings;
use App\Support\Demo;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class OwnerAuthController extends Controller
{
    private function token(Request $r, User $user)
    {
        $token = $user->createToken('gtsc-owner', ['owner'], now()->addHours(12))->plainTextToken;
        $web = $r->header('X-GTSC-Client') === 'web';
        $response = response()->json(['user' => $user, 'token' => $web ? null : $token]);

        return $web ? $response->cookie('gtsc_owner_token', $token, 720, '/api/v1/owner', null, ! app()->environment('local'), true, false, 'Strict') : $response;
    }

    public function login(Request $r)
    {
        $d = $r->validate(['email' => 'required|email|max:254', 'password' => 'required|string|max:200']);
        $key = 'owner-login:'.hash('sha256', strtolower($d['email']).'|'.$r->ip());
        if (RateLimiter::tooManyAttempts($key, 5)) {
            return response()->json(['message' => 'Please wait before trying owner sign-in again.'], 429);
        }
        $user = User::where('email', strtolower(trim($d['email'])))->where('role', 'owner')->first();
        if (! $user || ! Hash::check($d['password'], $user->password)) {
            RateLimiter::hit($key, 900);
            throw ValidationException::withMessages(['email' => 'Incorrect owner credentials.']);
        }
        RateLimiter::clear($key);

        $sendKey = 'owner-code:'.$user->id;
        abort_if(RateLimiter::tooManyAttempts($sendKey, 3), 429, 'Please wait before requesting another owner code.');
        RateLimiter::hit($sendKey, 300);

        StoreSettings::applyEmail();
        $preview = Demo::enabled() && ! config('gtsc.email_live');
        if (! $preview) {
            abort_unless(config('gtsc.email_live'), 503, 'Enable live sign-in email before using production owner sign-in.');
            abort_unless(config('mail.default') === 'smtp' && config('mail.mailers.smtp.username') && config('mail.mailers.smtp.password'), 503, 'Configure the owner email mailbox before using production owner sign-in.');
            abort_unless(MailboxQuota::reserve(true), 429, 'The mailbox has reached its 24-hour sending allowance.');
        }
        $code = (string) random_int(100000, 999999);
        $id = (string) Str::uuid();
        DB::table('owner_login_challenges')->where('user_id', $user->id)->whereNull('consumed_at')->update(['consumed_at' => now()]);
        DB::table('owner_login_challenges')->insert(['id' => $id, 'user_id' => $user->id, 'code_hash' => Hash::make($code), 'password_fingerprint' => hash('sha256', $user->password), 'expires_at' => now()->addMinutes(5), 'created_at' => now(), 'updated_at' => now()]);
        if (! $preview) {
            try {
                Mail::to($user->email)->send(new SignInCode($code, true));
            } catch (\Throwable $e) {
                DB::table('owner_login_challenges')->where('id', $id)->delete();
                report($e);
                abort(503, 'Unable to send the owner sign-in code. Please try again.');
            }
        }

        return ['challenge_id' => $id, 'expires_in' => 300, ...($preview ? ['demo_code' => $code] : [])];
    }

    public function verify(Request $r)
    {
        $d = $r->validate(['challenge_id' => 'required|uuid', 'code' => 'required|digits:6']);
        $user = DB::transaction(function () use ($d) {
            $c = DB::table('owner_login_challenges')->where('id', $d['challenge_id'])->lockForUpdate()->first();
            if (! $c || $c->consumed_at || $c->attempts >= 5 || now()->greaterThan($c->expires_at)) {
                return null;
            }
            DB::table('owner_login_challenges')->where('id', $c->id)->increment('attempts');
            $user = User::whereKey($c->user_id)->where('role', 'owner')->first();
            if (! $user || ! hash_equals($c->password_fingerprint, hash('sha256', $user->password)) || ! Hash::check($d['code'], $c->code_hash)) {
                return null;
            }
            DB::table('owner_login_challenges')->where('id', $c->id)->update(['consumed_at' => now()]);

            return $user;
        });
        if (! $user) {
            throw ValidationException::withMessages(['code' => 'This owner code is incorrect, expired or already used.']);
        }

        return $this->token($r, $user);
    }

    public function demo(Request $r)
    {
        abort_unless(Demo::enabled(), 404);

        return $this->token($r, User::where('email', 'owner@gtsc.test')->where('role', 'owner')->firstOrFail());
    }

    public function logout(Request $r)
    {
        $r->user()->currentAccessToken()->delete();

        return response()->json(['message' => 'Signed out.'])->withoutCookie('gtsc_owner_token', '/api/v1/owner');
    }
}
