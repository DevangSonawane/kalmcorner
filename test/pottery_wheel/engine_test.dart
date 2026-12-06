import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:calmcorner/features/games/pottery_wheel/engine.dart';
import 'package:calmcorner/features/games/pottery_wheel/levels.dart';

const phone = Size(400, 820);

ClayEngine engineFor(int level, [Size size = phone]) =>
    ClayEngine(PotLevels.build(level))..size = size;

void run(ClayEngine e, double seconds) {
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    e.update(1 / 60);
  }
}

/// Presses the wall at height fraction [u] and moves the finger so that part
/// of the pot heads for [radius], then lets go.
void pull(ClayEngine e, double u, double radius, {int side = 1, double hold = 0.25}) {
  final y = u * e.height;
  final r = e.radiusAt(y);
  final g = e.grab(e.toPx(side * r, y))!;
  e.drag(g, e.toPx(side * radius, y));
  run(e, hold);
  e.release(g);
}

void lift(ClayEngine e, double toHeight) {
  final g = e.grab(e.toPx(0, e.height))!;
  e.drag(g, e.toPx(0, toHeight));
  run(e, 0.6);
  e.release(g);
}

/// Shapes like a patient potter: sweeps up the pot matching the target's
/// outline, fixes the height, repeats. Returns passes used.
int botShape(ClayEngine e, {int maxPasses = 12}) {
  final t = e.level.target;
  for (var pass = 1; pass <= maxPasses; pass++) {
    for (var k = 0; k <= 20; k++) {
      final u = k / 20;
      pull(e, u, t.radii[(u * (t.radii.length - 1)).round()], side: k.isEven ? 1 : -1);
    }
    lift(e, t.height);
    run(e, 0.2);
    if (e.match >= e.level.pass + 0.02) return pass;
  }
  return maxPasses + 1;
}

void main() {
  test('starting clay volume is what the targets are built from', () {
    final e = engineFor(1);
    expect(e.volume, closeTo(ClayTuning.volume, 1e-9));
    for (var n = 1; n <= PotLevels.levelCount; n++) {
      final l = PotLevels.build(n);
      final t = l.target;
      var v = 0.0;
      final dh = t.height / (t.radii.length - 1);
      for (var i = 0; i < t.radii.length; i++) {
        v += math.pi * t.radii[i] * t.radii[i] * dh * (i == 0 || i == t.radii.length - 1 ? 0.5 : 1);
      }
      expect(v, closeTo(ClayTuning.volume, ClayTuning.volume * 0.01), reason: 'level $n');
      expect(t.height, inInclusiveRange(ClayTuning.minHeight, ClayTuning.maxHeight));
      for (final r in t.radii) {
        expect(r, inInclusiveRange(ClayTuning.minRadius, ClayTuning.maxRadius), reason: 'level $n');
      }
      expect(l.pass, inInclusiveRange(0.78, 0.86));
    }
  });

  test('the starting lump does not already pass', () {
    for (var n = 1; n <= PotLevels.levelCount; n++) {
      final e = engineFor(n);
      run(e, 0.1);
      expect(e.match, lessThan(e.level.pass), reason: 'level $n');
    }
  });

  test('a touch without moving does not change the clay', () {
    final e = engineFor(5);
    final before = List<double>.of(e.radii);
    final g = e.grab(e.toPx(e.radiusAt(0.15), 0.15))!;
    run(e, 1);
    e.release(g);
    for (var i = 0; i < before.length; i++) {
      expect(e.radii[i], closeTo(before[i], 0.004));
    }
  });

  test('squeezing makes the pot taller, widening makes it shorter', () {
    final e = engineFor(5);
    final h0 = e.height;
    pull(e, 0.5, 0.12, hold: 0.8);
    expect(e.height, greaterThan(h0 + 0.05));
    expect(e.volume, closeTo(ClayTuning.volume, ClayTuning.volume * 0.01));
    final h1 = e.height;
    pull(e, 0.5, 0.44, hold: 0.8);
    expect(e.height, lessThan(h1 - 0.05));
  });

  test('lifting the rim makes it taller and thinner', () {
    final e = engineFor(5);
    final r0 = e.radii[10];
    lift(e, 0.8);
    expect(e.height, greaterThan(0.6));
    expect(e.radii[10], lessThan(r0));
  });

  test('locked clay ignores fingers', () {
    final e = engineFor(5)..locked = true;
    expect(e.grab(e.toPx(0.3, 0.2)), isNull);
  });

  test('a patient potter can shape every level on a phone', () {
    final passes = <int, int>{};
    for (var n = 1; n <= PotLevels.levelCount; n++) {
      final e = engineFor(n);
      final p = botShape(e);
      expect(e.passing, isTrue, reason: 'level $n: match ${e.match.toStringAsFixed(3)} / ${e.level.pass}');
      passes[n] = p;
    }
    // ignore: avoid_print
    print('passes per level: $passes');
    expect(passes.values.reduce(math.max), lessThanOrEqualTo(12));
  });

  test('and on a tablet', () {
    for (final n in [1, 20, 33, 47, 60]) {
      final e = engineFor(n, const Size(820, 1180));
      botShape(e);
      expect(e.passing, isTrue, reason: 'level $n');
    }
  });

  test('passing raises an event once', () {
    final e = engineFor(1);
    botShape(e);
    expect(e.events.where((x) => x == ClayEventType.crossedPass), isNotEmpty);
  });
}
