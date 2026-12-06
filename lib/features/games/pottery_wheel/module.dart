import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:calmcorner/features/levels/level_game.dart';

import 'game.dart';
import 'levels.dart';

class PotteryWheelModule extends LevelGameModule {
  @override
  String get id => 'pottery_wheel';

  @override
  String get title => 'Pottery Wheel';

  @override
  String get tagline => 'Shape spinning clay into cups, vases and jars.';

  @override
  String get howToPlay =>
      'A lump of clay spins on the wheel. Each level asks for a pot, shown '
      'as a dashed outline.\n\n'
      'Put a finger on the side of the clay and drag in or out to shape that '
      'part. Drag the top up or down to make the pot taller or shorter.\n\n'
      'You always have the same amount of clay: squeezing it makes the pot '
      'taller, widening it makes it shorter.\n\n'
      'When the match bar passes the white line, tap Glaze it, pick a colour '
      'and fire your pot in the kiln. Keep shaping as long as you like first.';

  @override
  IconData get icon => Icons.local_florist_rounded;

  @override
  List<Color> get gradient => const [Color(0xFFE8A77C), Color(0xFF9C5B3B)];

  @override
  List<LevelChapter> get chapters => const [
    LevelChapter(name: 'Terracotta', first: 1, last: 12, tint: Color(0xFFC9714A)),
    LevelChapter(name: 'Stoneware', first: 13, last: 24, tint: Color(0xFF7D8A96)),
    LevelChapter(name: 'Porcelain', first: 25, last: 36, tint: Color(0xFF5E9BC0)),
    LevelChapter(name: 'Red Earth', first: 37, last: 48, tint: Color(0xFFB04A35)),
    LevelChapter(name: 'Night Clay', first: 49, last: 60, tint: Color(0xFF7A5FA8)),
  ];

  @override
  int get levelCount => PotLevels.levelCount;

  @override
  Widget buildThumbnail(BuildContext context) =>
      const CustomPaint(painter: _ThumbPainter(), size: Size.infinite);

  @override
  Widget buildLevel(BuildContext context, LevelHost host) =>
      PotteryWheelLevel(host: host, tint: chapterOf(host.level).tint);
}

class _ThumbPainter extends CustomPainter {
  const _ThumbPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), const [
          Color(0xFFF3E3CF),
          Color(0xFFE2C4A2),
        ]),
    );
    final u = size.shortestSide;
    final base = h * 0.8;

    void pot(double cx, double s, List<double> curve, double height, Color c, {bool glazed = false}) {
      final shape = ShapeCurve(curve);
      const n = 40;
      final left = <Offset>[], right = <Offset>[];
      for (var i = 0; i <= n; i++) {
        final t = i / n;
        final r = shape.at(t) * s;
        final y = base - t * height;
        left.add(Offset(cx - r, y));
        right.add(Offset(cx + r, y));
      }
      final path = Path()..moveTo(left.first.dx, left.first.dy);
      for (final p in left.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      for (final p in right.reversed) {
        path.lineTo(p.dx, p.dy);
      }
      path.close();
      final maxR = curve.reduce((a, b) => a > b ? a : b) * s;
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(cx - maxR, 0), Offset(cx + maxR, 0), [
            Color.lerp(c, Colors.black, 0.4)!,
            Color.lerp(c, Colors.white, glazed ? 0.35 : 0.12)!,
            Color.lerp(c, Colors.black, 0.45)!,
          ], const [0, 0.38, 1]),
      );
      final rt = curve.last * s;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, base - height), width: rt * 2, height: rt * 0.35),
        Paint()..color = Color.lerp(c, Colors.black, 0.55)!,
      );
    }

    // The wheel.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, base + 2), width: u * 0.95, height: u * 0.16),
      Paint()..color = const Color(0xFFAFB8C1),
    );
    pot(w * 0.2, u * 0.11, const [0.7, 0.95, 1.0, 0.75, 0.55, 0.62], u * 0.42, const Color(0xFF3E7C8C), glazed: true);
    pot(w * 0.82, u * 0.12, const [0.45, 0.75, 0.95, 1.02], u * 0.22, const Color(0xFFB8452F), glazed: true);
    pot(w * 0.5, u * 0.15, const [0.65, 0.95, 1.0, 0.72, 0.45, 0.5, 0.6], u * 0.58, const Color(0xFFC07A52));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
