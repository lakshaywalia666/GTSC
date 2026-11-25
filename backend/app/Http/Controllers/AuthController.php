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

class AuthController extends Controller
{
    public function send(Request $request)
    {
        StoreSettings::applyEmail();
        $input = $request->validate(['identifier' => 'required|email:rfc|max:254']);
        $identifier = strtolower(trim($input['identifier']));
        $preview = Demo::enabled() && ! config('gtsc.email_live');
        $rateKey = 'otp:'.hash('sha256', $identifier);
        if (RateLimiter::tooManyAttempts($rateKey, 3)) {
            return response()->json(['message' => 'Please wait before requesting another code.'], 429);
        }
        RateLimiter::hit($rateKey, 300);
        if (! $preview && ! config('gtsc.email_live')) {
            return response()->json(['message' => 'Email sign-in is currently disabled.'], 503);
        }
        if (! $preview && (config('mail.default') !== 'smtp' || ! config('mail.mailers.smtp.host') || ! config('mail.mailers.smtp.username') || ! config('mail.mailers.smtp.password'))) {
            return response()->json(['message' => 'Email sign-in is not configured yet.'], 503);
        }
        if (! $preview && ! MailboxQuota::reserve()) {
            return response()->json(['message' => 'Email sign-in has reached its 24-hour sending allowance. Please try again later.'], 429);
        }
        $code = (string) random_int(100000, 999999);
        $challenge = (string) Str::uuid();
        DB::table('otp_challenges')->where('identifier', $identifier)->whereNull('consumed_at')->update(['consumed_at' => now()]);
        DB::table('otp_challenges')->insert(['id' => $challenge, 'identifier' => $identifier, 'code_hash' => Hash::make($code), 'expires_at' => now()->addMinutes(5), 'created_at' => now(), 'updated_at' => now()]);
        if (! $preview) {
            try {
                Mail::to($identifier)->send(new SignInCode($code));
            } catch (\Throwable $e) {
                DB::table('otp_challenges')->where('id', $challenge)->delete();
                report($e);

                return response()->json(['message' => 'We could not send your code. Please try again.'], 503);
            }
        }

        return response()->json(['challenge_id' => $challenge, 'expires_in' => 300, ...($preview ? ['demo_code' => $code] : [])]);
    }

    public function verify(Request $request)
    {
        $data = $request->validate(['challenge_id' => 'required|uuid', 'code' => 'required|digits:6']);
        $outcome = DB::transaction(function () use ($data) {
            $c = DB::table('otp_challenges')->where('id', $data['challenge_id'])->lockForUpdate()->first();
            if (! $c || ! filter_var($c->identifier, FILTER_VALIDATE_EMAIL) || $c->consumed_at || $c->attempts >= 5 || now()->greaterThan($c->expires_at)) {
                return null;
            }
            DB::table('otp_challenges')->where('id', $c->id)->increment('attempts');
            if (! Hash::check($data['code'], $c->code_hash)) {
                return null;
            }
            DB::table('otp_challenges')->where('id', $c->id)->update(['consumed_at' => now()]);
            $isEmail = str_contains($c->identifier, '@');
            $field = $isEmail ? 'email' : 'phone';
            $user = User::firstOrCreate([$field => $c->identifier], ['name' => '', 'password' => Str::random(64), 'role' => 'customer']);
            $user->forceFill([$isEmail ? 'email_verified_at' : 'phone_verified_at' => now()])->save();

            return $user;
        });
        if (! $outcome) {
            throw ValidationException::withMessages(['code' => 'This code is incorrect, expired, or already used.']);
        }
        $token = $outcome->createToken('gtsc-customer', ['customer'], now()->addDays(14))->plainTextToken;
        $body = ['user' => $outcome, 'token' => $request->header('X-GTSC-Client') === 'web' ? null : $token];

        return response()->json($body)->cookie('gtsc_token', $token, 60 * 24 * 14, '/api', null, ! app()->environment('local'), true, false, 'Strict');
    }

    public function me(Request $request)
    {
        return ['user' => $request->user()];
    }

    public function profile(Request $request)
    {
        $data = $request->validate(['name' => 'required|string|min:2|max:80']);
        $request->user()->update($data);

        return ['user' => $request->user()];
    }

    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()?->delete();

        return response()->json(['message' => 'Signed out.'])->withoutCookie('gtsc_token', '/api');
    }
}
