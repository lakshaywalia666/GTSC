<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $t) {
            $t->string('email')->nullable()->change();
            $t->string('phone', 20)->nullable()->unique();
            $t->string('role')->default('customer');
            $t->timestamp('phone_verified_at')->nullable();
        });
        Schema::create('otp_challenges', function (Blueprint $t) {
            $t->uuid('id')->primary();
            $t->string('identifier')->index();
            $t->string('code_hash');
            $t->unsignedTinyInteger('attempts')->default(0);
            $t->timestamp('expires_at');
            $t->timestamp('consumed_at')->nullable();
            $t->timestamps();
        });
        Schema::create('products', function (Blueprint $t) {
            $t->id();
            $t->string('slug')->unique();
            $t->string('name');
            $t->string('category');
            $t->text('description');
            $t->unsignedInteger('price_paise');
            $t->unsignedInteger('stock')->default(1);
            $t->string('color_hex', 7);
            $t->string('shape')->default('oval');
            $t->json('specifications');
            $t->boolean('featured')->default(false);
            $t->boolean('published')->default(false);
            $t->string('report_number')->nullable();
            $t->timestamps();
        });
        Schema::create('gem_reports', function (Blueprint $t) {
            $t->id();
            $t->string('number', 50)->unique();
            $t->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $t->string('status')->default('active');
            $t->date('issued_at')->nullable();
            $t->string('species')->default('');
            $t->string('variety')->default('');
            $t->string('weight')->default('');
            $t->string('color')->default('');
            $t->string('cut')->default('');
            $t->string('dimensions')->default('');
            $t->text('comments')->nullable();
            $t->string('image_path')->nullable();
            $t->string('certificate_path')->nullable();
            $t->string('pdf_path')->nullable();
            $t->timestamps();
        });
        Schema::create('report_claims', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->foreignId('gem_report_id')->constrained()->cascadeOnDelete();
            $t->string('status')->default('pending');
            $t->text('evidence');
            $t->unique(['user_id', 'gem_report_id']);
            $t->timestamps();
        });
        Schema::create('orders', function (Blueprint $t) {
            $t->id();
            $t->string('number')->unique();
            $t->foreignId('user_id')->constrained()->restrictOnDelete();
            $t->string('idempotency_key', 80);
            $t->unique(['user_id', 'idempotency_key']);
            $t->string('status')->default('awaiting_payment');
            $t->string('payment_status')->default('pending');
            $t->unsignedInteger('subtotal_paise');
            $t->unsignedInteger('shipping_paise');
            $t->unsignedInteger('total_paise');
            $t->json('address');
            $t->string('provider_order_id')->nullable()->unique();
            $t->string('provider_payment_id')->nullable()->unique();
            $t->string('tracking_number')->nullable();
            $t->string('tracking_url')->nullable();
            $t->timestamp('reservation_expires_at')->nullable();
            $t->timestamps();
        });
        Schema::create('order_items', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained()->cascadeOnDelete();
            $t->foreignId('product_id')->constrained()->restrictOnDelete();
            $t->string('name');
            $t->unsignedInteger('unit_price_paise');
            $t->unsignedInteger('quantity');
            $t->timestamps();
        });
        Schema::create('order_events', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained()->cascadeOnDelete();
            $t->string('status');
            $t->string('message');
            $t->timestamps();
        });
        Schema::create('payment_events', function (Blueprint $t) {
            $t->id();
            $t->string('provider_event_id')->unique();
            $t->string('type');
            $t->timestamp('processed_at')->nullable();
            $t->timestamps();
        });
        Schema::create('service_requests', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->foreignId('order_id')->constrained()->cascadeOnDelete();
            $t->string('type');
            $t->text('reason');
            $t->string('status')->default('open');
            $t->timestamps();
        });
        Schema::create('audit_logs', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $t->string('action');
            $t->json('details');
            $t->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['audit_logs', 'service_requests', 'payment_events', 'order_events', 'order_items', 'orders', 'report_claims', 'gem_reports', 'products', 'otp_challenges'] as $table) {
            Schema::dropIfExists($table);
        }
        Schema::table('users', fn (Blueprint $t) => $t->dropColumn(['phone', 'role', 'phone_verified_at']));
    }
};
