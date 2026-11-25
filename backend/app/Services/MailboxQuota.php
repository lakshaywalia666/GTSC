<?php

namespace App\Services;

use Illuminate\Support\Facades\DB;

class MailboxQuota
{
    public static function reserve(bool $owner = false): bool
    {
        $key = hash('sha256', config('mail.mailers.smtp.host').'|'.config('mail.from.address'));

        return DB::transaction(function () use ($key, $owner) {
            DB::table('mailbox_quotas')->insertOrIgnore(['mailbox_hash' => $key]);
            DB::table('mailbox_quotas')->where('mailbox_hash', $key)->lockForUpdate()->first();
            $count = DB::table('otp_mail_sends')->where('mailbox_hash', $key)->where('created_at', '>', now()->subDay())->count();
            $limit = (int) config('gtsc.email_daily_limit');
            if (! $owner) {
                $limit -= min(5, max(0, $limit - 1));
            }
            if ($count >= $limit) {
                return false;
            }
            DB::table('otp_mail_sends')->insert(['mailbox_hash' => $key, 'created_at' => now()]);

            return true;
        }, 3);
    }
}
