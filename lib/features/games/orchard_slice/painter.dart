import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'engine.dart';
import 'fruit.dart';

/// One point of the blade trail.
class BladePoint {
  BladePoint(this.pos, this.time);
  final Offset pos;
  final double time;
}

/// Colours for the wooden table.
class TablePalette {
  const TablePalette({
    required this.planks,
    required this.grain,
    required this.gap,
    required this.vignette,
    required this.blade,
  });

  final List<Color> planks;
  final Color grain;
  final Color gap;
  final Color vignette;
  final Color blade;

  static const light = TablePalette(
    planks: [Color(0xFFC99460), Color(0xFFBF8A55), Color(0xFFD29D68), Color(0xFFC48F5B)],
    grain: Color(0xFF9C6A3C),
    gap: Color(0xFF7A4F2B),
    vignette: Color(0xFF4A2B14),
    blade: Color(0xFFFFFFFF),
  );

  static const dark = TablePalette(
    planks: [Color(0xFF5E4130), Color(0xFF563B2B), Color(0xFF654736), Color(0xFF5A3E2E)],
    grain: Color(0xFF3F2A1D),
    gap: Color(0xFF2A1B12),
    vignette: Color(0xFF0D0805),
    blade: Color(0xFFE6F4FF),
  );
}

/// Draws the table, juice, fruit, halves, the blade and the bomb flash.
class OrchardPainter extends CustomPainter {
  OrchardPainter({
    required this.engine,
    required this.trail,
    required this.palette,
    required this.now,
    required this.still,
    super.repaint,
  });

  final SliceEngine engine;
  final List<BladePoint> trail;
  final TablePalette palette;
  final double Function() now;
  final bool still;

  static ui.Picture? _table;
  static Size? _tableSize;
  static TablePalette? _tablePalette;

  @override
  void paint(Canvas canvas, Size size) {
    _paintTable(canvas, size);
    final e = engine;

    for (final s in e.splats) {
      _paintSplat(canvas, s);
    }

    for (final h in e.halves) {
      _shadow(canvas, h.pos, h.r, size);
    }
    for (final t in e.thrown) {
      _shadow(canvas, t.pos, t.r, size);
    }

    for (final h in e.halves) {
      canvas.save();
      canvas.translate(h.pos.dx, h.pos.dy);
      canvas.rotate(h.rot);
      FruitArt.paintHalf(canvas, h.kind, h.r, h.cut, h.side);
      canvas.restore();
    }

    for (final t in e.thrown) {
      canvas.save();
      canvas.translate(t.pos.dx, t.pos.dy);
      if (t.isBomb) {
        canvas.rotate(math.sin(t.rot) * 0.35);
        FruitArt.paintBomb(canvas, t.r, e.time, still: still);
      } else {
        canvas.rotate(t.rot);
        FruitArt.paintWhole(canvas, t.kind!, t.r);
      }
      canvas.restore();
    }

    final dropPaint = Paint();
    for (final d in e.drops) {
      final a = (d.life / d.maxLife).clamp(0.0, 1.0);
      dropPaint.color = d.color.withValues(alpha: a);
      canvas.drawCircle(d.pos, d.size * (0.6 + 0.4 * a), dropPaint);
    }

    for (final s in e.slashes) {
      final a = (s.life / 0.18).clamp(0.0, 1.0);
      canvas.drawLine(
        s.a,
        s.b,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.9 * a)
          ..strokeWidth = e.unit * 0.16 * a
          ..strokeCap = StrokeCap.round,
      );
    }

    _paintTrail(canvas);
    _paintMisses(canvas, size);
    _paintPopups(canvas);
    _paintBlast(canvas, size);
  }

  void _paintTable(Canvas canvas, Size size) {
    if (_table == null || _tableSize != size || _tablePalette != palette) {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      final p = palette;
      const planks = 5;
      final w = size.width / planks;
      final rnd = math.Random(21);
      for (var i = 0; i < planks; i++) {
        final rect = Rect.fromLTWH(i * w, 0, w + 1, size.height);
        c.drawRect(
          rect,
          Paint()
            ..shader = ui.Gradient.linear(
              rect.topLeft,
              rect.topRight,
              [
                Color.lerp(p.planks[i % 4], Colors.white, 0.04)!,
                p.planks[i % 4],
                Color.lerp(p.planks[i % 4], Colors.black, 0.06)!,
              ],
              [0, 0.5, 1],
            ),
        );
        final grain = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = p.grain.withValues(alpha: 0.35);
        for (var g = 0; g < 7; g++) {
          final x0 = rect.left + w * (0.1 + rnd.nextDouble() * 0.8);
          final path = Path()..moveTo(x0, 0);
          final wav = 2 + rnd.nextDouble() * 5;
          final phase = rnd.nextDouble() * 6;
          for (var y = 0.0; y <= size.height; y += 18) {
            path.lineTo(x0 + math.sin(y / 70 + phase) * wav, y);
          }
          c.drawPath(path, grain);
        }
        // A knot or two.
        if (rnd.nextDouble() < 0.7) {
          final k = Offset(rect.left + w * (0.3 + rnd.nextDouble() * 0.4), size.height * rnd.nextDouble());
          for (var ring = 0; ring < 3; ring++) {
            c.drawOval(
              Rect.fromCenter(center: k, width: 10.0 + ring * 8, height: 22.0 + ring * 12),
              grain,
            );
          }
        }
        c.drawRect(
          Rect.fromLTWH(i * w - 1.5, 0, 3, size.height),
          Paint()..color = p.gap.withValues(alpha: 0.75),
        );
      }
      c.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(
            size.center(Offset.zero),
            size.longestSide * 0.7,
            [p.vignette.withValues(alpha: 0), p.vignette.withValues(alpha: 0.45)],
            [0.55, 1.0],
          ),
      );
      _table = rec.endRecording();
      _tableSize = size;
      _tablePalette = palette;
    }
    canvas.drawPicture(_table!);
  }

  void _paintSplat(Canvas canvas, Splat s) {
    final a = (s.life / Splat.lifetime).clamp(0.0, 1.0);
    final fade = a < 0.4 ? a / 0.4 : 1.0;
    final paint = Paint()..color = s.color.withValues(alpha: 0.55 * fade);
    final rnd = math.Random(s.seed);
    canvas.drawCircle(s.pos, s.r * 0.75, paint);
    for (var i = 0; i < 9; i++) {
      final ang = rnd.nextDouble() * math.pi * 2;
      final d = s.r * (0.5 + rnd.nextDouble() * 0.9);
      canvas.drawCircle(
        s.pos + Offset(math.cos(ang), math.sin(ang)) * d,
        s.r * (0.08 + rnd.nextDouble() * 0.22),
        paint,
      );
    }
    // Drips running down.
    final drip = Paint()
      ..color = paint.color
      ..strokeCap = StrokeCap.round;
    final age = 1 - a;
    for (var i = 0; i < 3; i++) {
      final x = s.pos.dx + (rnd.nextDouble() - 0.5) * s.r;
      final len = s.r * (0.4 + rnd.nextDouble()) * math.min(1.0, age * 2.5);
      drip.strokeWidth = s.r * (0.1 + rnd.nextDouble() * 0.1);
      canvas.drawLine(Offset(x, s.pos.dy), Offset(x, s.pos.dy + s.r * 0.5 + len), drip);
    }
  }

  void _shadow(Canvas canvas, Offset p, double r, Size size) {
    canvas.drawOval(
      Rect.fromCenter(center: p + Offset(r * 0.25, r * 0.55), width: r * 1.9, height: r * 1.5),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.25),
    );
  }

  void _paintTrail(Canvas canvas) {
    if (trail.length < 2) return;
    final t = now();
    const life = 0.14;
    final base = engine.unit * 0.42;
    for (var i = 1; i < trail.length; i++) {
      final a = trail[i - 1];
      final b = trail[i];
      final k = (1 - (t - b.time) / life).clamp(0.0, 1.0);
      final pos = i / (trail.length - 1);
      final w = base * k * (0.25 + 0.75 * pos);
      if (w <= 0.2) continue;
      canvas.drawLine(
        a.pos,
        b.pos,
        Paint()
          ..color = const Color(0xFF9FD8FF).withValues(alpha: 0.35 * k)
          ..strokeWidth = w * 2.4
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        a.pos,
        b.pos,
        Paint()
          ..color = palette.blade.withValues(alpha: k)
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _paintMisses(Canvas canvas, Size size) {
    for (final m in engine.misses) {
      final a = (m.life / 1.2).clamp(0.0, 1.0);
      final s = engine.unit * 0.55;
      final c = Offset(m.x, size.height - s * 2.2);
      final p = Paint()
        ..color = const Color(0xFFE53935).withValues(alpha: a)
        ..strokeWidth = s * 0.38
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(c + Offset(-s, -s), c + Offset(s, s), p);
      canvas.drawLine(c + Offset(s, -s), c + Offset(-s, s), p);
    }
  }

  void _paintPopups(Canvas canvas) {
    for (final p in engine.popups) {
      final a = (p.life / 1.1).clamp(0.0, 1.0);
      final rise = (1 - a) * engine.unit * 1.6;
      final pop = Curves.elasticOut.transform((1 - a).clamp(0.0, 0.5) * 2);
      final fontSize = engine.unit * (p.big ? 0.72 : 0.5) * (0.6 + 0.4 * pop);
      final tp = TextPainter(
        text: TextSpan(
          text: p.text,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            color: const Color(0xFFFFE066).withValues(alpha: a),
            shadows: [
              Shadow(color: Colors.black.withValues(alpha: 0.6 * a), offset: const Offset(0, 2), blurRadius: 3),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p.pos - Offset(tp.width / 2, tp.height / 2 + rise + engine.unit));
    }
  }

  void _paintBlast(Canvas canvas, Size size) {
    final b = engine.blast;
    if (b == null) return;
    final age = engine.blastAge;
    // A warm, soft bloom instead of a hard white flash.
    final k = (1 - age / (still ? 0.5 : 0.8)).clamp(0.0, 1.0);
    if (k <= 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(
          b,
          size.longestSide * (0.3 + 0.7 * (1 - k)),
          [
            const Color(0xFFFFF2C2).withValues(alpha: (still ? 0.4 : 0.75) * k),
            const Color(0xFFFF8A3D).withValues(alpha: 0.35 * k),
            const Color(0x00FF8A3D),
          ],
          [0, 0.4, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(covariant OrchardPainter old) =>
      old.engine != engine || old.palette != palette;
}
