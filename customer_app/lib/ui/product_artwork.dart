import 'package:flutter/material.dart';

import '../core/store.dart';
import 'design.dart';
import 'gem_view.dart';

class ProductArtwork extends StatefulWidget {
  final Product product;
  final bool animate, gallery;
  const ProductArtwork({
    super.key,
    required this.product,
    this.animate = false,
    this.gallery = false,
  });
  @override
  State<ProductArtwork> createState() => _ProductArtworkState();
}

class _ProductArtworkState extends State<ProductArtwork> {
  final pages = PageController();
  int selected = 0;
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void changePhoto(int index) {
    pages.animateToPage(
      index,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    Widget placeholder() => GemView(
      color: hexColor(p.color),
      shape: p.shape,
      animate: widget.animate,
      label: p.name,
    );
    if (p.images.isEmpty) return placeholder();
    Widget photo(String path) => Image.network(
      Uri.parse(apiBase).resolve(path).toString(),
      fit: BoxFit.contain,
      semanticLabel: p.name,
      errorBuilder: (_, _, _) => placeholder(),
      loadingBuilder: (_, child, progress) => progress == null
          ? child
          : const Center(child: CircularProgressIndicator(strokeWidth: 1.5)),
    );
    if (!widget.gallery || p.images.length == 1) return photo(p.images.first);
    return Stack(
      children: [
        PageView(
          controller: pages,
          onPageChanged: (index) => setState(() => selected = index),
          children: p.images.map(photo).toList(),
        ),
        Positioned(
          bottom: 10,
          right: 15,
          child: Container(
            color: paper,
            padding: const EdgeInsets.all(7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Previous product photo',
                  onPressed: selected > 0
                      ? () => changePhoto(selected - 1)
                      : null,
                  icon: const Icon(Icons.chevron_left, size: 19),
                ),
                Text(
                  '${selected + 1} / ${p.images.length}',
                  style: const TextStyle(fontSize: 10),
                ),
                IconButton(
                  tooltip: 'Next product photo',
                  onPressed: selected < p.images.length - 1
                      ? () => changePhoto(selected + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right, size: 19),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
