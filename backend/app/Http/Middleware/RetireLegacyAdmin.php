<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

class RetireLegacyAdmin
{
    public function handle(Request $r, Closure $next)
    {
        if (! app()->environment(['local', 'testing']) && $r->is('admin', 'admin/*')) {
            return redirect('/owner');
        }

        return $next($r);
    }
}
