<?php

return [
    'demo' => env('GTSC_DEMO', false),
    'legacy_path' => env('GTSC_LEGACY_PATH'),
    'legacy_maker_password_hash' => env('GTSC_MAKER_PASSWORD_HASH'),
    'email_live' => env('GTSC_EMAIL_LIVE', false),
    'email_daily_limit' => (int) env('GTSC_EMAIL_DAILY_LIMIT', 90),
    'payment_driver' => env('GTSC_PAYMENT_DRIVER', 'manual_upi'),
    'upi_id' => env('GTSC_UPI_ID'),
    'upi_payee' => env('GTSC_UPI_PAYEE_NAME'),
    'upi_mcc' => env('GTSC_UPI_MCC'),
    'msg91_key' => env('MSG91_AUTH_KEY'),
    'msg91_template' => env('MSG91_TEMPLATE_ID'),
    'msg91_variable' => env('MSG91_OTP_VARIABLE', 'OTP'),
    'razorpay_key' => env('RAZORPAY_KEY_ID'),
    'razorpay_secret' => env('RAZORPAY_KEY_SECRET'),
    'razorpay_webhook_secret' => env('RAZORPAY_WEBHOOK_SECRET'),
    'shipping_paise' => (int) env('GTSC_SHIPPING_PAISE', 15000),
    'free_shipping_paise' => (int) env('GTSC_FREE_SHIPPING_PAISE', 1000000),
    // Configure only after a courier has accepted GTSC's product categories.
    'shipping_enabled' => env('GTSC_SHIPPING_ENABLED', false),
];
