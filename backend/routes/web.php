<?php

use App\Http\Controllers\AdminController;
use App\Http\Controllers\LegacyMakerController;
use App\Http\Middleware\OwnerOnly;
use App\Support\Demo;
use Illuminate\Foundation\Http\Middleware\PreventRequestForgery;
use Illuminate\Support\Facades\Route;

$customer = function () {
    $index = public_path('customer/index.html');

    return is_file($index)
        ? response()->file($index, ['Content-Type' => 'text/html; charset=UTF-8', 'Cache-Control' => 'no-store'])
        : response()->view('storefront', ['demo' => Demo::enabled()]);
};
Route::get('/', $customer);
Route::get('/verify', $customer);
Route::get('/owner', function () {
    $index = public_path('owner-client/index.html');
    abort_unless(is_file($index), 503, 'Build the owner web preview first using tools/build-owner-web.ps1.');

    return response()->file($index, ['Content-Type' => 'text/html; charset=UTF-8', 'Cache-Control' => 'no-store']);
});
Route::get('/get_report.php', [LegacyMakerController::class, 'report'])->middleware('throttle:60,1,legacy-report-read');
Route::get('/maker.html', [LegacyMakerController::class, 'page']);
Route::get('/index.html', fn (LegacyMakerController $controller) => $controller->page('index.html'));
Route::withoutMiddleware(PreventRequestForgery::class)->group(function () {
    Route::post('/auth.php', [LegacyMakerController::class, 'authenticate'])->middleware('throttle:5,1,legacy-maker-login');
    Route::post('/save_report.php', [LegacyMakerController::class, 'save'])->middleware('throttle:30,1,legacy-maker-save');
    Route::post('/set_report_status.php', [LegacyMakerController::class, 'status'])->middleware('throttle:30,1,legacy-maker-status');
});
Route::get('/admin/login', [AdminController::class, 'login'])->name('login');
Route::post('/admin/login', [AdminController::class, 'authenticate'])->middleware('throttle:5,1');
Route::post('/admin/demo', [AdminController::class, 'demo'])->middleware('throttle:5,1');
Route::prefix('admin')->middleware(OwnerOnly::class)->group(function () {
    Route::get('/', [AdminController::class, 'index']);
    Route::post('/products/{product?}', [AdminController::class, 'product']);
    Route::post('/orders/{order}', [AdminController::class, 'order']);
    Route::post('/claims/{claim}', [AdminController::class, 'claim']);
    Route::post('/reports/{report}', [AdminController::class, 'reportStatus']);
    Route::post('/logout', [AdminController::class, 'logout']);
});
