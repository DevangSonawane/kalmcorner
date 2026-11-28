import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:calmcorner/features/games/orchard_slice/engine.dart';
import 'package:calmcorner/features/games/orchard_slice/fruit.dart';
import 'package:calmcorner/features/games/orchard_slice/levels.dart';

const board = Size(400, 720);
const dt = 1 / 60;

SliceEngine engineFor(int level) => SliceEngine(SliceLevels.build(level))..size = board;

Thrown fruitAt(SliceEngine e, Offset p, {FruitKind? kind = FruitKind.orange}) {
  final t = Thrown(kind: kind, pos: p, vel: Offset.zero, r: e.unit, spin: 0);
  e.thrown.add(t);
  return t;
}

double segDist(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final l2 = ab.dx * ab.dx + ab.dy * ab.dy;
  var t = ((p - a).dx * ab.dx + (p - a).dy * ab.dy) / l2;
  t = t.clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}

bool hitsBomb(SliceEngine e, Offset a, Offset b) => e.thrown.any(
  (t) => t.isBomb && segDist(t.pos, a, b) < t.r * 1.3,
);

/// A perfect player: never touches a bomb, slices fruit before it falls and
/// lines up combos on combo levels.
void botStep(SliceEngine e) {
  final h = e.size.height;
  final fruits = e.thrown.where((t) => !t.isBomb && t.pos.dy < h - t.r).toList();
  if (fruits.isEmpty) return;

  if (e.level.goal == SliceGoal.combos && fruits.length >= 3) {
    (Offset, Offset)? best;
    var bestN = 2;
    for (final a in fruits) {
      for (final b in fruits) {
        if (identical(a, b)) continue;
        final d = b.pos - a.pos;
        if (d.distance < 1) continue;
        final dir = d / d.distance;
        final p0 = a.pos - dir * a.r * 1.5;
        final p1 = b.pos + dir * b.r * 1.5;
        final n = fruits.where((f) => segDist(f.pos, p0, p1) < f.r * 0.85).length;
        if (n > bestN && !hitsBomb(e, p0, p1)) {
          bestN = n;
          best = (p0, p1);
        }
      }
    }
    if (best != null) {
      e.startSwipe();
      e.slice(best.$1, best.$2);
      e.endSwipe();
      return;
    }
  }

  for (final f in fruits) {
    final waitForCombo = e.level.goal == SliceGoal.combos;
    final falling = f.vel.dy > 0;
    final low = f.pos.dy > h * 0.6;
    if (waitForCombo ? !(falling && low) : !(falling || f.vel.dy > -e.gravity * 0.25)) {
      continue;
    }
    for (final dir in const [Offset(1, 0), Offset(0, 1), Offset(0.7, 0.7), Offset(0.7, -0.7)]) {
      final a = f.pos - dir * f.r * 0.6;
      final b = f.pos + dir * f.r * 0.6;
      if (hitsBomb(e, a, b)) continue;
      // Only take a swipe that cuts this fruit alone, so a stray cut never
      // clips a bomb.
      e.startSwipe();
      e.slice(a, b);
      e.endSwipe();
      break;
    }
  }
}

void main() {
  test('levels are deterministic and get harder', () {
    final first = SliceLevels.build(1);
    final last = SliceLevels.build(60);
    expect(first.bombChance, 0);
    expect(first.kinds.length, 3);
    expect(last.kinds.length, 10);
    expect(last.speed, greaterThan(first.speed));
    expect(last.waveGap, lessThan(first.waveGap));
    expect(last.maxWave, greaterThan(first.maxWave));
    expect(SliceLevels.build(30).target, SliceLevels.build(30).target);
    expect(
      [for (var l = 1; l <= 60; l++) SliceLevels.build(l).lives].contains(1),
      isTrue,
      reason: 'the last chapter has one-life levels',
    );
  });

  test('a swipe through a fruit cuts it into two halves', () {
    final e = engineFor(1);
    fruitAt(e, const Offset(200, 300));
    e.startSwipe();
    e.slice(const Offset(100, 300), const Offset(300, 300));
    e.endSwipe();
    expect(e.sliced, 1);
    expect(e.score, 1);
    expect(e.thrown, isEmpty);
    expect(e.halves.length, 2);
    expect(e.drops, isNotEmpty);
    expect(e.splats.length, 1);
  });

  test('a swipe that misses does nothing', () {
    final e = engineFor(1);
    fruitAt(e, const Offset(200, 300));
    e.slice(const Offset(100, 100), const Offset(300, 100));
    expect(e.sliced, 0);
    expect(e.thrown.length, 1);
  });

  test('three fruits in one swipe is a combo with bonus points', () {
    final e = engineFor(8);
    for (final x in [120.0, 200.0, 280.0]) {
      fruitAt(e, Offset(x, 300));
    }
    e.startSwipe();
    e.slice(const Offset(60, 300), const Offset(340, 300));
    e.endSwipe();
    expect(e.combos, 1);
    expect(e.bestCombo, 3);
    expect(e.score, 6);
  });

  test('slicing a bomb fails the level', () {
    final e = engineFor(10);
    fruitAt(e, const Offset(200, 300), kind: null);
    e.slice(const Offset(100, 300), const Offset(300, 300));
    expect(e.failed, FailReason.bomb);
    expect(e.over, isTrue);
    // Nothing can be sliced afterwards.
    fruitAt(e, const Offset(200, 400));
    e.slice(const Offset(100, 400), const Offset(300, 400));
    expect(e.sliced, 0);
  });

  test('letting every fruit fall loses all lives', () {
    final e = engineFor(1);
    for (var i = 0; i < 60 * 60 && !e.over; i++) {
      e.update(dt);
    }
    expect(e.failed, FailReason.dropped);
    expect(e.lives, 0);
  });

  test('bombs falling off the board cost nothing', () {
    final e = engineFor(10);
    e.update(dt);
    final b = fruitAt(e, const Offset(200, 600), kind: null)..vel = const Offset(0, 400);
    for (var i = 0; i < 60; i++) {
      e.update(dt);
    }
    expect(e.thrown.contains(b), isFalse);
    expect(e.lives, e.level.lives);
  });

  test('every level can be won by careful slicing', () {
    final times = <int, double>{};
    for (var level = 1; level <= SliceLevels.levelCount; level++) {
      final e = engineFor(level);
      var steps = 0;
      while (!e.over && steps < 60 * 900) {
        e.update(dt);
        botStep(e);
        steps++;
      }
      expect(e.failed, isNull, reason: 'level $level failed: ${e.failed}');
      expect(e.solved, isTrue, reason: 'level $level never finished');
      times[level] = e.time;
    }
    // Levels should take a sensible time: not instant, not endless.
    for (final MapEntry(:key, :value) in times.entries) {
      expect(value, inInclusiveRange(10, 240), reason: 'level $key took ${value.toStringAsFixed(1)} s');
    }
    // ignore: avoid_print
    print(times.map((k, v) => MapEntry(k, v.round())));
  });

  test('bombs show up from level 5', () {
    for (final level in [5, 20, 45]) {
      final e = engineFor(level)..lives = 1000;
      for (var i = 0; i < 60 * 60; i++) {
        e.update(dt);
      }
      expect(e.bombsThrown, greaterThan(0), reason: 'level $level');
    }
  });
}
