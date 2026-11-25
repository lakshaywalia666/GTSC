<?php

namespace App\Http\Controllers;

use App\Models\Category;
use App\Models\Product;
use Illuminate\Http\Request;

class CatalogController extends Controller
{
    public function index(Request $request)
    {
        $data = $request->validate(['category' => 'nullable|string|max:40', 'q' => 'nullable|string|max:100', 'sort' => 'nullable|in:curated,price_low,price_high']);
        $q = Product::where('published', true);
        $q->whereNotIn('category', Category::where('active', false)->pluck('name'));
        if (! empty($data['category']) && $data['category'] !== 'All') {
            $q->where('category', $data['category']);
        }
        if (! empty($data['q'])) {
            $q->where(fn ($b) => $b->where('name', 'like', '%'.$data['q'].'%')->orWhere('category', 'like', '%'.$data['q'].'%'));
        }
        match ($data['sort'] ?? 'curated') {
            'price_low' => $q->orderBy('price_paise'), 'price_high' => $q->orderByDesc('price_paise'), default => $q->orderByDesc('featured')->orderBy('id')
        };

        return ['data' => $q->limit(100)->get(), 'categories' => Product::where('published', true)->distinct()->pluck('category')];
    }

    public function show(string $slug)
    {
        return ['data' => Product::where('published', true)->whereNotIn('category', Category::where('active', false)->pluck('name'))->where('slug', $slug)->firstOrFail()];
    }
}
