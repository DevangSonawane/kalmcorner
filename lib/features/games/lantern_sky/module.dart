import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:calmcorner/features/levels/level_game.dart';

import 'game.dart';
import 'levels.dart';
import 'painter.dart';

class LanternSkyModule extends LevelGameModule {
  @override
  String get id => 'lantern_sky';

  @override
  String get title => 'Lantern Sky';

  @override
  String get tagline => 'Float paper lanterns up to light the stars.';

  @override
  String get howToPlay =>
      'Touch the lake to light a paper lantern. Let go and it floats up '
      'into the night.\n\n'
      'The wind carries lanterns sideways, sometimes one way high up and '
      'the other way down low. Watch the drifting streaks to see it.\n\n'
      'Flick as you let go to give a lantern a little push.\n\n'
      'Float a lantern through every faint star to light it. When all the '
      'stars are lit, they join up into a constellation.\n\n'
      'There are always more lanterns, so take your time.';

  @override
  IconData get icon => Icons.light_rounded;

  @override
  List<Color> get gradient => const [Color(0xFFFFB45E), Color(0xFF5E4486)];

  @override
  List<LevelChapter> get chapters => const [
    LevelChapter(name: 'First Light', first: 1, last: 12, tint: Color(0xFFE8875A)),
    LevelChapter(name: 'River Breeze', first: 13, last: 24, tint: Color(0xFF5B78C7)),
    LevelChapter(name: 'Festival Night', first: 25, last: 36, tint: Color(0xFFD9506E)),
    LevelChapter(name: 'Mountain Air', first: 37, last: 48, tint: Color(0xFF4C8FB0)),
    LevelChapter(name: 'Starfall', first: 49, last: 60, tint: Color(0xFF7C6CD9)),
  ];

  @override
  int get levelCount => SkyLevels.levelCount;

  @override
  Widget buildThumbnail(BuildContext context) =>
      const CustomPaint(painter: _ThumbPainter(), size: Size.infinite);

  @override
  Widget buildLevel(BuildContext context, LevelHost host) =>
      LanternSkyLevel(host: host, tint: chapterOf(host.level).tint);
}

class _ThumbPainter extends CustomPainter {
  const _ThumbPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = SkyPalette.chapters[0];
    final w = size.width;
    final h = size.height;
    final u = size.shortestSide;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), [
          p.sky[0],
          p.sky[1],
          p.sky[2],
        ], const [0, 0.6, 1]),
    );
    // A small constellation, already lit.
    const gold = Color(0xFFFFE08A);
    final stars = [
      Offset(w * 0.18, h * 0.22),
      Offset(w * 0.36, h * 0.14),
      Offset(w * 0.55, h * 0.26),
      Offset(w * 0.78, h * 0.16),
    ];
    for (var i = 0; i < stars.length - 1; i++) {
      canvas.drawLine(
        stars[i],
        stars[i + 1],
        Paint()
          ..color = gold.withValues(alpha: 0.7)
          ..strokeWidth = 1.4,
      );
    }
    for (final s in stars) {
      canvas.drawCircle(
        s,
        u * 0.07,
        Paint()
          ..shader = ui.Gradient.radial(s, u * 0.07, [
            gold.withValues(alpha: 0.6),
            gold.withValues(alpha: 0),
          ]),
      );
      canvas.drawCircle(s, u * 0.018, Paint()..color = const Color(0xFFFFF6D8));
    }
    // Hills and water.
    final hill = Path()..moveTo(0, h * 0.8);
    hill.quadraticBezierTo(w * 0.25, h * 0.66, w * 0.5, h * 0.76);
    hill.quadraticBezierTo(w * 0.75, h * 0.68, w, h * 0.78);
    hill
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill, Paint()..color = p.nearHills);
    canvas.drawRect(
      Rect.fromLTRB(0, h * 0.84, w, h),
      Paint()..color = p.water,
    );
    // Lanterns at different heights.
    for (final (x, y, s, hue) in [
      (0.28, 0.5, 0.055, 0),
      (0.62, 0.38, 0.042, 1),
      (0.46, 0.7, 0.07, 2),
      (0.84, 0.56, 0.05, 0),
    ]) {
      canvas.save();
      canvas.translate(w * x, h * y);
      LanternArt.paint(canvas, u * s, p.paper[hue], flicker: 0.3);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
