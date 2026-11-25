<?php

namespace App\Services;

use App\Models\GemReport;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;

class LegacyReportImporter
{
    public function prepare(array $row): array
    {
        $fail = fn ($message) => throw ValidationException::withMessages(['legacy' => $message]);
        $number = trim((string) ($row['reportNo'] ?? ''));
        if ($number === '' || strlen($number) > 50 || preg_match('/[\x00-\x1f]/', $number)) {
            $fail('A report number is missing, too long, or invalid.');
        }
        $status = $row['reportStatus'] ?? 'active';
        if (! in_array($status, ['active', 'revoked'], true)) {
            $fail('Unknown status for '.$number.'.');
        }
        $date = trim((string) ($row['reportDate'] ?? ''));
        if ($date !== '') {
            if (preg_match('/^(\d{4})-(\d{2})-(\d{2})$/', $date, $m)) {
                [$year,$month,$day] = [(int) $m[1], (int) $m[2], (int) $m[3]];
            } elseif (preg_match('/^(\d{1,2})[.\/-](\d{1,2})[.\/-](\d{4})$/', $date, $m)) {
                [$year,$month,$day] = [(int) $m[3], (int) $m[2], (int) $m[1]];
            } else {
                $fail('Unknown date format for '.$number.'.');
            }
            if (! checkdate($month, $day, $year)) {
                $fail('Invalid date for '.$number.'.');
            }
            $date = sprintf('%04d-%02d-%02d', $year, $month, $day);
        }
        $data = ['number' => $number, 'status' => $status, 'issued_at' => $date ?: null, 'species' => (string) ($row['species'] ?? ''), 'variety' => (string) ($row['variety'] ?? ''), 'weight' => (string) ($row['weight'] ?? ''), 'color' => (string) ($row['color'] ?? ''), 'cut' => (string) ($row['cut'] ?? ''), 'dimensions' => (string) ($row['dimensions'] ?? ''), 'comments' => (string) ($row['microscopic'] ?? '')];
        if (! empty($row['clarity'])) {
            $data['comments'] = trim($data['comments'].' | Clarity: '.$row['clarity']);
        }
        foreach ($data as $key => $value) {
            $limit = $key === 'comments' ? 10000 : 255;
            if (is_string($value) && mb_strlen($value) > $limit) {
                $fail('The '.$key.' field is too long for '.$number.'. Review the export before importing.');
            }
        }
        $files = [];
        foreach (['reportImage' => 'certificate_path', 'gemImage' => 'image_path', 'reportPdf' => 'pdf_path'] as $legacy => $field) {
            $uri = $row[$legacy] ?? '';
            if ($uri === '' || $uri === null) {
                continue;
            }
            if (! is_string($uri) || ! preg_match('~^data:(image/(?:jpeg|png)|application/pdf);base64,(.+)$~s', $uri, $parts)) {
                $fail('Unsupported file encoding for '.$number.'.');
            }
            $bytes = base64_decode($parts[2], true);
            if ($bytes === false || strlen($bytes) > 12 * 1024 * 1024) {
                $fail('Invalid or oversized file for '.$number.'.');
            }
            if ($parts[1] === 'application/pdf') {
                if (! str_starts_with($bytes, '%PDF-')) {
                    $fail('Invalid PDF for '.$number.'.');
                }$ext = 'pdf';
            } else {
                $size = @getimagesizefromstring($bytes);
                if (! $size || $size['mime'] !== $parts[1] || $size[0] * $size[1] > 20000000) {
                    $fail('Invalid certificate image for '.$number.'.');
                }$ext = $parts[1] === 'image/png' ? 'png' : 'jpg';
            }
            $path = 'legacy/'.hash('sha256', $bytes).'.'.$ext;
            $data[$field] = $path;
            $files[$path] = $bytes;
        }

        return [$data, $files];
    }

    public function import(array $row, bool $commit = false): string
    {
        [$data, $files] = $this->prepare($row);
        $number = $data['number'];
        $fail = fn ($message) => throw ValidationException::withMessages(['legacy' => $message]);
        $existing = GemReport::number($number)->first();
        if ($existing) {
            foreach ($data as $key => $value) {
                $old = $key === 'issued_at' ? $existing->issued_at?->format('Y-m-d') : $existing->$key;
                if ((string) $old !== (string) $value) {
                    $fail('Existing record differs for '.$number.'. Import stopped without overwriting it.');
                }
            }

            return 'existing';
        }
        if (! $commit) {
            return 'validated';
        }
        DB::transaction(function () use ($data, $files) {
            foreach ($files as $path => $bytes) {
                Storage::disk('local')->put($path, $bytes);
            }
            GemReport::create($data);
            DB::table('audit_logs')->insert(['action' => 'legacy.report.imported', 'details' => json_encode(['number' => $data['number']]), 'created_at' => now(), 'updated_at' => now()]);
        });

        return 'imported';
    }

    public function registered(string $number, bool $lock = false): ?array
    {
        if (! Schema::hasTable('reports')) {
            return null;
        }
        $query = DB::table('reports');
        if (DB::connection()->getDriverName() === 'mysql') {
            $query->where('reportNo', trim($number));
        } else {
            $query->whereRaw('LOWER(reportNo) = ?', [strtolower(trim($number))]);
        }
        $row = ($lock ? $query->lockForUpdate() : $query)->first();

        return $row ? (array) $row : null;
    }

    public function synchronize(array $row, ?GemReport $existing): GemReport
    {
        [$data, $files] = $this->prepare($row);
        $data = [...['image_path' => null, 'certificate_path' => null, 'pdf_path' => null], ...$data];

        return DB::transaction(function () use ($data, $files, $existing) {
            foreach ($files as $path => $bytes) {
                if (! Storage::disk('local')->exists($path)) {
                    if (! Storage::disk('local')->put($path, $bytes)) {
                        throw new \RuntimeException('Unable to preserve the original certificate file.');
                    }
                }
            }
            $report = $existing ?? new GemReport;
            $report->fill($data);
            if (! $report->exists || $report->isDirty()) {
                $report->save();
                DB::table('audit_logs')->insert(['action' => 'legacy.report.synchronized', 'details' => json_encode(['number' => $data['number']]), 'created_at' => now(), 'updated_at' => now()]);
            }

            return $report;
        }, 3);
    }

    public function resolve(string $number): ?GemReport
    {
        if (! Schema::hasTable('reports')) {
            return GemReport::number($number)->first();
        }

        return DB::transaction(function () use ($number) {
            $report = GemReport::number($number)->lockForUpdate()->first();
            $row = $this->registered($number, true);

            return $row ? $this->synchronize($row, $report) : $report;
        }, 3);
    }
}
