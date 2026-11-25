<?php

namespace Tests\Feature;

use App\Mail\SignInCode;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class OwnerMfaTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config(['gtsc.demo' => true]);
        $this->seed();
        config(['gtsc.demo' => false, 'gtsc.email_live' => true, 'mail.default' => 'smtp', 'mail.mailers.smtp.username' => 'sender@example.test', 'mail.mailers.smtp.password' => 'test-mail-password']);
        User::where('role', 'owner')->first()->update(['password' => 'a-test-owner-password']);
        Mail::fake();
    }

    public function test_owner_sign_in_requires_password_and_a_separate_single_use_email_code(): void
    {
        $response = $this->postJson('/api/v1/owner/login', ['email' => 'owner@gtsc.test', 'password' => 'a-test-owner-password'])->assertOk()->assertJsonMissingPath('token')->assertJsonMissingPath('demo_code');
        $code = null;
        Mail::assertSent(SignInCode::class, function ($mail) use (&$code) {
            $code = $mail->code;

            return $mail->owner;
        });
        $payload = ['challenge_id' => $response->json('challenge_id'), 'code' => $code];
        $this->postJson('/api/v1/auth/verify', $payload)->assertUnprocessable();
        $verified = $this->withHeader('X-GTSC-Client', 'web')->postJson('/api/v1/owner/verify', $payload)->assertOk()->assertJsonPath('token', null)->assertJsonMissingPath('user.password');
        $cookie = $verified->headers->getCookies()[0];
        $this->assertTrue($cookie->isHttpOnly());
        $this->assertSame('strict', $cookie->getSameSite());
        app('auth')->forgetGuards();
        $this->withCredentials()->withUnencryptedCookies(['gtsc_owner_token' => $cookie->getValue()])->getJson('/api/v1/owner/dashboard')->assertOk()->assertHeader('cache-control', 'no-store, private');
        $this->postJson('/api/v1/owner/verify', $payload)->assertUnprocessable();
        $this->withHeader('Origin', 'https://other.example')->postJson('/api/v1/owner/logout')->assertForbidden();
    }

    public function test_disabling_live_email_blocks_owner_codes_even_with_smtp_credentials_in_production(): void
    {
        $this->app->detectEnvironment(fn () => 'production');
        config(['gtsc.email_live' => false]);

        $this->postJson('/api/v1/owner/login', ['email' => 'owner@gtsc.test', 'password' => 'a-test-owner-password'])->assertServiceUnavailable();

        Mail::assertNothingSent();
        $this->assertDatabaseCount('owner_login_challenges', 0);
        $this->assertDatabaseCount('otp_mail_sends', 0);
    }

    public function test_public_report_lookups_do_not_exhaust_customer_or_owner_sign_in_limits(): void
    {
        for ($index = 0; $index < 11; $index++) {
            $this->getJson('/api/v1/reports/lookup?number=GTSC-DEMO-1001')->assertOk();
        }
        $this->postJson('/api/v1/owner/login', ['email' => 'owner@gtsc.test', 'password' => 'a-test-owner-password'])->assertOk();
        $this->postJson('/api/v1/auth/otp', ['identifier' => 'recipient@example.test'])->assertOk();
        Mail::assertSentCount(2);
    }

    public function test_password_changes_invalidate_a_pending_owner_code_and_legacy_admin_cannot_bypass_mfa(): void
    {
        $response = $this->postJson('/api/v1/owner/login', ['email' => 'owner@gtsc.test', 'password' => 'a-test-owner-password'])->assertOk();
        $code = null;
        Mail::assertSent(SignInCode::class, function ($mail) use (&$code) {
            $code = $mail->code;

            return true;
        });
        User::where('role', 'owner')->first()->update(['password' => 'a-different-owner-password']);
        $this->postJson('/api/v1/owner/verify', ['challenge_id' => $response->json('challenge_id'), 'code' => $code])->assertUnprocessable();
        $this->app->detectEnvironment(fn () => 'production');
        $this->get('/admin/login')->assertRedirect('/owner');
    }

    public function test_owner_codes_expire_and_lock_after_five_incorrect_attempts(): void
    {
        $response = $this->postJson('/api/v1/owner/login', ['email' => 'owner@gtsc.test', 'password' => 'a-test-owner-password'])->assertOk();
        $code = null;
        Mail::assertSent(SignInCode::class, function ($mail) use (&$code) {
            $code = $mail->code;

            return true;
        });
        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/v1/owner/verify', ['challenge_id' => $response->json('challenge_id'), 'code' => '000000'])->assertUnprocessable();
        }
        $this->postJson('/api/v1/owner/verify', ['challenge_id' => $response->json('challenge_id'), 'code' => $code])->assertUnprocessable();
        $this->travel(2)->minutes();
        Mail::fake();
        $response = $this->postJson('/api/v1/owner/login', ['email' => 'owner@gtsc.test', 'password' => 'a-test-owner-password'])->assertOk();
        Mail::assertSent(SignInCode::class, function ($mail) use (&$code) {
            $code = $mail->code;

            return true;
        });
        $this->travel(6)->minutes();
        $this->postJson('/api/v1/owner/verify', ['challenge_id' => $response->json('challenge_id'), 'code' => $code])->assertUnprocessable();
    }

    public function test_resetting_owner_credentials_revokes_existing_sessions(): void
    {
        $owner = User::where('role', 'owner')->firstOrFail();
        $owner->createToken('old-owner-session', ['owner']);

        $this->artisan('gtsc:owner', ['email' => $owner->email])
            ->expectsQuestion('Owner password (at least 14 characters)', 'a-new-owner-password')
            ->assertSuccessful();

        $this->assertDatabaseMissing('personal_access_tokens', ['tokenable_id' => $owner->id]);
        $this->assertTrue(Hash::check('a-new-owner-password', $owner->fresh()->password));
    }
}
