<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Product extends Model
{
    protected $guarded = ['id'];

    protected $appends = ['images'];

    protected function casts(): array
    {
        return ['specifications' => 'array', 'gallery_ids' => 'array', 'featured' => 'boolean', 'published' => 'boolean'];
    }

    public function getImagesAttribute(): array
    {
        return array_map(fn ($id) => '/api/v1/media/'.$id, $this->gallery_ids ?? []);
    }
}
