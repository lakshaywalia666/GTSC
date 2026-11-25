<?php

namespace Database\Seeders;

use App\Models\Category;
use App\Models\GemReport;
use App\Models\Product;
use App\Models\User;
use App\Support\Demo;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        if (! Demo::enabled()) {
            $this->command?->warn('Sample data requires local/testing demo mode.');

            return;
        }
        $customer = User::firstOrCreate(['email' => 'collector@gtsc.test'], ['name' => 'Aarav', 'email_verified_at' => now(), 'password' => Str::random(64), 'role' => 'customer']);
        User::firstOrCreate(['email' => 'owner@gtsc.test'], ['name' => 'GTSC Studio', 'password' => Str::random(64), 'role' => 'owner']);
        $rows = [
            ['the-colombian-emerald', 'The Colombian Emerald', 'Gemstones', 'A vivid green emerald with a quiet depth. Its octagonal step cut reveals the natural character within.', 2850000, '#16765E', 'emerald', '4.25 ct', 'Colombia', 'Minor oil', true, 'GTSC-DEMO-1001'],
            ['ceylon-blue-sapphire', 'Ceylon Blue Sapphire', 'Gemstones', 'An exceptional blue with flashes of light in every facet. Oval cut, selected for its balanced silhouette.', 3450000, '#315EC3', 'oval', '3.18 ct', 'Sri Lanka', 'Heated', true, 'GTSC-DEMO-1002'],
            ['the-mozambique-ruby', 'The Mozambique Ruby', 'Gemstones', 'A rich crimson ruby, carefully selected for its colour and natural character. A piece to make your own.', 2280000, '#A42F49', 'oval', '2.64 ct', 'Mozambique', 'Heated', true, null],
            ['golden-citrine', 'Golden Citrine', 'Gemstones', 'Warm honey tones meet a luminous oval cut. A joyful addition to a considered collection.', 480000, '#C18C2B', 'oval', '6.80 ct', 'Brazil', 'Heated', false, null],
            ['amethyst-bracelet', 'Amethyst Bead Bracelet', 'Bracelets', 'Polished amethyst beads, strung for effortless everyday wear. Natural variation makes each bracelet individual.', 180000, '#8065A6', 'bracelet', '8 mm beads', 'Brazil', 'None declared', false, null],
            ['rose-quartz-bracelet', 'Rose Quartz Bracelet', 'Bracelets', 'Soft rose quartz, polished to a gentle lustre. An understated piece for your daily ritual.', 145000, '#D4A5A8', 'bracelet', '8 mm beads', 'India', 'None declared', false, null],
            ['natural-rudraksha', 'Five Mukhi Rudraksha', 'Sacred objects', 'A natural five-faced rudraksha bead, individually inspected before dispatch.', 95000, '#8B5735', 'round', '18 mm', 'Nepal', 'None declared', false, null],
            ['clear-quartz', 'Clear Quartz', 'Gemstones', 'Clear, luminous quartz in a crisp faceted cut. Selected for its natural clarity and simple beauty.', 320000, '#94AEA9', 'emerald', '9.20 ct', 'India', 'None declared', false, null],
        ];
        foreach ($rows as $row) {
            [$slug,$name,$category,$description,$price,$color,$shape,$weight,$origin,$treatment,$featured,$report] = $row;
            Category::firstOrCreate(['name' => $category], ['slug' => Str::slug($category), 'active' => true]);
            Product::firstOrCreate(['slug' => $slug], ['name' => $name, 'category' => $category, 'description' => $description, 'price_paise' => $price, 'color_hex' => $color, 'shape' => $shape, 'stock' => $shape === 'bracelet' ? 12 : 1, 'specifications' => ['Weight' => $weight, 'Origin' => $origin, 'Treatment' => $treatment, 'Cut' => ucfirst($shape)], 'featured' => $featured, 'published' => true, 'report_number' => $report]);
        }
        foreach (['GTSC-DEMO-1001', 'GTSC-DEMO-1002', 'GTSC-DEMO-2001'] as $i => $number) {
            GemReport::firstOrCreate(['number' => $number], ['user_id' => $i === 2 ? $customer->id : null, 'status' => 'active', 'issued_at' => '2026-10-20', 'species' => $i === 1 ? 'Natural Corundum' : 'Natural Beryl', 'variety' => $i === 1 ? 'Blue Sapphire' : 'Emerald', 'weight' => $i === 1 ? '3.18 ct' : '4.25 ct', 'color' => $i === 1 ? 'Blue' : 'Green', 'cut' => $i === 1 ? 'Oval mixed' : 'Octagonal step', 'dimensions' => '10.2 × 8.1 × 5.4 mm', 'comments' => 'DEMONSTRATION RECORD. Sample data for reviewing the app, not an issued laboratory certificate.']);
        }
    }
}
