import 'dart:math' as math;

import 'package:flutter/material.dart';

class GemView extends StatefulWidget {
  final Color color;
  final String shape;
  final bool animate;
  final String label;
  const GemView({
    super.key,
    this.color = const Color(0xff16765e),
    this.shape = 'emerald',
    this.animate = false,
    this.label = 'Faceted gemstone illustration',
  });
  @override
  State<GemView> createState() => _GemViewState();
}

class _GemViewState extends State<GemView> with SingleTickerProviderStateMixin {
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );
  final drag = ValueNotifier<double>(0);
  bool reduce = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduce = MediaQuery.disableAnimationsOf(context);
    if (widget.animate && !reduce) {
      motion.repeat();
    } else {
      motion.stop();
    }
  }

  @override
  void dispose() {
    motion.dispose();
    drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    image: true,
    child: GestureDetector(
      onHorizontalDragUpdate: widget.animate
          ? (d) => drag.value += d.delta.dx / 160
          : null,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: FacetPainter(
            color: widget.color,
            shape: widget.shape,
            motion: motion,
            rotation: drag,
            animated: widget.animate && !reduce,
          ),
          size: Size.infinite,
        ),
      ),
    ),
  );
}

class FacetPainter extends CustomPainter {
  final Color color;
  final String shape;
  final Animation<double> motion;
  final ValueNotifier<double> rotation;
  final bool animated;
  FacetPainter({
    required this.color,
    required this.shape,
    required this.motion,
    required this.rotation,
    required this.animated,
  }) : super(repaint: Listenable.merge([motion, rotation]));
  Color blend(Color target, double t) =>
      Color.lerp(color, target, t.clamp(0, 1))!;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (!w.isFinite || !h.isFinite) return;
    final time = animated ? motion.value * math.pi * 2 : 0;
    final radius = math.min(w * .31, h * .30),
        cx = w / 2,
        cy = h * .46 + math.sin(time) * 4;
    final shadow = Rect.fromCenter(
      center: Offset(cx, h * .82),
      width: radius * 1.8,
      height: radius * .26,
    );
    canvas.drawOval(
      shadow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xff234031).withValues(alpha: .18),
            Colors.transparent,
          ],
        ).createShader(shadow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    if (shape == 'bracelet') {
      for (var i = 0; i < 15; i++) {
        final a = i / 15 * math.pi * 2;
        final p = Offset(
          cx + math.cos(a) * radius * .85,
          cy + math.sin(a) * radius * .8,
        );
        final r = radius * .21;
        canvas.drawCircle(
          p,
          r,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-.4, -.5),
              colors: [
                blend(Colors.white, .6),
                color,
                blend(Colors.black, .55),
              ],
              stops: const [0, .45, 1],
            ).createShader(Rect.fromCircle(center: p, radius: r)),
        );
      }
      return;
    }
    final n = shape == 'emerald' ? 8 : 16;
    final outline = shape == 'emerald'
        ? <List<double>>[
            [-.58, -1],
            [.58, -1],
            [1, -.6],
            [1, .6],
            [.58, 1],
            [-.58, 1],
            [-1, .6],
            [-1, -.6],
          ]
        : List.generate(
            n,
            (i) => [
              math.cos(i / n * math.pi * 2),
              math.sin(i / n * math.pi * 2) * (shape == 'oval' ? 1.3 : 1),
            ],
          );
    final vertices = <List<double>>[];
    for (final ring in <List<double>>[
      [.52, .38],
      [.91, .16],
      [1, 0],
      [.58, -.37],
    ]) {
      for (final p in outline) {
        vertices.add([p[0] * ring[0], p[1] * ring[0], ring[1]]);
      }
    }
    vertices.add([0, 0, -.8]);
    final tip = vertices.length - 1;
    final faces = <List<int>>[List.generate(n, (i) => i)];
    for (var r = 0; r < 3; r++) {
      for (var i = 0; i < n; i++) {
        final j = (i + 1) % n;
        faces.add([r * n + i, r * n + j, (r + 1) * n + j]);
        faces.add([r * n + i, (r + 1) * n + j, (r + 1) * n + i]);
      }
    }
    for (var i = 0; i < n; i++) {
      faces.add([3 * n + i, 3 * n + (i + 1) % n, tip]);
    }
    final ax = .43 + math.sin(time) * .07,
        ay = -.28 + math.sin(time) * .25 + rotation.value,
        az = -.17;
    final transformed = vertices.map((v) {
      final x = v[0], y = v[1], z = v[2];
      final qy = y * math.cos(ax) - z * math.sin(ax),
          qz0 = y * math.sin(ax) + z * math.cos(ax);
      final qx = x * math.cos(ay) + qz0 * math.sin(ay),
          qz = -x * math.sin(ay) + qz0 * math.cos(ay);
      return [
        qx * math.cos(az) - qy * math.sin(az),
        qx * math.sin(az) + qy * math.cos(az),
        qz,
      ];
    }).toList();
    final projected = transformed.map((v) {
      final p = 4 / (4 - v[2]);
      return Offset(cx + v[0] * radius * p, cy + v[1] * radius * p);
    }).toList();
    final order = List.generate(faces.length, (i) => i)
      ..sort(
        (a, b) =>
            (faces[a].fold<double>(0, (s, i) => s + transformed[i][2]) /
                    faces[a].length)
                .compareTo(
                  faces[b].fold<double>(0, (s, i) => s + transformed[i][2]) /
                      faces[b].length,
                ),
      );
    for (final i in order) {
      final face = faces[i];
      final a = transformed[face[0]],
          b = transformed[face[1]],
          c = transformed[face[2]];
      final u = List.generate(3, (k) => b[k] - a[k]),
          q = List.generate(3, (k) => c[k] - a[k]);
      final normal = [
        u[1] * q[2] - u[2] * q[1],
        u[2] * q[0] - u[0] * q[2],
        u[0] * q[1] - u[1] * q[0],
      ];
      final len = math.sqrt(normal.fold<double>(0, (s, v) => s + v * v));
      final light = len == 0
          ? 0.0
          : ((-.5 * normal[0] - .65 * normal[1] + .8 * normal[2]) / len).abs();
      final tint = i % 5 == 0
          ? blend(const Color(0xff001b15), .42)
          : blend(
              const Color(0xffdcf4de),
              math.min(.78, light * .62 + (i % 7 == 0 ? .2 : 0)),
            );
      final path = Path()..moveTo(projected[face[0]].dx, projected[face[0]].dy);
      for (final k in face.skip(1)) {
        path.lineTo(projected[k].dx, projected[k].dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = tint);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .65
          ..color = const Color(0xffe6ffe8).withValues(alpha: .22),
      );
    }
    final table = Path()
      ..addPolygon(faces[0].map((i) => projected[i]).toList(), true);
    canvas.drawPath(
      table,
      Paint()
        ..shader =
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: .35),
                Colors.transparent,
                Colors.white.withValues(alpha: .12),
              ],
              stops: const [0, .45, 1],
            ).createShader(
              Rect.fromCenter(
                center: Offset(cx, cy),
                width: radius * 2,
                height: radius * 2,
              ),
            ),
    );
  }

  @override
  bool shouldRepaint(covariant FacetPainter old) =>
      old.color != color || old.shape != shape || old.animated != animated;
}
