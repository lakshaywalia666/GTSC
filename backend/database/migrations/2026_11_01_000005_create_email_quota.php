<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('mailbox_quotas', fn (Blueprint $t) => $t->string('mailbox_hash', 64)->primary());
        Schema::create('otp_mail_sends', function (Blueprint $t) {
            $t->id();
            $t->string('mailbox_hash', 64);
            $t->timestamp('created_at');
            $t->index(['mailbox_hash', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('otp_mail_sends');
        Schema::dropIfExists('mailbox_quotas');
    }
};
