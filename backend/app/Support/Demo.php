<?php

namespace App\Support;

final class Demo
{
    public static function enabled(): bool
    {
        return app()->environment(['local', 'testing']) && (bool) config('gtsc.demo');
    }
}
