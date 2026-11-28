import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Every fruit that can be thrown.
enum FruitKind {
  watermelon,
  orange,
  apple,
  lemon,
  peach,
  pear,
  coconut,
  pineapple,
  plum,
  kiwi,
}

extension FruitKindInfo on FruitKind {
  /// Hit radius relative to the board's fruit unit.
  double get size => switch (this) {
    FruitKind.watermelon => 1.45,
    FruitKind.pineapple => 1.25,
    FruitKind.coconut => 1.12,
    FruitKind.orange => 1.0,
    FruitKind.apple => 1.0,
    FruitKind.pear => 1.0,
    FruitKind.peach => 0.95,
    FruitKind.lemon => 0.9,
    FruitKind.plum => 0.76,
    FruitKind.kiwi => 0.72,
  };

  /// Colour of the juice spray and the splat left on the board.
  Color get juice => switch (this) {
    FruitKind.watermelon => const Color(0xFFE8344A),
    FruitKind.orange => const Color(0xFFFF9A1F),
    FruitKind.apple => const Color(0xFFF3DE8C),
    FruitKind.lemon => const Color(0xFFFFE03D),
    FruitKind.peach => const Color(0xFFFFAA48),
    FruitKind.pear => const Color(0xFFDDE78A),
    FruitKind.coconut => const Color(0xFFF4F1E6),
    FruitKind.pineapple => const Color(0xFFFFCF33),
    FruitKind.plum => const Color(0xFFB2306B),
    FruitKind.kiwi => const Color(0xFF86C440),
  };

  String get label => switch (this) {
    FruitKind.watermelon => 'watermelon',
    FruitKind.orange => 'orange',
    FruitKind.apple => 'apple',
    FruitKind.lemon => 'lemon',
    FruitKind.peach => 'peach',
    FruitKind.pear => 'pear',
    FruitKind.coconut => 'coconut',
    FruitKind.pineapple => 'pineapple',
    FruitKind.plum => 'plum',
    FruitKind.kiwi => 'kiwi',
  };
}

/// Draws fruits, fruit halves and bombs, centred on the canvas origin.
/// [r] is the hit radius in pixels.
class FruitArt {
  FruitArt._();

  static final Map<(FruitKind, int), Path> _outlines = {};

  /// The fruit's silhouette (without leaves, stems or crown).
  static Path outline(FruitKind k, double r) {
    final key = (k, (r * 4).round());
    return _outlines.putIfAbsent(key, () => _buildOutline(k, r));
  }

  static Path _buildOutline(FruitKind k, double r) {
    switch (k) {
      case FruitKind.watermelon:
        return Path()..addOval(
          Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * 1.8),
        );
      case FruitKind.lemon:
        return Path()
          ..moveTo(-r * 1.12, 0)
          ..cubicTo(-r * 0.95, -r * 0.2, -r * 0.8, -r * 0.82, 0, -r * 0.84)
          ..cubicTo(r * 0.8, -r * 0.82, r * 0.95, -r * 0.2, r * 1.12, 0)
          ..cubicTo(r * 0.95, r * 0.2, r * 0.8, r * 0.82, 0, r * 0.84)
          ..cubicTo(-r * 0.8, r * 0.82, -r * 0.95, r * 0.2, -r * 1.12, 0)
          ..close();
      case FruitKind.apple:
        return Path()
          ..moveTo(0, -r * 0.72)
          ..cubicTo(r * 0.35, -r * 1.05, r * 1.05, -r * 0.95, r * 1.0, -r * 0.1)
          ..cubicTo(r * 0.98, r * 0.55, r * 0.6, r * 1.0, r * 0.25, r * 0.95)
          ..cubicTo(r * 0.12, r * 0.92, -r * 0.12, r * 0.92, -r * 0.25, r * 0.95)
          ..cubicTo(-r * 0.6, r * 1.0, -r * 0.98, r * 0.55, -r * 1.0, -r * 0.1)
          ..cubicTo(-r * 1.05, -r * 0.95, -r * 0.35, -r * 1.05, 0, -r * 0.72)
          ..close();
      case FruitKind.pear:
        return Path()
          ..moveTo(0, -r * 1.05)
          ..cubicTo(r * 0.38, -r * 1.05, r * 0.42, -r * 0.55, r * 0.55, -r * 0.2)
          ..cubicTo(r * 0.75, r * 0.15, r * 0.95, r * 0.35, r * 0.88, r * 0.7)
          ..cubicTo(r * 0.8, r * 1.05, -r * 0.8, r * 1.05, -r * 0.88, r * 0.7)
          ..cubicTo(-r * 0.95, r * 0.35, -r * 0.75, r * 0.15, -r * 0.55, -r * 0.2)
          ..cubicTo(-r * 0.42, -r * 0.55, -r * 0.38, -r * 1.05, 0, -r * 1.05)
          ..close();
      case FruitKind.pineapple:
        return Path()..addOval(
          Rect.fromCenter(center: Offset(0, r * 0.12), width: r * 1.6, height: r * 1.9),
        );
      case FruitKind.plum:
        return Path()..addOval(
          Rect.fromCenter(center: Offset.zero, width: r * 1.9, height: r * 2.05),
        );
      case FruitKind.kiwi:
        return Path()..addOval(
          Rect.fromCenter(center: Offset.zero, width: r * 2.25, height: r * 1.8),
        );
      case FruitKind.coconut:
        return Path()..addOval(
          Rect.fromCenter(center: Offset.zero, width: r * 2.0, height: r * 2.1),
        );
      case FruitKind.orange:
      case FruitKind.peach:
        return Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
    }
  }

  // ------------------------------------------------------------ whole fruit

  static void paintWhole(Canvas c, FruitKind k, double r) {
    _paintBack(c, k, r);
    _paintSkin(c, k, r);
    _paintFront(c, k, r);
  }

  /// One half of a sliced fruit. The cut runs along [cut] (radians, in the
  /// fruit's own frame). [side] is +1 or -1 for the two halves.
  static void paintHalf(Canvas c, FruitKind k, double r, double cut, int side) {
    final big = r * 3;
    c.save();
    c.rotate(cut);
    c.clipRect(
      side > 0
          ? Rect.fromLTRB(-big, 0, big, big)
          : Rect.fromLTRB(-big, -big, big, 0),
    );
    c.rotate(-cut);
    _paintBack(c, k, r);
    _paintSkin(c, k, r);
    _paintFront(c, k, r);
    // The juicy cut face.
    final o = outline(k, r);
    c.save();
    c.clipPath(o.transform(_scale(0.9)));
    _paintFlesh(c, k, r);
    c.restore();
    // Wet shine along the cut.
    c.save();
    c.clipPath(o);
    c.rotate(cut);
    c.drawLine(
      Offset(-big, side * r * 0.04),
      Offset(big, side * r * 0.04),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = r * 0.09,
    );
    c.restore();
    c.restore();
  }

  static Float64List _scale(double s) =>
      Float64List.fromList([s, 0, 0, 0, 0, s, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

  static Paint _glossFill(Rect b, Color light, Color base, Color dark) {
    return Paint()
      ..shader = ui.Gradient.radial(
        b.center + Offset(-b.width * 0.22, -b.height * 0.25),
        b.longestSide * 0.72,
        [light, base, dark],
        [0.0, 0.55, 1.0],
      );
  }

  static void _shine(Canvas c, double r, {double x = -0.38, double y = -0.42, double s = 1}) {
    final rect = Rect.fromCenter(
      center: Offset(r * x, r * y),
      width: r * 0.62 * s,
      height: r * 0.34 * s,
    );
    c.save();
    c.translate(rect.center.dx, rect.center.dy);
    c.rotate(-0.6);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rect.width, height: rect.height),
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          rect.width / 2,
          [Colors.white.withValues(alpha: 0.75), Colors.white.withValues(alpha: 0)],
        ),
    );
    c.restore();
  }

  static void _rim(Canvas c, Path o, Color color, double r) {
    c.drawPath(
      o,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, r * 0.05)
        ..color = color,
    );
  }

  /// Things drawn behind the skin (pineapple crown, leaves).
  static void _paintBack(Canvas c, FruitKind k, double r) {
    if (k == FruitKind.pineapple) {
      final leaf = Paint()..color = const Color(0xFF3E9B4A);
      final leafDark = Paint()..color = const Color(0xFF2A7436);
      for (var i = -2; i <= 2; i++) {
        final a = i * 0.32;
        c.save();
        c.translate(0, -r * 0.7);
        c.rotate(a);
        final h = r * (i == 0 ? 0.95 : 0.75 - i.abs() * 0.08);
        final p = Path()
          ..moveTo(-r * 0.14, 0)
          ..quadraticBezierTo(-r * 0.1, -h * 0.6, 0, -h)
          ..quadraticBezierTo(r * 0.1, -h * 0.6, r * 0.14, 0)
          ..close();
        c.drawPath(p, i.isEven ? leaf : leafDark);
        c.restore();
      }
    }
  }

  static void _paintSkin(Canvas c, FruitKind k, double r) {
    final o = outline(k, r);
    final b = o.getBounds();
    switch (k) {
      case FruitKind.watermelon:
        c.drawPath(
          o,
          _glossFill(b, const Color(0xFF6CC765), const Color(0xFF2E8B3E), const Color(0xFF16552A)),
        );
        c.save();
        c.clipPath(o);
        final stripe = Paint()
          ..color = const Color(0xFF175F29)
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.17
          ..strokeCap = StrokeCap.round;
        for (var i = -3; i <= 3; i++) {
          final x = i * r * 0.36;
          final p = Path()..moveTo(x, -r);
          for (var s = 1; s <= 8; s++) {
            p.lineTo(x + (s.isOdd ? r * 0.07 : -r * 0.07) + x * 0.12 * (s / 8), -r + s * r / 4);
          }
          c.drawPath(p, stripe);
        }
        c.restore();
        _shine(c, r * 1.1);
        _rim(c, o, const Color(0xFF0F3F1E), r);
      case FruitKind.orange:
        c.drawPath(
          o,
          _glossFill(b, const Color(0xFFFFC566), const Color(0xFFFF8A12), const Color(0xFFC2540A)),
        );
        final dimple = Paint()..color = const Color(0xFFD9680C).withValues(alpha: 0.35);
        final rnd = math.Random(3);
        for (var i = 0; i < 26; i++) {
          final a = rnd.nextDouble() * math.pi * 2;
          final d = math.sqrt(rnd.nextDouble()) * r * 0.85;
          c.drawCircle(Offset(math.cos(a) * d, math.sin(a) * d), r * 0.035, dimple);
        }
        _shine(c, r);
        _rim(c, o, const Color(0xFFA9470A), r);
      case FruitKind.lemon:
        c.drawPath(
          o,
          _glossFill(b, const Color(0xFFFFF7A0), const Color(0xFFFFDB2E), const Color(0xFFD1A20E)),
        );
        _shine(c, r);
        _rim(c, o, const Color(0xFFB08510), r);
      case FruitKind.apple:
        c.drawPath(
          o,
          _glossFill(b, const Color(0xFFFF7A6E), const Color(0xFFDB2B2B), const Color(0xFF8E1219)),
        );
        c.save();
        c.clipPath(o);
        c.drawCircle(
          Offset(r * 0.45, r * 0.4),
          r * 0.55,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset(r * 0.45, r * 0.4),
              r * 0.55,
              [const Color(0xFFF2B33D).withValues(alpha: 0.55), const Color(0x00F2B33D)],
            ),
        );
        c.restore();
        _shine(c, r);
        _rim(c, o, const Color(0xFF6E0E14), r);
      case FruitKind.pear:
        c.drawPath(
          o,
          _glossFill(b, const Color(0xFFEFF59A), const Color(0xFFB9D34A), const Color(0xFF7A9628)),
        );
        final freckle = Paint()..color = const Color(0xFF8A8A2A).withValues(alpha: 0.4);
        final rnd = math.Random(5);
        for (var i = 0; i < 14; i++) {
          c.drawCircle(
            Offset((rnd.nextDouble() - 0.5) * r * 1.3, rnd.nextDouble() * r * 0.8),
            r * 0.03,
            freckle,
          );
        }
        _shine(c, r, x: -0.3, y: 0.1);
        _rim(c, o, const Color(0xFF627A1F), r);
      case FruitKind.peach:
        c.drawPath(
          o,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset(r * 0.3, r * 0.2),
              r * 1.3,
              [const Color(0xFFE8484F), const Color(0xFFFF8D5C), const Color(0xFFFFC27A)],
              [0.0, 0.5, 1.0],
            ),
        );
        c.drawArc(
          Rect.fromCircle(center: Offset(r * 0.55, 0), radius: r * 0.75),
          math.pi * 0.62,
          math.pi * 0.76,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.06
            ..color = const Color(0xFFB8333A).withValues(alpha: 0.5),
        );
        _shine(c, r, s: 0.8);
        _rim(c, o, const Color(0xFFB8453A), r);
      case FruitKind.coconut:
        c.drawPath(
          o,
          _glossFill(b, const Color(0xFFA8714A), const Color(0xFF6E4326), const Color(0xFF3B2213)),
        );
        final hair = Paint()
          ..color = const Color(0xFF4A2C17)
          ..strokeWidth = math.max(1.0, r * 0.03)
          ..strokeCap = StrokeCap.round;
        final rnd = math.Random(9);
        c.save();
        c.clipPath(o);
        for (var i = 0; i < 40; i++) {
          final p = Offset((rnd.nextDouble() - 0.5) * r * 2, (rnd.nextDouble() - 0.5) * r * 2);
          final a = rnd.nextDouble() * math.pi;
          c.drawLine(p, p + Offset(math.cos(a), math.sin(a)) * r * 0.18, hair);
        }
        c.restore();
        final eye = Paint()..color = const Color(0xFF2B180B);
        for (final e in [Offset(-r * 0.22, -r * 0.55), Offset(r * 0.22, -r * 0.55), Offset(0, -r * 0.3)]) {
          c.drawCircle(e, r * 0.09, eye);
        }
        _shine(c, r, s: 0.7);
      case FruitKind.pineapple:
        c.drawPath(
          o,
          _glossFill(b, const Color(0xFFFFD86B), const Color(0xFFE9A623), const Color(0xFF9E6510)),
        );
        c.save();
        c.clipPath(o);
        final line = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.05
          ..color = const Color(0xFF8A5A10).withValues(alpha: 0.7);
        for (var i = -5; i <= 5; i++) {
          final x = i * r * 0.32;
          c.drawLine(Offset(x - r * 1.2, -r), Offset(x + r * 1.2, r * 1.3), line);
          c.drawLine(Offset(x + r * 1.2, -r), Offset(x - r * 1.2, r * 1.3), line);
        }
        final dot = Paint()..color = const Color(0xFF6B420A);
        for (var i = -4; i <= 4; i++) {
          for (var j = -4; j <= 4; j++) {
            final p = Offset(i * r * 0.32 + (j.isOdd ? r * 0.16 : 0), j * r * 0.27 + r * 0.12);
            c.drawCircle(p, r * 0.035, dot);
          }
        }
        c.restore();
        _shine(c, r, s: 0.8);
        _rim(c, o, const Color(0xFF7D500C), r);
      case FruitKind.plum:
        c.drawPath(
          o,
          _glossFill(b, const Color(0xFFB66FD0), const Color(0xFF6C2A8E), const Color(0xFF34104A)),
        );
        c.drawArc(
          Rect.fromCircle(center: Offset(r * 0.6, 0), radius: r * 0.8),
          math.pi * 0.65,
          math.pi * 0.7,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.06
            ..color = const Color(0xFF2A0B3B).withValues(alpha: 0.5),
        );
        _shine(c, r);
        _rim(c, o, const Color(0xFF270B36), r);
      case FruitKind.kiwi:
        c.drawPath(
          o,
          _glossFill(b, const Color(0xFFB38A5A), const Color(0xFF7D5A34), const Color(0xFF4A321A)),
        );
        final fuzz = Paint()..color = const Color(0xFF5C4023).withValues(alpha: 0.55);
        final rnd = math.Random(11);
        for (var i = 0; i < 50; i++) {
          c.drawCircle(
            Offset((rnd.nextDouble() - 0.5) * r * 2, (rnd.nextDouble() - 0.5) * r * 1.6),
            r * 0.025,
            fuzz,
          );
        }
        _shine(c, r, s: 0.6);
        _rim(c, o, const Color(0xFF3A2612), r);
    }
  }

  /// Stems and leaves on top of the skin.
  static void _paintFront(Canvas c, FruitKind k, double r) {
    final stem = Paint()
      ..color = const Color(0xFF6A4424)
      ..strokeWidth = r * 0.1
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    void leaf(Offset at, double a, double len) {
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(a);
      final p = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(len * 0.5, -len * 0.38, len, 0)
        ..quadraticBezierTo(len * 0.5, len * 0.38, 0, 0)
        ..close();
      c.drawPath(
        p,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(len, 0),
            [const Color(0xFF4FB548), const Color(0xFF2E8A35)],
          ),
      );
      c.drawLine(
        Offset.zero,
        Offset(len * 0.85, 0),
        Paint()
          ..color = const Color(0xFF8BD884).withValues(alpha: 0.7)
          ..strokeWidth = len * 0.04,
      );
      c.restore();
    }

    switch (k) {
      case FruitKind.apple:
        c.drawPath(
          Path()
            ..moveTo(0, -r * 0.7)
            ..quadraticBezierTo(r * 0.02, -r * 1.0, r * 0.14, -r * 1.12),
          stem,
        );
        leaf(Offset(r * 0.08, -r * 0.95), -0.5, r * 0.55);
      case FruitKind.pear:
        c.drawPath(
          Path()
            ..moveTo(0, -r * 1.02)
            ..quadraticBezierTo(-r * 0.02, -r * 1.25, r * 0.12, -r * 1.35),
          stem,
        );
        leaf(Offset(r * 0.04, -r * 1.2), -0.3, r * 0.45);
      case FruitKind.orange:
        c.drawCircle(Offset(0, -r * 0.9), r * 0.08, Paint()..color = const Color(0xFF4F7A22));
        leaf(Offset(0, -r * 0.9), -0.9, r * 0.45);
      case FruitKind.peach:
        leaf(Offset(0, -r * 0.95), -0.7, r * 0.5);
      case FruitKind.plum:
        c.drawLine(Offset(0, -r * 1.0), Offset(r * 0.08, -r * 1.25), stem);
      case FruitKind.lemon:
        c.drawCircle(Offset(-r * 1.08, 0), r * 0.07, Paint()..color = const Color(0xFF8DA21E));
      default:
        break;
    }
  }

  /// The cut face, drawn inside the outline scaled to 90%.
  static void _paintFlesh(Canvas c, FruitKind k, double r) {
    final o = outline(k, r);
    final b = o.getBounds();
    void fill(Color color) => c.drawRect(b.inflate(r), Paint()..color = color);
    void radial(Color inner, Color outer, double radius) => c.drawRect(
      b.inflate(r),
      Paint()
        ..shader = ui.Gradient.radial(b.center, radius, [inner, outer]),
    );

    switch (k) {
      case FruitKind.watermelon:
        fill(const Color(0xFFE8F5C8));
        c.drawPath(
          o.transform(_scale(0.8)),
          Paint()
            ..shader = ui.Gradient.radial(
              Offset.zero,
              r * 1.1,
              [const Color(0xFFFF6A7A), const Color(0xFFE5243B)],
            ),
        );
        final seed = Paint()..color = const Color(0xFF231A16);
        for (var i = 0; i < 10; i++) {
          final a = i / 10 * math.pi * 2;
          final p = Offset(math.cos(a) * r * 0.55, math.sin(a) * r * 0.42);
          c.save();
          c.translate(p.dx, p.dy);
          c.rotate(a);
          c.drawOval(
            Rect.fromCenter(center: Offset.zero, width: r * 0.16, height: r * 0.09),
            seed,
          );
          c.restore();
        }
      case FruitKind.orange:
      case FruitKind.lemon:
        final isOrange = k == FruitKind.orange;
        fill(isOrange ? const Color(0xFFFFE6B8) : const Color(0xFFFFF8D0));
        final flesh = o.transform(_scale(0.86));
        c.drawPath(
          flesh,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset.zero,
              r,
              isOrange
                  ? [const Color(0xFFFFC04D), const Color(0xFFFF8B17)]
                  : [const Color(0xFFFFF59A), const Color(0xFFFFDA2A)],
            ),
        );
        final seg = Paint()
          ..color = Colors.white.withValues(alpha: 0.8)
          ..strokeWidth = r * 0.05;
        for (var i = 0; i < 9; i++) {
          final a = i / 9 * math.pi * 2;
          c.drawLine(Offset.zero, Offset(math.cos(a) * r * 1.1, math.sin(a) * r * 1.1), seg);
        }
        c.drawCircle(Offset.zero, r * 0.1, Paint()..color = Colors.white);
      case FruitKind.apple:
      case FruitKind.pear:
        radial(const Color(0xFFFFFBE8), const Color(0xFFF6E3A8), r);
        c.drawOval(
          Rect.fromCenter(center: Offset.zero, width: r * 0.6, height: r * 0.8),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.04
            ..color = const Color(0xFFDCC37A),
        );
        final seed = Paint()..color = const Color(0xFF5A341A);
        for (var i = 0; i < 5; i++) {
          final a = i / 5 * math.pi * 2 - math.pi / 2;
          c.save();
          c.translate(math.cos(a) * r * 0.16, math.sin(a) * r * 0.16);
          c.rotate(a);
          c.drawOval(
            Rect.fromCenter(center: Offset.zero, width: r * 0.17, height: r * 0.09),
            seed,
          );
          c.restore();
        }
      case FruitKind.peach:
      case FruitKind.plum:
        fill(k == FruitKind.peach ? const Color(0xFFFFC14D) : const Color(0xFFE2C64A));
        radial(
          Colors.transparent,
          (k == FruitKind.peach ? const Color(0xFFFF7A3D) : const Color(0xFFB8306A))
              .withValues(alpha: 0.75),
          r * 1.05,
        );
        c.drawOval(
          Rect.fromCenter(center: Offset.zero, width: r * 0.5, height: r * 0.7),
          Paint()
            ..shader = ui.Gradient.radial(
              Offset(-r * 0.08, -r * 0.1),
              r * 0.4,
              [const Color(0xFFB0683A), const Color(0xFF6E3A1C)],
            ),
        );
      case FruitKind.coconut:
        fill(const Color(0xFFFFFFFA));
        c.drawPath(
          o.transform(_scale(0.72)),
          Paint()
            ..shader = ui.Gradient.radial(
              Offset.zero,
              r,
              [const Color(0xFFF2F7F4), const Color(0xFFDDE8E4)],
            ),
        );
      case FruitKind.pineapple:
        radial(const Color(0xFFFFF09A), const Color(0xFFFFCA2E), r);
        c.drawCircle(Offset(0, r * 0.12), r * 0.22, Paint()..color = const Color(0xFFFFF6C8));
        final streak = Paint()
          ..color = const Color(0xFFF2B620).withValues(alpha: 0.6)
          ..strokeWidth = r * 0.04;
        for (var i = 0; i < 16; i++) {
          final a = i / 16 * math.pi * 2;
          c.drawLine(
            Offset(math.cos(a) * r * 0.3, r * 0.12 + math.sin(a) * r * 0.3),
            Offset(math.cos(a) * r * 1.2, r * 0.12 + math.sin(a) * r * 1.2),
            streak,
          );
        }
      case FruitKind.kiwi:
        fill(const Color(0xFF7CC23B));
        radial(const Color(0xFFB9E06A), const Color(0x00B9E06A), r * 0.9);
        c.drawOval(
          Rect.fromCenter(center: Offset.zero, width: r * 0.6, height: r * 0.45),
          Paint()..color = const Color(0xFFF4F8DA),
        );
        final seed = Paint()..color = const Color(0xFF1E1A12);
        for (var i = 0; i < 18; i++) {
          final a = i / 18 * math.pi * 2;
          c.drawOval(
            Rect.fromCenter(
              center: Offset(math.cos(a) * r * 0.45, math.sin(a) * r * 0.36),
              width: r * 0.07,
              height: r * 0.11,
            ),
            seed,
          );
        }
    }
  }

  // ------------------------------------------------------------------- bomb

  /// A round bomb with a red band, brass cap and a fizzing fuse.
  static void paintBomb(Canvas c, double r, double time, {bool still = false}) {
    // Warning glow.
    final pulse = still ? 0.5 : 0.5 + 0.5 * math.sin(time * 9);
    c.drawCircle(
      Offset.zero,
      r * (1.35 + 0.1 * pulse),
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          r * 1.45,
          [
            const Color(0xFFFF3B30).withValues(alpha: 0.0),
            const Color(0xFFFF3B30).withValues(alpha: 0.28 + 0.2 * pulse),
            const Color(0xFFFF3B30).withValues(alpha: 0.0),
          ],
          [0.55, 0.75, 1.0],
        ),
    );
    // Fuse.
    final fuse = Path()
      ..moveTo(0, -r * 0.95)
      ..cubicTo(r * 0.1, -r * 1.3, r * 0.45, -r * 1.25, r * 0.5, -r * 1.5);
    c.drawPath(
      fuse,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.12
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFC9A46B),
    );
    // Body.
    final body = Rect.fromCircle(center: Offset.zero, radius: r);
    c.drawCircle(
      Offset.zero,
      r,
      _glossFill(body, const Color(0xFF6B7387), const Color(0xFF2E3342), const Color(0xFF12141C)),
    );
    // Red band.
    c.save();
    c.clipPath(Path()..addOval(body));
    c.drawRect(
      Rect.fromLTRB(-r, r * 0.05, r, r * 0.38),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, r * 0.05),
          Offset(0, r * 0.38),
          [const Color(0xFFFF5A4E), const Color(0xFFB81E1E)],
        ),
    );
    c.restore();
    // Brass cap.
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, -r * 0.92), width: r * 0.55, height: r * 0.3),
        Radius.circular(r * 0.08),
      ),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-r * 0.3, 0),
          Offset(r * 0.3, 0),
          [const Color(0xFFF6D77A), const Color(0xFFB98A2E)],
        ),
    );
    _shine(c, r, s: 0.9);
    // Spark at the fuse tip.
    final tip = Offset(r * 0.5, -r * 1.5);
    final flick = still ? 0.7 : 0.6 + 0.4 * math.sin(time * 31).abs();
    c.drawCircle(
      tip,
      r * 0.38 * flick,
      Paint()
        ..shader = ui.Gradient.radial(
          tip,
          r * 0.38 * flick,
          [Colors.white, const Color(0xFFFFD34D), const Color(0x00FF8A00)],
          [0.0, 0.35, 1.0],
        ),
    );
    final ray = Paint()
      ..color = const Color(0xFFFFE27A)
      ..strokeWidth = math.max(1.0, r * 0.05)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 6; i++) {
      final a = i / 6 * math.pi * 2 + (still ? 0 : time * 7);
      c.drawLine(
        tip + Offset(math.cos(a), math.sin(a)) * r * 0.12,
        tip + Offset(math.cos(a), math.sin(a)) * r * 0.32 * flick,
        ray,
      );
    }
  }
}
