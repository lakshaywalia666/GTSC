<?php

namespace App\Console\Commands;

use App\Http\Controllers\UpiController;
use App\Models\GemReport;
use App\Models\Product;
use App\Models\User;
use App\Services\StoreSettings;
use Illuminate\Console\Command;

class ProductionPreflight extends Command
{
    protected $signature = 'gtsc:preflight';

    protected $description = 'Read-only checks before the production cutover; sends no email or payment';

    public function handle(): int
    {
        StoreSettings::applyEmail();
        $payment = StoreSettings::payment();
        $delivery = StoreSettings::delivery();
        $checks = [
            'Production environment' => app()->environment('production'),
            'Debug pages disabled' => ! config('app.debug'),
            'Demo mode disabled' => ! config('gtsc.demo'),
            'HTTPS application URL' => str_starts_with(config('app.url'), 'https://'),
            'Customer and owner web builds installed' => is_file(public_path('customer/index.html')) && is_file(public_path('owner-client/index.html')),
            'Web app worker installed' => is_file(public_path('gtsc-sw.js')),
            'MySQL production database' => config('database.default') === 'mysql',
            'Owner account configured' => User::where('role', 'owner')->where('email', 'not like', '%@gtsc.test')->exists(),
            'Live SMTP email configured' => StoreSettings::email()['live'] && config('mail.default') === 'smtp' && (bool) config('mail.mailers.smtp.password'),
            'Merchant UPI configured or payments disabled' => empty($payment['enabled']) || UpiController::ready(),
            'Delivery configured or checkout disabled' => empty($delivery['enabled']) || (UpiController::ready() && $delivery['flat_paise'] >= 0 && $delivery['free_above_paise'] >= 0),
            'No demonstration report records' => ! GemReport::where('is_sample', true)->orWhere('number', 'like', 'GTSC-DEMO-%')->exists(),
            'Seeded sample products unpublished' => ! Product::where('published', true)->whereIn('slug', ['the-colombian-emerald', 'ceylon-blue-sapphire', 'the-mozambique-ruby', 'golden-citrine', 'amethyst-bracelet', 'rose-quartz-bracelet', 'natural-rudraksha', 'clear-quartz'])->exists(),
        ];
        foreach ($checks as $label => $pass) {
            $this->line(($pass ? 'PASS  ' : 'FAIL  ').$label);
        }
        $this->line('Also verify real OTP delivery, bank receipt review, HTTPS, backups, cron, browser/device behaviour and legacy report comparisons before cutover.');

        return in_array(false, $checks, true) ? self::FAILURE : self::SUCCESS;
    }
}
