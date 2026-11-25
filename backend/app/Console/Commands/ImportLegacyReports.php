<?php

namespace App\Console\Commands;

use App\Services\LegacyReportImporter;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;

class ImportLegacyReports extends Command
{
    protected $signature = 'gtsc:import-legacy {filename : JSON or JSONL file inside private imports/} {--commit : Import after validating the complete file}';

    protected $description = 'Validate/import an exported legacy reports table, preserving original certificate files';

    private function rows(string $path): \Generator
    {
        if (str_ends_with($path, '.jsonl')) {
            $stream = fopen($path, 'rb');
            try {
                while (($line = fgets($stream, 17000000)) !== false) {
                    if (trim($line) === '') {
                        continue;
                    }yield json_decode($line, true, 512, JSON_THROW_ON_ERROR);
                }
            } finally {
                fclose($stream);
            }
        } else {
            if (filesize($path) > 128 * 1024 * 1024) {
                throw new \RuntimeException('Use JSONL for exports larger than 128 MB.');
            }
            $data = json_decode(file_get_contents($path), true, 512, JSON_THROW_ON_ERROR);
            foreach ($data as $part) {
                if (($part['type'] ?? null) === 'table' && ($part['name'] ?? null) === 'reports') {
                    $data = $part['data'];
                    break;
                }
            }
            foreach ($data as $row) {
                yield $row;
            }
        }
    }

    public function handle(LegacyReportImporter $importer): int
    {
        $name = $this->argument('filename');
        if (! preg_match('/^[A-Za-z0-9_.-]+\.jsonl?$/', $name)) {
            $this->error('Use a JSON/JSONL filename inside private imports/.');

            return self::FAILURE;
        }
        $path = Storage::disk('local')->path('imports/'.$name);
        if (! is_file($path)) {
            $this->error('Export file not found in private imports/.');

            return self::FAILURE;
        }
        try {
            $count = 0;
            foreach ($this->rows($path) as $row) {
                $importer->import($row);
                $count++;
            }
            $this->info('Validated '.$count.' legacy records.');
            if (! $this->option('commit')) {
                $this->line('Dry run only. Re-run with --commit after checking the backup and comparison.');

                return self::SUCCESS;
            }
            $imported = 0;
            foreach ($this->rows($path) as $row) {
                if ($importer->import($row, true) === 'imported') {
                    $imported++;
                }
            }
            $this->info('Imported '.$imported.' records; matching existing records were skipped. No account ownership was inferred.');

            return self::SUCCESS;
        } catch (\Throwable $e) {
            $this->error($e instanceof ValidationException ? collect($e->errors())->flatten()->first() : $e->getMessage());

            return self::FAILURE;
        }
    }
}
