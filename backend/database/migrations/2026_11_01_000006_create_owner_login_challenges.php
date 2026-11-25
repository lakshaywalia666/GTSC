<?php
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
return new class extends Migration {
    public function up():void{
        Schema::create('owner_login_challenges',function(Blueprint $t){$t->uuid('id')->primary();$t->foreignId('user_id')->constrained()->cascadeOnDelete();$t->string('code_hash');$t->string('password_fingerprint',64);$t->unsignedTinyInteger('attempts')->default(0);$t->timestamp('expires_at');$t->timestamp('consumed_at')->nullable();$t->timestamps();});
    }
    public function down():void{Schema::dropIfExists('owner_login_challenges');}
};
