import 'dart:math' as math;
import 'dart:ui';

import 'levels.dart';

/// One paper lantern: held over the lake, then floating up on the wind.
class Lantern {
  Lantern(this.flight, {required this.hue, required this.seed});

  final Flight flight;

  /// Which paper colour of the chapter palette.
  final int hue;
  final int seed;

  /// Still in the player's hand.
  bool held = true;

  /// 0 (dark paper) .. 1 (fully lit).
  double light = 0;

  /// Seconds since it was let go.
  double flying = 0;

  /// 1 while visible, falls to 0 as the lantern fades away.
  double fade = 1;
  bool fading = false;

  /// Stars this lantern has lit (for the little sparkle trail).
  int lit = 0;
}

/// A target star and whether it is lit.
class SkyStar {
  SkyStar(this.spot);
  final StarSpot spot;
  bool lit = false;

  /// Seconds since it was lit.
  double litAge = 0;
}

enum SkyEventType { light, release, star, allLit, solved }

class SkyEvent {
  const SkyEvent(this.type, {this.index = 0});
  final SkyEventType type;

  /// For [SkyEventType.star]: how many stars are lit now (1 for the first).
  final int index;
}

/// The whole game as plain data. The widget feeds it time and touches and
/// draws what it holds. Nothing here can be lost: lanterns never run out.
class SkyEngine {
  SkyEngine(this.level) : stars = [for (final s in level.stars) SkyStar(s)];

  final SkyLevel level;
  final List<SkyStar> stars;
  final List<Lantern> lanterns = [];
  final List<SkyEvent> events = [];

  Size size = Size.zero;
  double time = 0;
  int released = 0;
  int _hue = 0;

  /// Seconds since the last star was lit (null until then).
  double? allLitAge;
  bool solved = false;

  /// Seconds the constellation takes to draw before the level is finished.
  static const double revealTime = 2.2;

  /// Lanterns allowed in the air at once; older ones fade sooner.
  static const int maxAloft = 14;

  double get unit => SkyTuning.unitOf(size);
  double get catchRadius => SkyTuning.catchRadius * unit;
  int get litCount => stars.where((s) => s.lit).length;
  bool get allLit => allLitAge != null;

  Offset toPx(double x, double y) => Offset(x * size.width, y * size.height);
  Offset starPx(SkyStar s) {
    final p = s.spot.at(time);
    return toPx(p.dx, p.dy);
  }

  Offset lanternPx(Lantern l) => toPx(l.flight.x, l.flight.y);

  /// Touches on the lake start a lantern. Returns null above the lake.
  bool canGrab(Offset p) =>
      !size.isEmpty &&
      !allLit &&
      p.dy >= (SkyTuning.launchTop - 0.06) * size.height;

  Lantern? grab(Offset p) {
    if (!canGrab(p)) return null;
    final (x, y) = _clampHold(p);
    final l = Lantern(
      Flight(x, y),
      hue: _hue++,
      seed: released * 31 + lanterns.length,
    );
    lanterns.add(l);
    events.add(const SkyEvent(SkyEventType.light));
    return l;
  }

  void drag(Lantern l, Offset p) {
    if (!l.held) return;
    final (x, y) = _clampHold(p);
    l.flight
      ..x = x
      ..y = y;
  }

  /// Let go. [velocity] is the finger's speed in pixels per second.
  void release(Lantern l, Offset velocity) {
    if (!l.held) return;
    l.held = false;
    l.flight
      ..vx = (velocity.dx / size.width).clamp(
        -SkyTuning.maxFlickX,
        SkyTuning.maxFlickX,
      )
      ..vy = (velocity.dy / size.height).clamp(-SkyTuning.maxFlickUp, 0.0);
    released++;
    events.add(const SkyEvent(SkyEventType.release));
  }

  (double, double) _clampHold(Offset p) => (
    (p.dx / size.width).clamp(0.05, 0.95),
    (p.dy / size.height).clamp(SkyTuning.launchTop, SkyTuning.launchBottom),
  );

  // ------------------------------------------------------------------ time

  void update(double dt) {
    if (size.isEmpty) return;
    dt = dt.clamp(0.0, 1 / 30);
    time += dt;

    for (final l in lanterns) {
      if (l.held) {
        l.light = math.min(1, l.light + dt / 0.35);
        continue;
      }
      l.light = math.min(1, l.light + dt / 0.2);
      l.flying += dt;
      l.flight.step(level, time, dt);
      if (!allLit) _catchStars(l);
      final f = l.flight;
      if (f.y < 0.03 || f.x < -0.06 || f.x > 1.06) l.fading = true;
      if (l.fading) l.fade -= dt / 1.2;
    }

    // Too many in the air: let the oldest drift off into the dark.
    var aloft = lanterns.where((l) => !l.held && !l.fading).length;
    for (final l in lanterns) {
      if (aloft <= maxAloft) break;
      if (!l.held && !l.fading) {
        l.fading = true;
        aloft--;
      }
    }
    lanterns.removeWhere((l) => l.fade <= 0);

    for (final s in stars) {
      if (s.lit) s.litAge += dt;
    }

    if (allLitAge != null) {
      allLitAge = allLitAge! + dt;
      if (!solved && allLitAge! >= revealTime) {
        solved = true;
        events.add(const SkyEvent(SkyEventType.solved));
      }
    }
  }

  void _catchStars(Lantern l) {
    final p = lanternPx(l);
    final r2 = catchRadius * catchRadius;
    for (final s in stars) {
      if (s.lit) continue;
      final d = p - starPx(s);
      if (d.dx * d.dx + d.dy * d.dy > r2) continue;
      s.lit = true;
      l.lit++;
      final n = litCount;
      events.add(SkyEvent(SkyEventType.star, index: n));
      if (n == stars.length) {
        allLitAge = 0;
        events.add(const SkyEvent(SkyEventType.allLit));
      }
    }
  }

  /// Where to let a lantern go (no flick) so it reaches [star] soonest, as a
  /// pixel point on the lake, or null if no plain release gets there now.
  /// Used by tests and could drive a hint.
  Offset? aimFor(SkyStar star, {double y = SkyTuning.launchY}) {
    Offset? best;
    var bestT = double.infinity;
    for (var x0 = 0.05; x0 <= 0.951; x0 += 0.01) {
      final f = Flight(x0, y);
      var t = 0.0;
      while (f.y > 0.02 && t < 12) {
        f.step(level, time + t, 1 / 60);
        t += 1 / 60;
        final sp = star.spot.at(time + t);
        final d = toPx(f.x, f.y) - toPx(sp.dx, sp.dy);
        if (d.distance < catchRadius * 0.6) {
          if (t < bestT) {
            bestT = t;
            best = toPx(x0, y);
          }
          break;
        }
      }
    }
    return best;
  }
}
