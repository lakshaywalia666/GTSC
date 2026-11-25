<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('categories', function (Blueprint $t) {
            $t->id();
            $t->string('name', 40)->unique();
            $t->string('slug')->unique();
            $t->boolean('active')->default(true);
            $t->unsignedInteger('sort_order')->default(0);
            $t->timestamps();
        });
        foreach (DB::table('products')->distinct()->pluck('category') as $name) {
            DB::table('categories')->insert(['name' => $name, 'slug' => Str::slug($name), 'active' => true, 'created_at' => now(), 'updated_at' => now()]);
        }
        Schema::create('media_assets', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained();
            $t->string('path');
            $t->string('mime');
            $t->unsignedInteger('bytes');
            $t->timestamps();
        });
        Schema::table('products', fn (Blueprint $t) => $t->json('gallery_ids')->nullable());
        Schema::table('gem_reports', function (Blueprint $t) {
            $t->foreignId('photo_id')->nullable()->constrained('media_assets');
            $t->boolean('is_sample')->default(false);
        });
        DB::table('gem_reports')->where('number', 'like', 'GTSC-DEMO-%')->update(['is_sample' => true]);
        Schema::create('coupons', function (Blueprint $t) {
            $t->id();
            $t->string('code', 32)->unique();
            $t->string('type');
            $t->unsignedInteger('value');
            $t->unsignedInteger('min_subtotal_paise')->default(0);
            $t->unsignedInteger('max_discount_paise')->nullable();
            $t->unsignedInteger('usage_limit')->nullable();
            $t->unsignedInteger('per_customer_limit')->default(1);
            $t->timestamp('starts_at')->nullable();
            $t->timestamp('ends_at')->nullable();
            $t->boolean('active')->default(true);
            $t->timestamps();
        });
        Schema::table('orders', function (Blueprint $t) {
            $t->foreignId('coupon_id')->nullable()->constrained();
            $t->string('coupon_code', 32)->nullable();
            $t->unsignedInteger('discount_paise')->default(0);
            $t->boolean('coupon_reserved')->default(false);
        });
    }

    public function down(): void
    {
        Schema::table('orders', function (Blueprint $t) {
            $t->dropConstrainedForeignId('coupon_id');
            $t->dropColumn(['coupon_code', 'discount_paise', 'coupon_reserved']);
        });
        Schema::dropIfExists('coupons');
        Schema::table('gem_reports', function (Blueprint $t) {
            $t->dropConstrainedForeignId('photo_id');
            $t->dropColumn('is_sample');
        });
        Schema::table('products', fn (Blueprint $t) => $t->dropColumn('gallery_ids'));
        Schema::dropIfExists('media_assets');
        Schema::dropIfExists('categories');
    }
};
