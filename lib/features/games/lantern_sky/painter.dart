import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'engine.dart';
import 'levels.dart';

/// Colours for one chapter's night.
class SkyPalette {
  const SkyPalette({
    required this.sky,
    required this.farHills,
    required this.nearHills,
    required this.water,
    required this.moon,
    required this.paper,
    this.snow = false,
  });

  /// Top, middle and horizon colours.
  final List<Color> sky;
  final Color farHills;
  final Color nearHills;
  final Color water;
  final Color moon;

  /// Lantern paper colours (lit from inside).
  final List<Color> paper;

  /// Snowy peaks instead of round hills.
  final bool snow;

  static const List<SkyPalette> chapters = [
    // First Light: dusk, the last orange on the horizon.
    SkyPalette(
      sky: [Color(0xFF1C2556), Color(0xFF5E4486), Color(0xFFEE9A6A)],
      farHills: Color(0xFF4B3A6E),
      nearHills: Color(0xFF2A2248),
      water: Color(0xFF332D5E),
      moon: Color(0xFFFFF1D6),
      paper: [Color(0xFFFF9F43), Color(0xFFFFB45E), Color(0xFFF7894A)],
    ),
    // River Breeze: blue hour.
    SkyPalette(
      sky: [Color(0xFF0E1C44), Color(0xFF283C78), Color(0xFF8569A6)],
      farHills: Color(0xFF26335F),
      nearHills: Color(0xFF151C3B),
      water: Color(0xFF1C2852),
      moon: Color(0xFFF4F1FF),
      paper: [Color(0xFFFFA94D), Color(0xFFFFC46B), Color(0xFFFF8F5A)],
    ),
    // Festival Night: plum sky, red and gold lanterns.
    SkyPalette(
      sky: [Color(0xFF190F33), Color(0xFF3D1E5B), Color(0xFFA0446D)],
      farHills: Color(0xFF3A1D4E),
      nearHills: Color(0xFF200F2E),
      water: Color(0xFF2A163F),
      moon: Color(0xFFFFE6E0),
      paper: [Color(0xFFF2545B), Color(0xFFFFB13B), Color(0xFFFF7A9A)],
    ),
    // Mountain Air: cold and clear.
    SkyPalette(
      sky: [Color(0xFF071630), Color(0xFF17385C), Color(0xFF41708C)],
      farHills: Color(0xFF2B4966),
      nearHills: Color(0xFF15273C),
      water: Color(0xFF14304A),
      moon: Color(0xFFEAF6FF),
      paper: [Color(0xFFFFB25C), Color(0xFFFFD27A), Color(0xFFFF9466)],
      snow: true,
    ),
    // Starfall: deep night.
    SkyPalette(
      sky: [Color(0xFF04050E), Color(0xFF131536), Color(0xFF2E2C62)],
      farHills: Color(0xFF1D1C40),
      nearHills: Color(0xFF0B0B1E),
      water: Color(0xFF111232),
      moon: Color(0xFFFFF8E8),
      paper: [Color(0xFFFFA24A), Color(0xFFB98CFF), Color(0xFFFFC765)],
    ),
  ];
}

/// Draws one paper sky lantern centred on the origin.
class LanternArt {
  LanternArt._();

  static const Color _flame = Color(0xFFFFF4C2);
  static const Color _warm = Color(0xFFFFE19A);

  /// [s] is the body half-width. [light] 0..1. [flicker] -1..1.
  static void paint(
    Canvas canvas,
    double s,
    Color paper, {
    double light = 1,
    double flicker = 0,
    double opacity = 1,
    bool glow = true,
  }) {
    final h = s * 2.5; // body height
    final top = -h * 0.55;
    final bottom = h * 0.45;
    final bodyW = s;
    final footW = s * 0.68;

    if (glow && light > 0) {
      final g = s * (4.2 + 0.25 * flicker);
      canvas.drawCircle(
        Offset(0, h * 0.1),
        g,
        Paint()
          ..shader = ui.Gradient.radial(Offset(0, h * 0.1), g, [
            _warm.withValues(alpha: 0.42 * light * opacity),
            paper.withValues(alpha: 0.16 * light * opacity),
            paper.withValues(alpha: 0),
          ], const [0, 0.35, 1]),
      );
    }

    final body = Path()
      ..moveTo(-footW, bottom)
      ..cubicTo(-bodyW * 1.08, bottom - h * 0.35, -bodyW * 1.1, top + h * 0.2, -bodyW * 0.8, top + h * 0.04)
      ..quadraticBezierTo(0, top - h * 0.07, bodyW * 0.8, top + h * 0.04)
      ..cubicTo(bodyW * 1.1, top + h * 0.2, bodyW * 1.08, bottom - h * 0.35, footW, bottom)
      ..quadraticBezierTo(0, bottom + h * 0.05, -footW, bottom)
      ..close();

    final dark = Color.lerp(paper, const Color(0xFF2A1B2E), 0.62)!;
    final lit = Color.lerp(paper, _warm, 0.55)!;
    final topC = Color.lerp(dark, paper, light)!;
    final bottomC = Color.lerp(dark, lit, light)!;
    canvas.drawPath(
      body,
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, bottom), [
          topC.withValues(alpha: opacity),
          bottomC.withValues(alpha: opacity),
        ]),
    );
    // Glow from the flame inside.
    if (light > 0) {
      canvas.save();
      canvas.clipPath(body);
      final r = h * 0.75;
      canvas.drawCircle(
        Offset(0, bottom - h * 0.1),
        r,
        Paint()
          ..shader = ui.Gradient.radial(Offset(0, bottom - h * 0.1), r, [
            Colors.white.withValues(alpha: 0.55 * light * opacity),
            _warm.withValues(alpha: 0.25 * light * opacity),
            _warm.withValues(alpha: 0),
          ], const [0, 0.4, 1]),
      );
      canvas.restore();
    }
    // Paper ribs.
    final rib = Paint()
      ..color = dark.withValues(alpha: 0.35 * opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, s * 0.06);
    for (final k in const [-0.45, 0.45]) {
      canvas.drawPath(
        Path()
          ..moveTo(k * footW * 0.95, bottom)
          ..quadraticBezierTo(k * bodyW * 1.35, (top + bottom) / 2, k * bodyW * 0.85, top + h * 0.02),
        rib,
      );
    }
    // Rim and flame at the open bottom.
    canvas.drawLine(
      Offset(-footW * 0.95, bottom),
      Offset(footW * 0.95, bottom),
      Paint()
        ..color = Color.lerp(dark, const Color(0xFF6B3A1E), 0.5)!.withValues(alpha: opacity)
        ..strokeWidth = math.max(1, s * 0.12)
        ..strokeCap = StrokeCap.round,
    );
    if (light > 0.05) {
      final fh = s * (0.55 + 0.12 * flicker) * light;
      final fy = bottom - s * 0.08;
      final flame = Path()
        ..moveTo(0, fy - fh)
        ..quadraticBezierTo(s * 0.22, fy - fh * 0.3, 0, fy)
        ..quadraticBezierTo(-s * 0.22, fy - fh * 0.3, 0, fy - fh)
        ..close();
      canvas.drawPath(flame, Paint()..color = _flame.withValues(alpha: opacity));
    }
  }
}

/// Draws the whole scene: sky, moon, wind, stars, hills, lake, lanterns.
class SkyPainter extends CustomPainter {
  SkyPainter({
    required this.engine,
    required this.palette,
    required this.dark,
    required this.still,
    super.repaint,
  });

  final SkyEngine engine;
  final SkyPalette palette;
  final bool dark;

  /// Reduce motion: no twinkle, sway or streaks.
  final bool still;

  static final List<(double, double, double, double)> _dust = () {
    final r = math.Random(404);
    return [
      for (var i = 0; i < 90; i++)
        (r.nextDouble(), r.nextDouble() * 0.7, 0.4 + r.nextDouble() * 1.1, r.nextDouble() * 6.28),
    ];
  }();

  static final List<(double, double, double)> _streaks = () {
    final r = math.Random(77);
    return [
      for (var i = 0; i < 22; i++)
        (r.nextDouble(), SkyTuning.starTop - 0.06 + r.nextDouble() * 0.56, 0.5 + r.nextDouble()),
    ];
  }();

  Color _night(Color c) => dark ? Color.lerp(c, Colors.black, 0.22)! : c;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = engine.time;
    final w = size.width;
    final h = size.height;
    final unit = SkyTuning.unitOf(size);
    final waterY = SkyTuning.waterTop * h;

    // Sky.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, waterY), [
          _night(palette.sky[0]),
          _night(palette.sky[1]),
          _night(palette.sky[2]),
        ], const [0, 0.55, 1]),
    );

    // Background stars.
    for (final (x, y, r, ph) in _dust) {
      final tw = still ? 0.7 : 0.55 + 0.45 * math.sin(t * 1.3 + ph);
      final fadeLow = (1 - y / 0.7).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(x * w, y * h),
        r,
        Paint()..color = Colors.white.withValues(alpha: 0.6 * tw * (0.25 + 0.75 * fadeLow)),
      );
    }

    // Moon.
    // Top right, above the stars and clear of the star counter.
    final moonC = Offset(w * 0.86, h * 0.115);
    final moonR = unit * 0.06;
    canvas.drawCircle(
      moonC,
      moonR * 4,
      Paint()
        ..shader = ui.Gradient.radial(moonC, moonR * 4, [
          palette.moon.withValues(alpha: 0.22),
          palette.moon.withValues(alpha: 0),
        ]),
    );
    canvas.drawCircle(moonC, moonR, Paint()..color = palette.moon);
    canvas.drawCircle(
      moonC + Offset(moonR * 0.35, -moonR * 0.2),
      moonR * 0.85,
      Paint()..color = _night(palette.sky[1]).withValues(alpha: 0.18),
    );

    _paintWind(canvas, size);
    _paintStars(canvas, size);
    _paintHills(canvas, size);
    _paintWater(canvas, size);

    // Lanterns: reflections first, then the lanterns, held ones on top.
    for (final l in engine.lanterns) {
      _paintReflection(canvas, size, l);
    }
    for (final pass in const [false, true]) {
      for (final l in engine.lanterns) {
        if (l.held != pass) continue;
        _paintLantern(canvas, size, l);
      }
    }
  }

  void _paintWind(Canvas canvas, Size size) {
    final level = engine.level;
    if (level.calm || still) return;
    final t = engine.time;
    for (final (sx, sy, len) in _streaks) {
      final wv = level.windAt(sy, t);
      final strength = (wv.abs() / 0.06).clamp(0.0, 1.0);
      if (strength < 0.05) continue;
      // Each streak travels with the wind and wraps around.
      final x = ((sx + wv * t * 2.2) % 1.3 + 1.3) % 1.3 - 0.15;
      final y = sy * size.height + math.sin(t * 0.7 + sx * 9) * 4;
      final l = size.width * 0.07 * len * (0.5 + strength);
      final a = Offset(x * size.width, y);
      final b = a - Offset(l * wv.sign, 0);
      canvas.drawLine(
        a,
        b,
        Paint()
          ..shader = ui.Gradient.linear(a, b, [
            Colors.white.withValues(alpha: 0.16 * strength),
            Colors.white.withValues(alpha: 0),
          ])
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _paintStars(Canvas canvas, Size size) {
    final t = engine.time;
    final r = engine.catchRadius;
    const gold = Color(0xFFFFE08A);

    // Constellation lines once every star is lit.
    final age = engine.allLitAge;
    if (age != null) {
      final order = engine.level.order;
      final segs = order.length - 1;
      for (var i = 0; i < segs; i++) {
        final k = ((age - 0.3 - i * (1.2 / math.max(1, segs))) / 0.35).clamp(0.0, 1.0);
        if (k <= 0) continue;
        final a = engine.starPx(engine.stars[order[i]]);
        final b = engine.starPx(engine.stars[order[i + 1]]);
        final e = Offset.lerp(a, b, k)!;
        canvas.drawLine(
          a,
          e,
          Paint()
            ..color = gold.withValues(alpha: 0.25)
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        canvas.drawLine(
          a,
          e,
          Paint()
            ..color = gold.withValues(alpha: 0.85)
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    for (final s in engine.stars) {
      final p = engine.starPx(s);
      if (s.spot.moves && !s.lit) {
        // The loop a drifting star follows.
        final c = Offset(s.spot.x * size.width, s.spot.y * size.height);
        canvas.drawOval(
          Rect.fromCenter(
            center: c,
            width: s.spot.orbitX * 2 * size.width,
            height: s.spot.orbitY * 2 * size.height,
          ),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.08)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      }
      if (!s.lit) {
        final pulse = still ? 0.5 : 0.5 + 0.5 * math.sin(t * 2 + s.spot.x * 10);
        canvas.drawCircle(
          p,
          r * (0.62 + 0.05 * pulse),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.18 + 0.1 * pulse)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
        _sparkle(canvas, p, r * 0.32, Colors.white.withValues(alpha: 0.45 + 0.2 * pulse));
        continue;
      }
      // Lit: pops in big, settles, keeps a soft glow.
      final a = s.litAge;
      final pop = a < 0.5 ? 1 + 0.6 * math.sin(a / 0.5 * math.pi) : 1.0;
      final tw = still ? 1.0 : 0.9 + 0.1 * math.sin(t * 3 + s.spot.y * 20);
      canvas.drawCircle(
        p,
        r * 1.5,
        Paint()
          ..shader = ui.Gradient.radial(p, r * 1.5, [
            gold.withValues(alpha: 0.45 * tw),
            gold.withValues(alpha: 0),
          ]),
      );
      _sparkle(canvas, p, r * 0.55 * pop * tw, const Color(0xFFFFF6D8));
      // A ring of light that spreads out when the star is lit.
      if (a < 0.9 && !still) {
        final k = a / 0.9;
        canvas.drawCircle(
          p,
          r * (0.6 + 1.6 * k),
          Paint()
            ..color = gold.withValues(alpha: 0.6 * (1 - k))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
  }

  /// A soft four-pointed star.
  void _sparkle(Canvas canvas, Offset c, double r, Color color) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawCircle(c, r * 0.18, Paint()..color = Colors.white.withValues(alpha: color.a));
  }

  void _paintHills(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final waterY = SkyTuning.waterTop * h;

    Path ridge(double base, double amp, double f1, double f2, double ph) {
      final p = Path()..moveTo(0, waterY + 1);
      for (var i = 0; i <= 48; i++) {
        final x = w * i / 48;
        final u = i / 48;
        final y = base -
            amp * (0.6 * math.sin(u * f1 + ph) + 0.4 * math.sin(u * f2 + ph * 2)).abs();
        p.lineTo(x, y);
      }
      return p
        ..lineTo(w, waterY + 1)
        ..close();
    }

    if (palette.snow) {
      // Pointed peaks with snow caps.
      final peaks = Path()..moveTo(0, waterY + 1);
      final caps = Path();
      const pts = [0.0, 0.12, 0.22, 0.38, 0.5, 0.63, 0.78, 0.9, 1.0];
      const hs = [0.66, 0.6, 0.67, 0.56, 0.65, 0.58, 0.64, 0.6, 0.67];
      for (var i = 0; i < pts.length; i++) {
        peaks.lineTo(pts[i] * w, hs[i] * h);
        if (i > 0 && i < pts.length - 1 && hs[i] < hs[i - 1] && hs[i] < hs[i + 1]) {
          final tip = Offset(pts[i] * w, hs[i] * h);
          final dl = Offset(pts[i - 1] * w, hs[i - 1] * h) - tip;
          final dr = Offset(pts[i + 1] * w, hs[i + 1] * h) - tip;
          final drop = h * 0.028;
          caps
            ..moveTo(tip.dx, tip.dy)
            ..lineTo(tip.dx + dl.dx * 0.32, tip.dy + dl.dy * 0.32)
            ..lineTo(tip.dx + dl.dx * 0.2, tip.dy + dl.dy * 0.2 + drop)
            ..lineTo(tip.dx + dl.dx * 0.08, tip.dy + dl.dy * 0.08 + drop * 0.6)
            ..lineTo(tip.dx, tip.dy + drop * 1.15)
            ..lineTo(tip.dx + dr.dx * 0.1, tip.dy + dr.dy * 0.1 + drop * 0.7)
            ..lineTo(tip.dx + dr.dx * 0.22, tip.dy + dr.dy * 0.22 + drop * 0.9)
            ..lineTo(tip.dx + dr.dx * 0.32, tip.dy + dr.dy * 0.32)
            ..close();
        }
      }
      peaks
        ..lineTo(w, waterY + 1)
        ..close();
      canvas.drawPath(peaks, Paint()..color = _night(palette.farHills));
      canvas.drawPath(caps, Paint()..color = Colors.white.withValues(alpha: 0.55));
    } else {
      canvas.drawPath(
        ridge(waterY - h * 0.045, h * 0.07, 7, 13, engine.level.number * 0.7),
        Paint()..color = _night(palette.farHills),
      );
    }
    canvas.drawPath(
      ridge(waterY - h * 0.008, h * 0.035, 9, 17, engine.level.number * 1.3 + 2),
      Paint()..color = _night(palette.nearHills),
    );
  }

  void _paintWater(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final waterY = SkyTuning.waterTop * h;
    final rect = Rect.fromLTRB(0, waterY, w, h);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [
          _night(Color.lerp(palette.water, palette.sky[2], 0.35)!),
          _night(palette.water),
          _night(Color.lerp(palette.water, Colors.black, 0.35)!),
        ], const [0, 0.3, 1]),
    );
    // Gentle ripple lines.
    final t = still ? 0.0 : engine.time;
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 9; i++) {
      final y = waterY + (h - waterY) * (0.08 + i * 0.105);
      final off = math.sin(t * 0.4 + i * 1.7) * w * 0.05;
      final len = w * (0.12 + 0.05 * (i % 3));
      final x = ((i * 0.37) % 1) * w + off;
      canvas.drawLine(Offset(x, y), Offset(x + len, y), line);
    }
    // Moon path on the water.
    final moonX = w * 0.86;
    for (var i = 0; i < 6; i++) {
      final y = waterY + (h - waterY) * (0.05 + i * 0.12);
      final half = w * (0.025 + i * 0.012) * (still ? 1 : 0.8 + 0.2 * math.sin(t + i));
      canvas.drawLine(
        Offset(moonX - half, y),
        Offset(moonX + half, y),
        Paint()
          ..color = palette.moon.withValues(alpha: 0.18 - i * 0.02)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  double _scaleOf(Lantern l) {
    // Smaller as it rises, as if floating away.
    final k = ((SkyTuning.launchY - l.flight.y) / SkyTuning.launchY).clamp(0.0, 1.0);
    return 1 - 0.38 * k;
  }

  Color _paperOf(Lantern l) => palette.paper[l.hue % palette.paper.length];

  void _paintLantern(Canvas canvas, Size size, Lantern l) {
    final p = engine.lanternPx(l);
    final s = SkyTuning.unitOf(size) * 0.052 * _scaleOf(l);
    final t = engine.time;
    final flicker = still ? 0.0 : math.sin(t * 13 + l.seed) * 0.6 + math.sin(t * 7.3 + l.seed * 2) * 0.4;
    final sway = still
        ? 0.0
        : (l.held ? 0.0 : (l.flight.vx * 1.4).clamp(-0.25, 0.25)) +
              0.05 * math.sin(t * 1.6 + l.seed);
    final bob = l.held && !still ? math.sin(t * 3 + l.seed) * 2 : 0.0;
    canvas.save();
    canvas.translate(p.dx, p.dy + bob);
    canvas.rotate(sway);
    LanternArt.paint(
      canvas,
      s,
      _paperOf(l),
      light: l.light,
      flicker: flicker,
      opacity: l.fade.clamp(0.0, 1.0),
    );
    canvas.restore();
  }

  void _paintReflection(Canvas canvas, Size size, Lantern l) {
    final waterY = SkyTuning.waterTop * size.height;
    final p = engine.lanternPx(l);
    final above = waterY - p.dy;
    final reach = size.height * 0.5;
    if (above > reach) return;
    final k = (1 - math.max(0.0, above) / reach) * l.light * l.fade.clamp(0.0, 1.0);
    if (k <= 0.01) return;
    final rw = SkyTuning.unitOf(size) * 0.11 * _scaleOf(l);
    // Over the water the glow sits just below the lantern; above it, the
    // mirror image is squashed towards the shore.
    final ry = p.dy >= waterY ? p.dy + rw * 1.1 : waterY + above * 0.35 + 6;
    final c = Offset(p.dx, math.min(size.height - 4, ry));
    canvas.drawOval(
      Rect.fromCenter(center: c, width: rw * 1.6, height: rw * 0.55),
      Paint()
        ..shader = ui.Gradient.radial(c, rw * 0.8, [
          _paperOf(l).withValues(alpha: 0.5 * k),
          _paperOf(l).withValues(alpha: 0),
        ]),
    );
  }

  @override
  bool shouldRepaint(covariant SkyPainter old) =>
      old.palette != palette || old.dark != dark || old.still != still;
}
