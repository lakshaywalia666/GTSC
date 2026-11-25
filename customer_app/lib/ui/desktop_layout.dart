import 'package:flutter/material.dart';

import 'design.dart';
import 'gem_view.dart';

class AccessFrame extends StatelessWidget {
  final Widget child;
  final double mobileMaxWidth;
  final String title, copy, label;
  const AccessFrame({
    super.key,
    required this.child,
    required this.title,
    required this.copy,
    required this.label,
    this.mobileMaxWidth = 480,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 900) {
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: mobileMaxWidth),
          child: child,
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 1220),
              padding: const EdgeInsets.all(48),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.diamond_outlined,
                              color: forest,
                              size: 30,
                            ),
                            SizedBox(width: 12),
                            Text(
                              'GTSC',
                              style: TextStyle(
                                fontSize: 26,
                                letterSpacing: 5,
                                color: forest,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 48),
                        eyebrow(label),
                        const SizedBox(height: 22),
                        Text(title, style: display(58)),
                        const SizedBox(height: 22),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 430),
                          child: Text(
                            copy,
                            style: const TextStyle(
                              fontSize: 15,
                              height: 1.8,
                              color: muted,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const SizedBox(
                          height: 170,
                          width: 300,
                          child: GemView(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                  SizedBox(
                    width: 380,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xfffffefa),
                        border: Border.all(color: line),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
