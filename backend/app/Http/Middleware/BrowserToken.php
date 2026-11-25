<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

class BrowserToken
{
    public function handle(Request $request, Closure $next)
    {
        $cookie = $request->is('api/v1/owner/*') ? $request->cookie('gtsc_owner_token') : $request->cookie('gtsc_token');
        if (! $request->bearerToken() && $cookie) {
            // Browser mutation calls must originate from this application.
            if (! in_array($request->method(), ['GET', 'HEAD', 'OPTIONS']) && $request->header('X-GTSC-Client') !== 'web') {
                abort(403);
            }
            $origin = $request->header('Origin');
            if ($origin && $origin !== $request->getSchemeAndHttpHost()) {
                abort(403);
            }
            $request->headers->set('Authorization', 'Bearer '.$cookie);
        }

        $response = $next($request);
        $response->headers->set('Cache-Control', 'no-store, private');
        $response->headers->set('X-Content-Type-Options', 'nosniff');

        return $response;
    }
}
