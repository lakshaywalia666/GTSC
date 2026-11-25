<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Laravel\Sanctum\PersonalAccessToken;

class OwnerApi
{
    public function handle(Request $r, Closure $next)
    {
        $token = $r->user()?->currentAccessToken();
        abort_unless($r->user()?->role === 'owner' && $token instanceof PersonalAccessToken && $token->can('owner'), 403, 'Owner sign-in is required.');

        return $next($r);
    }
}
