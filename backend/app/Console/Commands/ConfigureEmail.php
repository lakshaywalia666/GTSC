<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;

class ConfigureEmail extends Command
{
    protected $signature = 'gtsc:email-setup';

    protected $description = 'Configure a claimed Hostinger or Titan mailbox privately for email OTP';

    public function handle(): int
    {
        $provider = $this->choice('Mailbox provider shown in hPanel', ['Hostinger Email', 'Titan Email']);
        $address = strtolower(trim($this->ask('Full sending mailbox address')));
        if (! filter_var($address, FILTER_VALIDATE_EMAIL) || ! preg_match('/^[A-Za-z0-9._%+@-]+$/', $address)) {
            $this->error('Enter a valid mailbox address.');

            return self::FAILURE;
        }
        $password = $this->secret('Mailbox password or provider app password (hidden)');
        if (! $password) {
            $this->error('A mailbox password is required.');

            return self::FAILURE;
        }
        $path = base_path('.env');
        if (! is_file($path)) {
            $this->error('Create the private backend .env first.');

            return self::FAILURE;
        }
        $values = ['MAIL_MAILER' => 'smtp', 'MAIL_SCHEME' => 'smtps', 'MAIL_HOST' => $provider === 'Hostinger Email' ? 'smtp.hostinger.com' : 'smtp.titan.email', 'MAIL_PORT' => '465', 'MAIL_USERNAME' => $address, 'GTSC_MAIL_PASSWORD_B64' => base64_encode($password), 'MAIL_FROM_ADDRESS' => $address, 'MAIL_FROM_NAME' => 'GTSC', 'GTSC_EMAIL_LIVE' => 'true'];
        $contents = file_get_contents($path);
        foreach ($values as $key => $value) {
            $line = $key.'='.$value;
            $contents = preg_match('/^'.preg_quote($key, '/').'=/m', $contents)
                ? preg_replace('/^'.preg_quote($key, '/').'=.*$/m', $line, $contents)
                : rtrim($contents).PHP_EOL.$line.PHP_EOL;
        }
        file_put_contents($path, $contents, LOCK_EX);
        $this->callSilent('config:clear');
        $this->info('Private SMTP configuration saved. No email has been sent.');
        $this->line('Restart the local preview, then request a code using an inbox you control. Payments remain in their existing mode.');

        return self::SUCCESS;
    }
}
