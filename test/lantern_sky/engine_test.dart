import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:calmcorner/features/games/lantern_sky/engine.dart';
import 'package:calmcorner/features/games/lantern_sky/levels.dart';

const phone = Size(400, 820);

SkyEngine engineFor(int level, [Size size = phone]) =>
    SkyEngine(SkyLevels.build(level))..size = size;

void run(SkyEngine e, double seconds) {
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    e.update(1 / 60);
  }
}

/// Plays like a patient person: aims at the next unlit star, lets a lantern
/// go, waits a little, repeats. Returns game seconds taken.
double botPlay(SkyEngine e, {double limit = 240}) {
  var wait = 0.0;
  while (!e.solved && e.time < limit) {
    if (wait <= 0 && !e.allLit) {
      final targets = e.stars.where((s) => !s.lit).toList();
      for (final s in targets) {
        final at = e.aimFor(s);
        if (at == null) continue;
        final l = e.grab(at)!;
        e.release(l, Offset.zero);
        break;
      }
      wait = 1.2;
    }
    e.update(1 / 60);
    wait -= 1 / 60;
  }
  return e.time;
}

void main() {
  test('every level builds with the right number of reachable stars', () {
    for (var n = 1; n <= SkyLevels.levelCount; n++) {
      final l = SkyLevels.build(n);
      expect(l.stars.length, inInclusiveRange(2, 9), reason: 'level $n');
      expect(l.order.toSet().length, l.stars.length, reason: 'level $n');
      for (final s in l.stars) {
        expect(s.y, inInclusiveRange(SkyTuning.starTop - 0.04, SkyTuning.starBottom + 0.04));
        expect(s.x, inInclusiveRange(0.05, 0.95));
      }
    }
    // Same number, same level.
    expect(SkyLevels.build(17).stars.first.x, SkyLevels.build(17).stars.first.x);
  });

  test('difficulty climbs: calm first, then wind, then gusts and drifting stars', () {
    expect(SkyLevels.build(1).calm, isTrue);
    expect(SkyLevels.build(1).stars.length, 2);
    expect(SkyLevels.build(8).calm, isFalse);
    final festival = SkyLevels.build(30);
    expect(festival.wind.first.speed.sign, isNot(festival.wind.last.speed.sign));
    expect(SkyLevels.build(40).gust, greaterThan(0));
    expect(SkyLevels.build(40).stars.where((s) => s.moves), isNotEmpty);
    expect(SkyLevels.build(60).stars.length, 9);
  });

  test('a lantern held over the lake stays put and lights up', () {
    final e = engineFor(1);
    final l = e.grab(const Offset(200, 700))!;
    run(e, 1);
    expect(l.held, isTrue);
    expect(l.light, 1);
    expect(e.lanternPx(l).dx, closeTo(200, 0.01));
    expect(e.events.map((e) => e.type), contains(SkyEventType.light));
  });

  test('touches high in the sky do not make lanterns', () {
    final e = engineFor(1);
    expect(e.grab(const Offset(200, 200)), isNull);
    expect(e.lanterns, isEmpty);
  });

  test('in still air a lantern rises straight up', () {
    final e = engineFor(1);
    final l = e.grab(const Offset(120, 700))!;
    e.release(l, Offset.zero);
    run(e, 3);
    expect(e.lanternPx(l).dx, closeTo(120, 0.5));
    expect(e.lanternPx(l).dy, lessThan(500));
  });

  test('wind carries a lantern sideways', () {
    final e = engineFor(8);
    final wind = e.level.windAt(0.5, 0);
    final l = e.grab(const Offset(200, 700))!;
    e.release(l, Offset.zero);
    run(e, 3);
    expect((e.lanternPx(l).dx - 200).sign, wind.sign);
  });

  test('a flick pushes a lantern', () {
    final e = engineFor(1);
    final a = e.grab(const Offset(200, 700))!;
    e.release(a, const Offset(600, -300));
    run(e, 1);
    expect(e.lanternPx(a).dx, greaterThan(230));
  });

  test('lighting every star draws the constellation, then solves', () {
    final e = engineFor(1);
    for (final s in e.stars) {
      final at = e.aimFor(s)!;
      e.release(e.grab(at)!, Offset.zero);
    }
    run(e, 10);
    expect(e.litCount, e.stars.length);
    final types = e.events.map((x) => x.type).toList();
    expect(types.where((t) => t == SkyEventType.star).length, e.stars.length);
    expect(types, contains(SkyEventType.allLit));
    expect(types.last, SkyEventType.solved);
    expect(e.solved, isTrue);
    // No new lanterns once the sky is finished.
    expect(e.grab(const Offset(200, 700)), isNull);
  });

  test('lanterns that leave the sky fade away and old ones make room', () {
    final e = engineFor(1);
    for (var i = 0; i < SkyEngine.maxAloft + 6; i++) {
      // Far from the stars of level 1 is not guaranteed, so just count.
      e.release(e.grab(Offset(30.0 + i * 18, 760))!, Offset.zero);
    }
    run(e, 0.1);
    expect(
      e.lanterns.where((l) => !l.fading).length,
      lessThanOrEqualTo(SkyEngine.maxAloft),
    );
    run(e, 20);
    expect(e.lanterns, isEmpty);
  });

  test('a patient player finishes every level on a phone', () {
    final times = <int, double>{};
    for (var n = 1; n <= SkyLevels.levelCount; n++) {
      final e = engineFor(n);
      final t = botPlay(e);
      expect(e.solved, isTrue, reason: 'level $n not solved by the bot');
      times[n] = t;
    }
    // Later levels take longer than the first ones, but none drags on.
    expect(times[1]!, lessThan(20));
    expect(times.values.reduce((a, b) => a > b ? a : b), lessThan(240));
  });

  test('a patient player finishes levels on a tablet too', () {
    for (final n in [1, 14, 30, 42, 55, 60]) {
      final e = engineFor(n, const Size(820, 1180));
      botPlay(e);
      expect(e.solved, isTrue, reason: 'level $n on tablet');
    }
  });
}
