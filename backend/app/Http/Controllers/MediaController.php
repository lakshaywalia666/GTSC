<?php

namespace App\Http\Controllers;

use App\Models\GemReport;
use App\Models\MediaAsset;
use App\Models\Product;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class MediaController extends Controller
{
    public function upload(Request $r)
    {
        $r->validate(['image' => 'required|file|mimes:jpg,jpeg,png,webp|max:8192|dimensions:max_width=4000,max_height=4000']);
        $bytes = file_get_contents($r->file('image')->getRealPath());
        $source = @imagecreatefromstring($bytes);
        abort_unless($source, 422, 'Choose a valid JPG, PNG or WebP image.');
        $width = imagesx($source);
        $height = imagesy($source);
        $scale = min(1, 1600 / max($width, $height));
        $image = imagecreatetruecolor(max(1, (int) ($width * $scale)), max(1, (int) ($height * $scale)));
        imagefill($image, 0, 0, imagecolorallocate($image, 248, 247, 243));
        imagecopyresampled($image, $source, 0, 0, 0, 0, imagesx($image), imagesy($image), $width, $height);
        ob_start();
        imagejpeg($image, null, 88);
        $clean = ob_get_clean();
        imagedestroy($source);
        imagedestroy($image);
        $path = 'media/'.Str::uuid().'.jpg';
        Storage::disk('local')->put($path, $clean);
        $asset = MediaAsset::create(['user_id' => $r->user()->id, 'path' => $path, 'mime' => 'image/jpeg', 'bytes' => strlen($clean)]);

        return response()->json(['data' => ['id' => $asset->id, 'url' => '/api/v1/owner/media/'.$asset->id]], 201);
    }

    public function show(MediaAsset $media)
    {
        $published = Product::where('published', true)->whereJsonContains('gallery_ids', $media->id)->exists()
            || GemReport::where('photo_id', $media->id)->where('status', 'active')->exists();
        abort_unless($published, 404);

        return $this->file($media);
    }

    public function file(MediaAsset $media)
    {
        abort_unless(Storage::disk('local')->exists($media->path), 404);

        return response(Storage::disk('local')->get($media->path))->header('Content-Type','image/jpeg')->header('X-Content-Type-Options','nosniff')->header('Cache-Control','private, max-age=300');
    }
}
