import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'engine.dart';
import 'levels.dart';

/// Colours for one chapter's clay and studio.
class StudioPalette {
  const StudioPalette({
    required this.clay,
    required this.glazes,
    required this.wall,
    required this.bench,
  });

  /// Wet clay colour.
  final Color clay;

  /// Glazes you can pick at the end of a level.
  final List<Color> glazes;

  /// Studio wall, top and bottom.
  final List<Color> wall;
  final Color bench;

  static const List<StudioPalette> chapters = [
    StudioPalette(
      clay: Color(0xFFC07A52),
      glazes: [Color(0xFF3E7C8C), Color(0xFFE9DCC4), Color(0xFF7A9A5B), Color(0xFFB8452F)],
      wall: [Color(0xFFF3E3CF), Color(0xFFE6CCAE)],
      bench: Color(0xFF8A6447),
    ),
    StudioPalette(
      clay: Color(0xFFA89C8E),
      glazes: [Color(0xFF2F5D8A), Color(0xFFD9C27A), Color(0xFF8E9F8A), Color(0xFF5B3D5E)],
      wall: [Color(0xFFE5E3DD), Color(0xFFCFCAC0)],
      bench: Color(0xFF6F655B),
    ),
    StudioPalette(
      clay: Color(0xFFE6DFD4),
      glazes: [Color(0xFF6FA8C9), Color(0xFFC9D8C0), Color(0xFFE8B9B0), Color(0xFF2C4A7C)],
      wall: [Color(0xFFEDF1F2), Color(0xFFD5DEE2)],
      bench: Color(0xFF8C8478),
    ),
    StudioPalette(
      clay: Color(0xFFA9533B),
      glazes: [Color(0xFFE2B33C), Color(0xFF2F6B5E), Color(0xFFF0E6D2), Color(0xFF1F2A44)],
      wall: [Color(0xFFF2D9C4), Color(0xFFDDB79A)],
      bench: Color(0xFF6B4532),
    ),
    StudioPalette(
      clay: Color(0xFF6B5A50),
      glazes: [Color(0xFFC9A54A), Color(0xFF8FB7C9), Color(0xFFB8664A), Color(0xFFEDE6DA)],
      wall: [Color(0xFF3D3442), Color(0xFF2A2430)],
      bench: Color(0xFF453A33),
    ),
  ];
}

/// How the pot looks right now.
class PotLook {
  const PotLook({this.glaze, this.fired = 0, this.bands = false});

  /// Chosen glaze (null while still raw clay).
  final Color? glaze;

  /// 0 raw .. 1 fully fired (glossy, glaze set).
  final double fired;

  /// Two thin decorative rings.
  final bool bands;
}

/// Draws the studio, the wheel, the spinning clay and the target outline.
class WheelPainter extends CustomPainter {
  WheelPainter({
    required this.engine,
    required this.palette,
    required this.dark,
    required this.still,
    required this.look,
    required this.showTarget,
    super.repaint,
  });

  final ClayEngine engine;
  final StudioPalette palette;
  final bool dark;
  final bool still;
  final PotLook look;
  final bool showTarget;

  Color _shade(Color c, double f) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness * f).clamp(0.0, 1.0)).toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    _paintStudio(canvas, size);
    _paintWheel(canvas, size);
    _paintPot(canvas, size);
    if (showTarget) _paintTarget(canvas, size);
    _paintFingers(canvas);
  }

  void _paintStudio(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final wall = dark
        ? [_shade(palette.wall[0], 0.32), _shade(palette.wall[1], 0.26)]
        : palette.wall;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), wall),
    );
    // Soft window light.
    final light = Offset(w * 0.2, h * 0.22);
    canvas.drawCircle(
      light,
      w * 0.7,
      Paint()
        ..shader = ui.Gradient.radial(light, w * 0.7, [
          Colors.white.withValues(alpha: dark ? 0.06 : 0.35),
          Colors.white.withValues(alpha: 0),
        ]),
    );
    // A shelf with a few finished pots in silhouette.
    final shelfY = h * 0.3;
    final shelf = Paint()..color = _shade(palette.bench, dark ? 0.6 : 1).withValues(alpha: 0.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.04, shelfY, w * 0.92, 6), const Radius.circular(3)),
      shelf,
    );
    final ghost = Paint()..color = _shade(palette.bench, dark ? 0.7 : 1).withValues(alpha: 0.22);
    for (final (x, pw, ph) in [(0.12, 0.07, 0.055), (0.24, 0.05, 0.08), (0.78, 0.08, 0.05), (0.9, 0.045, 0.07)]) {
      final r = Rect.fromLTWH(w * x - w * pw / 2, shelfY - h * ph, w * pw, h * ph);
      canvas.drawRRect(RRect.fromRectAndCorners(r, topLeft: Radius.circular(w * pw * 0.4), topRight: Radius.circular(w * pw * 0.4)), ghost);
    }
    // Bench.
    final benchTop = engine.baseY + engine.scale * 0.14;
    canvas.drawRect(
      Rect.fromLTRB(0, benchTop, w, h),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, benchTop), Offset(0, h), [
          _shade(palette.bench, dark ? 0.55 : 1.0),
          _shade(palette.bench, dark ? 0.4 : 0.75),
        ]),
    );
  }

  void _paintWheel(Canvas canvas, Size size) {
    final cx = engine.centerX;
    final base = engine.baseY;
    final s = engine.scale;
    const k = ClayTuning.tilt;
    // Splash pan.
    final pan = Rect.fromCenter(center: Offset(cx, base + s * 0.07), width: s * 1.25, height: s * 1.25 * k * 1.4);
    canvas.drawOval(pan.shift(Offset(0, s * 0.05)), Paint()..color = Colors.black.withValues(alpha: 0.18));
    canvas.drawOval(pan, Paint()..color = dark ? const Color(0xFF3A3F47) : const Color(0xFF8D96A0));
    canvas.drawOval(pan.deflate(s * 0.03), Paint()..color = dark ? const Color(0xFF2A2E34) : const Color(0xFF6E7781));
    // Wheel head: a short metal cylinder.
    final rx = s * 0.52;
    final top = Rect.fromCenter(center: Offset(cx, base), width: rx * 2, height: rx * 2 * k);
    final side = Path()
      ..addRect(Rect.fromLTRB(cx - rx, base, cx + rx, base + s * 0.035))
      ..addOval(top.shift(Offset(0, s * 0.035)));
    canvas.drawPath(side, Paint()..color = dark ? const Color(0xFF4C535C) : const Color(0xFFA7B0BA));
    canvas.drawOval(
      top,
      Paint()
        ..shader = ui.Gradient.linear(top.centerLeft, top.centerRight, [
          dark ? const Color(0xFF5B636D) : const Color(0xFFC3CBD3),
          dark ? const Color(0xFF7A838D) : const Color(0xFFE4E9EE),
          dark ? const Color(0xFF545B64) : const Color(0xFFB4BDC6),
        ], const [0, 0.4, 1]),
    );
    // Turning marks so you can see it spin.
    final mark = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final spin = still ? 0.0 : engine.spin;
    for (var j = 0; j < 8; j++) {
      final a = spin + j * math.pi / 4;
      final p = Offset(cx + math.cos(a) * rx * 0.82, base + math.sin(a) * rx * 0.82 * k);
      final q = Offset(cx + math.cos(a) * rx * 0.95, base + math.sin(a) * rx * 0.95 * k);
      canvas.drawLine(p, q, mark);
    }
  }

  void _paintPot(Canvas canvas, Size size) {
    final e = engine;
    final n = e.radii.length;
    final s = e.scale;
    final cx = e.centerX;
    const k = ClayTuning.tilt;
    final f = look.fired;
    final glaze = look.glaze;
    Color bodyAt(double u) {
      final wet = dark ? _shade(palette.clay, 0.85) : palette.clay;
      if (glaze == null) return wet;
      // The foot stays bare clay, the rest takes the glaze as it fires.
      final g = u < 0.07 ? _shade(palette.clay, 1.05) : glaze;
      return Color.lerp(wet, g, f)!;
    }

    double px(int i) => e.radii[i] * s;
    double py(int i) => e.baseY - i / (n - 1) * e.height * s;

    // Shadow on the wheel.
    final footR = px(0);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, e.baseY + 2), width: footR * 2.3, height: footR * 2.3 * k),
      Paint()..color = Colors.black.withValues(alpha: 0.22),
    );

    // Body: one smooth silhouette, filled with horizontal strips that are
    // each lit like a turning cylinder. The clip keeps the edges smooth and
    // the strips overlap without antialiasing, so no seams show.
    final body = Path()..moveTo(cx - px(0), py(0));
    for (var i = 1; i < n; i++) {
      body.lineTo(cx - px(i), py(i));
    }
    for (var i = n - 1; i >= 0; i--) {
      body.lineTo(cx + px(i), py(i));
    }
    body.close();
    canvas.save();
    canvas.clipPath(body);
    final gloss = glaze == null ? 0.0 : f;
    Color lit(Color c, double l) => l < 1
        ? Color.lerp(c, Colors.black, 1 - l)!
        : Color.lerp(c, Colors.white, (l - 1) * 0.6)!;
    for (var i = 0; i < n - 1; i++) {
      final y0 = py(i), y1 = py(i + 1);
      // Slope averaged over a few slices so the light changes smoothly.
      final a = math.max(0, i - 3), b = math.min(n - 1, i + 4);
      final slope = (px(b) - px(a)) / math.max(0.5, py(a) - py(b));
      final light = (1.0 - 0.22 * slope).clamp(0.78, 1.1);
      final c = lit(bodyAt(i / (n - 1)), light);
      final rr = math.max(px(i), px(i + 1)) + 1;
      canvas.drawRect(
        Rect.fromLTRB(cx - rr, y1 - 1, cx + rr, y0 + 1),
        Paint()
          ..isAntiAlias = false
          ..shader = ui.Gradient.linear(Offset(cx - rr, 0), Offset(cx + rr, 0), [
            Color.lerp(c, Colors.black, 0.45)!,
            c,
            Color.lerp(c, Colors.white, 0.08 + 0.08 * gloss)!,
            Color.lerp(c, Colors.black, 0.08)!,
            Color.lerp(c, Colors.black, 0.5)!,
          ], const [0, 0.25, 0.4, 0.65, 1]),
      );
    }
    canvas.restore();

    // Throwing rings and spin streaks (only while it is raw clay).
    final raw = glaze == null ? 1.0 : 1 - f;
    if (raw > 0) {
      final ring = Paint()
        ..color = _shade(palette.clay, 0.6).withValues(alpha: 0.35 * raw)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1;
      for (var i = 5; i < n - 3; i += 7) {
        final r = px(i);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx, py(i)), width: r * 2, height: r * 2 * k),
          0.15,
          math.pi - 0.3,
          false,
          ring,
        );
      }
      final spin = still ? 0.4 : e.spin;
      for (var j = 0; j < 7; j++) {
        final a = spin + j * 2 * math.pi / 7;
        final front = math.cos(a);
        if (front < 0.1) continue;
        final path = Path();
        for (var i = 0; i < n; i += 3) {
          final wobble = math.sin(i * 0.35 + j * 1.7) * 0.06;
          final x = cx + math.sin(a + wobble) * px(i);
          if (i == 0) {
            path.moveTo(x, py(i));
          } else {
            path.lineTo(x, py(i));
          }
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = _shade(palette.clay, 0.7).withValues(alpha: 0.22 * front * raw)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      }
      // Wet sheen down the lit side.
      final sheen = Path();
      for (var i = 2; i < n - 2; i++) {
        final x = cx - px(i) * 0.42;
        if (i == 2) {
          sheen.moveTo(x, py(i));
        } else {
          sheen.lineTo(x, py(i));
        }
      }
      canvas.drawPath(
        sheen,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.16 * raw)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.012
          ..strokeCap = StrokeCap.round,
      );
    }

    // Glossy streak and decorative bands once glazed.
    if (glaze != null && f > 0) {
      if (look.bands) {
        final band = Paint()
          ..color = Color.lerp(glaze, Colors.white, 0.55)!.withValues(alpha: 0.85 * f)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.012;
        for (final u in const [0.3, 0.72]) {
          final i = (u * (n - 1)).round();
          final r = px(i);
          canvas.drawArc(
            Rect.fromCenter(center: Offset(cx, py(i)), width: r * 2, height: r * 2 * k),
            0.08,
            math.pi - 0.16,
            false,
            band,
          );
        }
      }
      final shine = Path();
      for (var i = 4; i < n - 4; i++) {
        final x = cx - px(i) * 0.5;
        if (i == 4) {
          shine.moveTo(x, py(i));
        } else {
          shine.lineTo(x, py(i));
        }
      }
      canvas.drawPath(
        shine,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.26 * f)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.014
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
    }

    // Rim: the lip and the dark opening.
    final rt = px(n - 1);
    final topY = py(n - 1);
    final lip = Rect.fromCenter(center: Offset(cx, topY), width: rt * 2, height: rt * 2 * k);
    canvas.drawOval(lip, Paint()..color = _shade(bodyAt(1), 1.12));
    final wall = math.max(1.5, math.min(rt * 0.22, s * 0.03));
    final hole = lip.deflate(wall);
    if (hole.width > 2) {
      canvas.drawOval(
        Rect.fromCenter(center: hole.center, width: hole.width, height: math.max(1, hole.height)),
        Paint()..color = _shade(bodyAt(1), 0.38),
      );
    }
  }

  void _paintTarget(Canvas canvas, Size size) {
    final e = engine;
    final t = e.level.target;
    final n = t.radii.length;
    final s = e.scale;
    final cx = e.centerX;
    final color = (dark ? Colors.white : const Color(0xFF3B2A20)).withValues(alpha: 0.5);
    final dash = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final side in const [-1.0, 1.0]) {
      Offset at(int i) => Offset(cx + side * t.radii[i] * s, e.baseY - i / (n - 1) * t.height * s);
      // Dashes of about equal length along the outline.
      var on = true;
      var run = 0.0;
      for (var i = 0; i < n - 1; i++) {
        final a = at(i), b = at(i + 1);
        run += (b - a).distance;
        if (on) canvas.drawLine(a, b, dash);
        if (run > 7) {
          run = 0;
          on = !on;
        }
      }
    }
    final rt = t.radii.last * s;
    final topY = e.baseY - t.height * s;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, topY), width: rt * 2, height: rt * 2 * ClayTuning.tilt),
      Paint()
        ..color = color.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _paintFingers(Canvas canvas) {
    for (final g in engine.grabs) {
      final p = engine.grabPoint(g);
      final c = engine.toPx(p.dx, p.dy);
      canvas.drawCircle(
        c,
        engine.scale * 0.05,
        Paint()
          ..shader = ui.Gradient.radial(c, engine.scale * 0.05, [
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0),
          ]),
      );
    }
  }

  @override
  bool shouldRepaint(covariant WheelPainter old) =>
      old.look != look || old.dark != dark || old.palette != palette || old.showTarget != showTarget;
}
