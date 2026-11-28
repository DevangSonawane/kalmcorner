import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:calmcorner/features/levels/level_game.dart';

import 'fruit.dart';
import 'game.dart';
import 'levels.dart';

class OrchardSliceModule extends LevelGameModule {
  @override
  String get id => 'orchard_slice';

  @override
  String get title => 'Orchard Slice';

  @override
  String get tagline => 'Swipe to slice juicy fruit. Mind the bombs!';

  @override
  String get howToPlay =>
      'Fruits are thrown up onto the table. Swipe your finger across them '
      'to slice them in half.\n\n'
      'Slice three or more fruits in one swipe for a combo and bonus points.\n\n'
      'Every fruit that falls to the floor costs a heart. Lose all your '
      'hearts, or slice a bomb, and you try the level again.\n\n'
      'Each level has its own goal, shown at the start and at the top.';

  @override
  IconData get icon => Icons.content_cut_rounded;

  @override
  List<Color> get gradient => const [Color(0xFFFFB067), Color(0xFFE5484D)];

  @override
  List<LevelChapter> get chapters => const [
    LevelChapter(
      name: 'Morning Market',
      first: 1,
      last: 12,
      tint: Color(0xFFF59E4C),
    ),
    LevelChapter(
      name: 'Sunny Orchard',
      first: 13,
      last: 24,
      tint: Color(0xFF6DBE5A),
    ),
    LevelChapter(
      name: 'Tropical Grove',
      first: 25,
      last: 36,
      tint: Color(0xFFF2B630),
    ),
    LevelChapter(
      name: 'Harvest Fair',
      first: 37,
      last: 48,
      tint: Color(0xFFE5604D),
    ),
    LevelChapter(
      name: 'Midnight Feast',
      first: 49,
      last: 60,
      tint: Color(0xFF8E6CD9),
    ),
  ];

  @override
  int get levelCount => SliceLevels.levelCount;

  @override
  Widget buildThumbnail(BuildContext context) => const _Thumb();

  @override
  Widget buildLevel(BuildContext context, LevelHost host) =>
      OrchardSliceLevel(host: host, tint: chapterOf(host.level).tint);
}

class _Thumb extends StatelessWidget {
  const _Thumb();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD9A46E), Color(0xFFB57D49)],
        ),
      ),
      child: CustomPaint(painter: _ThumbPainter(), size: Size.infinite),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  const _ThumbPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide * 0.16;
    void at(double x, double y, double rot, void Function() draw) {
      canvas.save();
      canvas.translate(size.width * x, size.height * y);
      canvas.rotate(rot);
      draw();
      canvas.restore();
    }

    // Juice splat behind.
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.55),
      u * 1.3,
      Paint()..color = FruitKind.watermelon.juice.withValues(alpha: 0.35),
    );
    at(0.24, 0.62, -0.3, () => FruitArt.paintWhole(canvas, FruitKind.orange, u));
    // Split along the blade's line, halves pushed apart across it.
    final a = Offset(size.width * 0.3, size.height * 0.25);
    final b = Offset(size.width * 0.72, size.height * 0.85);
    final cut = (b - a).direction;
    final normal = Offset(-math.sin(cut), math.cos(cut));
    for (final side in const [-1, 1]) {
      at(0.51, 0.55, 0, () {
        canvas.translate(normal.dx * side * u * 0.65, normal.dy * side * u * 0.65);
        FruitArt.paintHalf(canvas, FruitKind.watermelon, u * 1.3, cut, side);
      });
    }
    at(0.78, 0.42, 0.2, () => FruitArt.paintWhole(canvas, FruitKind.apple, u * 0.9));
    at(0.8, 0.78, 0.0, () => FruitArt.paintBomb(canvas, u * 0.6, 0, still: true));
    // Blade swoosh.
    canvas.drawLine(
      Offset(size.width * 0.3, size.height * 0.25),
      Offset(size.width * 0.72, size.height * 0.85),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = u * 0.12
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
