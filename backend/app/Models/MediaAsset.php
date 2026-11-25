<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class MediaAsset extends Model
{
    protected $guarded = ['id'];

    protected $hidden = ['path', 'user_id'];
}
