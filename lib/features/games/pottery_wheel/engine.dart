import 'dart:math' as math;
import 'dart:ui';

import 'levels.dart';

/// What a finger is holding.
enum GrabKind { wall, rim }

class Grab {
  Grab._(this.kind, this.side, this.startWorld, this.startValue);

  final GrabKind kind;

  /// -1 left wall, +1 right wall (for drawing the fingertip).
  final int side;
  final Offset startWorld;

  /// Radius (wall) or height (rim) when the finger came down.
  final double startValue;

  /// Where the finger is now, in world units (x from the centre, y up).
  Offset world = Offset.zero;
}

enum ClayEventType { touch, crossedPass, droppedBelowPass }

/// The clay on the wheel: a profile of radii from foot to rim that fingers
/// pull in and out while the total amount of clay stays the same.
class ClayEngine {
  ClayEngine(this.level)
    : radii = [
        for (var i = 0; i < ClayTuning.samples; i++)
          ClayTuning.startRadius(i / (ClayTuning.samples - 1)),
      ];

  final PotLevel level;
  final List<double> radii;
  double height = ClayTuning.startHeight;
  final List<Grab> grabs = [];
  final List<ClayEventType> events = [];

  Size size = Size.zero;
  double time = 0;

  /// Wheel angle in radians.
  double spin = 0;

  /// Shaping is over (glazing or firing).
  bool locked = false;

  double _match = 0;
  bool _passing = false;
  double get match => _match;
  bool get passing => _passing;

  /// How hard the clay is being worked right now (0..1), for sound.
  double effort = 0;

  // ------------------------------------------------------------ geometry

  double get scale => math.min(size.width * 0.82 / 0.96, size.height * 0.5);
  double get centerX => size.width / 2;
  double get baseY => size.height * 0.72;

  Offset toWorld(Offset p) =>
      Offset((p.dx - centerX) / scale, (baseY - p.dy) / scale);

  Offset toPx(double x, double y) =>
      Offset(centerX + x * scale, baseY - y * scale);

  /// Radius at world height [y] (0 outside the pot).
  double radiusAt(double y) {
    if (y < 0 || y > height) return 0;
    final x = y / height * (radii.length - 1);
    final i = math.min(radii.length - 2, x.floor());
    final t = x - i;
    return radii[i] + (radii[i + 1] - radii[i]) * t;
  }

  double get volume {
    var v = 0.0;
    final n = radii.length;
    final dh = height / (n - 1);
    for (var i = 0; i < n; i++) {
      v += math.pi * radii[i] * radii[i] * dh * (i == 0 || i == n - 1 ? 0.5 : 1);
    }
    return v;
  }

  // ------------------------------------------------------------- touches

  /// Put a finger on the clay. Anywhere in the pot area works: the wall at
  /// that height (or the rim, near the top) follows the finger from there.
  Grab? grab(Offset px) {
    if (locked || size.isEmpty) return null;
    final w = toWorld(px);
    if (w.dy < -0.08 || w.dy > height + 0.25 || w.dx.abs() > 0.75) return null;
    final Grab g;
    if (w.dy >= height - ClayTuning.rimBand) {
      g = Grab._(GrabKind.rim, w.dx < 0 ? -1 : 1, w, height);
    } else {
      final y = w.dy.clamp(0.0, height);
      g = Grab._(GrabKind.wall, w.dx < 0 ? -1 : 1, Offset(w.dx, y), radiusAt(y));
    }
    g.world = w;
    grabs.add(g);
    events.add(ClayEventType.touch);
    return g;
  }

  void drag(Grab g, Offset px) {
    if (!grabs.contains(g)) return;
    g.world = toWorld(px);
  }

  void release(Grab g) => grabs.remove(g);

  /// Where the clay under a wall grab is (world), for drawing the fingertip.
  Offset grabPoint(Grab g) {
    if (g.kind == GrabKind.rim) return Offset(0, height);
    final u = _grabU(g);
    final y = u * height;
    return Offset(g.side * radiusAt(y), y);
  }

  double _grabU(Grab g) {
    // The grab slides up and down with the finger, measured as a fraction
    // of the pot so it stays on the same part of the clay as it grows.
    final dy = g.world.dy - g.startWorld.dy;
    final u0 = g.startWorld.dy / math.max(0.01, height);
    return (u0 + dy / math.max(0.2, height)).clamp(0.0, 1.0);
  }

  // ---------------------------------------------------------------- time

  void update(double dt) {
    if (size.isEmpty) return;
    dt = dt.clamp(0.0, 1 / 30);
    time += dt;
    spin += dt * 2 * math.pi * 0.85;

    var work = 0.0;
    if (!locked) {
      final k = 1 - math.exp(-dt / ClayTuning.followTau);
      final n = radii.length;
      for (final g in grabs) {
        if (g.kind == GrabKind.rim) {
          final target = (g.startValue + (g.world.dy - g.startWorld.dy))
              .clamp(ClayTuning.minHeight, ClayTuning.maxHeight);
          final old = height;
          height += (target - height) * k;
          // Same clay, new height: everything gets thinner or thicker.
          final f = math.sqrt(old / height);
          for (var i = 0; i < n; i++) {
            radii[i] = (radii[i] * f).clamp(ClayTuning.minRadius, ClayTuning.maxRadius);
          }
          work += (target - height).abs() * 8;
        } else {
          final target = (g.startValue + (g.world.dx.abs() - g.startWorld.dx.abs()))
              .clamp(ClayTuning.minRadius, ClayTuning.maxRadius);
          final u0 = _grabU(g);
          // Move the wall by the gap between finger and clay, so a still
          // finger never changes anything and nearby detail is kept.
          final gap = target - radiusAt(u0 * height);
          final sigma = ClayTuning.touchWidth / math.max(height, 0.2);
          for (var i = 0; i < n; i++) {
            final d = (i / (n - 1) - u0) / sigma;
            final w = math.exp(-0.5 * d * d);
            if (w < 0.01) continue;
            final before = radii[i];
            radii[i] = (radii[i] + gap * w * k)
                .clamp(ClayTuning.minRadius, ClayTuning.maxRadius);
            work += (radii[i] - before).abs() * 30;
          }
        }
      }
      if (work > 0.002) {
        // Only clay that is actually moving gets smoothed.
        _smooth(dt);
        _keepVolume();
      }
    }
    effort = effort + ((work / math.max(dt, 1e-3) * 0.02).clamp(0.0, 1.0) - effort) * 0.2;

    _match = matchScore();
    final nowPassing = _match >= level.pass;
    if (nowPassing != _passing) {
      _passing = nowPassing;
      events.add(nowPassing ? ClayEventType.crossedPass : ClayEventType.droppedBelowPass);
    }
  }

  void _smooth(double dt) {
    final a = (ClayTuning.smoothing * dt).clamp(0.0, 0.5);
    final copy = List<double>.of(radii);
    for (var i = 1; i < radii.length - 1; i++) {
      radii[i] = copy[i] + a * ((copy[i - 1] + copy[i + 1]) / 2 - copy[i]);
    }
  }

  /// Squeezing pushes clay up; widening pulls it down.
  void _keepVolume() {
    final v = volume;
    if (v <= 0) return;
    var h = height * ClayTuning.volume / v;
    final clamped = h.clamp(ClayTuning.minHeight, ClayTuning.maxHeight);
    height = clamped;
    if (h != clamped) {
      // Out of height to give: change the thickness instead.
      final f = math.sqrt(ClayTuning.volume / volume);
      for (var i = 0; i < radii.length; i++) {
        radii[i] = (radii[i] * f).clamp(ClayTuning.minRadius, ClayTuning.maxRadius);
      }
    }
  }

  /// How closely the pot's outline covers the target's (0..1).
  double matchScore() =>
      outlineMatch(radii, height, level.target.radii, level.target.height);
}
