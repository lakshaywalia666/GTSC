<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;

class GemReport extends Model
{
    public function scopeNumber(Builder $query, string $number): Builder
    {
        if ($query->getConnection()->getDriverName() === 'mysql') {
            return $query->where('number', trim($number));
        }

        return $query->whereRaw('LOWER(number) = ?', [strtolower(trim($number))]);
    }

    protected static function booted(): void
    {
        static::creating(function (GemReport $report) {
            if (str_starts_with($report->number, 'GTSC-DEMO-')) {
                $report->is_sample = true;
            }
        });
    }

    protected $guarded = ['id'];

    protected $hidden = ['image_path', 'certificate_path', 'pdf_path'];

    protected function casts(): array
    {
        return ['issued_at' => 'date:Y-m-d'];
    }

    public function customer()
    {
        return $this->belongsTo(User::class, 'user_id');
    }
}
