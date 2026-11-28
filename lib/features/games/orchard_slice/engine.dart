import 'dart:math' as math;
import 'dart:ui';

import 'fruit.dart';
import 'levels.dart';

/// A fruit or bomb flying through the air. [kind] is null for a bomb.
class Thrown {
  Thrown({
    required this.kind,
    required this.pos,
    required this.vel,
    required this.r,
    required this.spin,
    this.rot = 0,
  });

  final FruitKind? kind;
  Offset pos;
  Offset vel;
  final double r;
  final double spin;
  double rot;
  bool gone = false;

  bool get isBomb => kind == null;
}

/// One half of a sliced fruit.
class Half {
  Half({
    required this.kind,
    required this.pos,
    required this.vel,
    required this.r,
    required this.rot,
    required this.spin,
    required this.cut,
    required this.side,
  });

  final FruitKind kind;
  Offset pos;
  Offset vel;
  final double r;
  double rot;
  final double spin;

  /// Direction of the cut in the fruit's own frame.
  final double cut;
  final int side;
}

/// A drop of juice (or a spark, for bombs).
class Drop {
  Drop({
    required this.pos,
    required this.vel,
    required this.color,
    required this.size,
    required this.life,
  }) : maxLife = life;

  Offset pos;
  Offset vel;
  final Color color;
  final double size;
  double life;
  final double maxLife;
}

/// A juice stain on the board that slowly fades.
class Splat {
  Splat({
    required this.pos,
    required this.color,
    required this.r,
    required this.seed,
  });

  final Offset pos;
  final Color color;
  final double r;
  final int seed;
  double life = Splat.lifetime;

  static const double lifetime = 2.6;
}

/// A bright streak where the blade cut through a fruit.
class Slash {
  Slash(this.a, this.b);
  final Offset a;
  final Offset b;
  double life = 0.18;
}

/// Floating text such as "4 fruit combo".
class Popup {
  Popup(this.pos, this.text, this.big);
  final Offset pos;
  final String text;
  final bool big;
  double life = 1.1;
}

/// A red cross where a fruit was dropped.
class MissMark {
  MissMark(this.x);
  final double x;
  double life = 1.2;
}

enum SliceEventType { throwWave, slice, combo, miss, bomb, solved, failed }

class SliceEvent {
  const SliceEvent(this.type, {this.count = 0, this.kind});
  final SliceEventType type;
  final int count;
  final FruitKind? kind;
}

enum FailReason { bomb, dropped }

/// The whole game as plain data: throws, flight, cuts, scoring, goal.
/// The widget feeds it time and blade movement and draws what it holds.
class SliceEngine {
  SliceEngine(this.level, {int? seed})
    : _rnd = math.Random(seed ?? level.number * 7919),
      lives = level.lives;

  final SliceLevel level;
  final math.Random _rnd;

  Size size = Size.zero;

  /// Seconds before the first wave, while the goal is shown.
  static const double introTime = 1.6;

  /// Base fruit radius for this board.
  double get unit => math.min(size.width, size.height * 0.62) * 0.085;

  /// Downward acceleration in pixels per second squared.
  double get gravity => size.height * 1.15 * level.speed * level.speed;

  final List<Thrown> thrown = [];
  final List<Half> halves = [];
  final List<Drop> drops = [];
  final List<Splat> splats = [];
  final List<Slash> slashes = [];
  final List<Popup> popups = [];
  final List<MissMark> misses = [];
  final List<SliceEvent> events = [];

  double time = 0;
  int score = 0;
  int sliced = 0;
  int combos = 0;
  int bestCombo = 0;
  int lives;
  int bombsThrown = 0;
  bool solved = false;
  FailReason? failed;

  /// Where the bomb went off, for the flash.
  Offset? blast;
  double blastAge = 0;

  double _nextWave = introTime;
  int _wavesThrown = 0;
  final List<(double, Thrown)> _queued = [];

  bool _swiping = false;
  int _swipeHits = 0;
  double _lastHit = 0;
  Offset _lastHitPos = Offset.zero;

  bool get over => solved || failed != null;

  int get progress => switch (level.goal) {
    SliceGoal.fruits => sliced,
    SliceGoal.score => score,
    SliceGoal.combos => combos,
  };

  // ------------------------------------------------------------------ time

  void update(double dt) {
    if (size.isEmpty) return;
    dt = dt.clamp(0.0, 1 / 30);
    time += dt;
    if (blast != null) blastAge += dt;

    if (!over && time >= _nextWave) _throwWave();
    for (var i = _queued.length - 1; i >= 0; i--) {
      if (time >= _queued[i].$1) {
        if (!over) thrown.add(_queued[i].$2);
        _queued.removeAt(i);
      }
    }

    final g = gravity;
    final floor = size.height;
    for (final t in thrown) {
      t.vel = t.vel.translate(0, g * dt);
      t.pos += t.vel * dt;
      t.rot += t.spin * dt;
      if (!t.gone && t.vel.dy > 0 && t.pos.dy - t.r > floor) {
        t.gone = true;
        if (!t.isBomb && !over) _drop(t);
      }
    }
    thrown.removeWhere((t) => t.gone);

    for (final h in halves) {
      h.vel = h.vel.translate(0, g * dt);
      h.pos += h.vel * dt;
      h.rot += h.spin * dt;
    }
    halves.removeWhere((h) => h.pos.dy - h.r * 2 > floor);

    for (final d in drops) {
      d.vel = d.vel.translate(0, g * 0.8 * dt);
      d.pos += d.vel * dt;
      d.life -= dt;
    }
    drops.removeWhere((d) => d.life <= 0);
    for (final s in splats) {
      s.life -= dt;
    }
    splats.removeWhere((s) => s.life <= 0);
    for (final s in slashes) {
      s.life -= dt;
    }
    slashes.removeWhere((s) => s.life <= 0);
    for (final p in popups) {
      p.life -= dt;
    }
    popups.removeWhere((p) => p.life <= 0);
    for (final m in misses) {
      m.life -= dt;
    }
    misses.removeWhere((m) => m.life <= 0);

    if (_swipeHits > 0 && time - _lastHit > 0.32) _finishCombo();
  }

  void _drop(Thrown t) {
    lives--;
    misses.add(MissMark(t.pos.dx.clamp(unit, size.width - unit)));
    events.add(SliceEvent(SliceEventType.miss, kind: t.kind));
    if (lives <= 0) _fail(FailReason.dropped);
  }

  void _fail(FailReason why) {
    if (over) return;
    failed = why;
    _queued.clear();
    events.add(const SliceEvent(SliceEventType.failed));
  }

  // --------------------------------------------------------------- throwing

  void _throwWave() {
    final l = level;
    final n = l.minWave + _rnd.nextInt(l.maxWave - l.minWave + 1);
    final cluster = n >= 3 && _rnd.nextDouble() < l.clusterChance;
    final side = l.sideThrows && !cluster && _rnd.nextDouble() < 0.3;
    final fromLeft = _rnd.nextBool();

    // Shared aim for a cluster so the fruits fly as one bunch.
    final cx = size.width * (0.3 + _rnd.nextDouble() * 0.4);
    final apex = 0.5 + _rnd.nextDouble() * 0.28;
    var bombsThisWave = 0;

    for (var i = 0; i < n; i++) {
      final canBomb =
          _wavesThrown > 0 &&
          bombsThisWave == 0 &&
          !(cluster && l.goal == SliceGoal.combos);
      final bomb = canBomb && _rnd.nextDouble() < l.bombChance;
      if (bomb) {
        bombsThisWave++;
        bombsThrown++;
      }
      final kind = bomb ? null : l.kinds[_rnd.nextInt(l.kinds.length)];
      final r = unit * (kind?.size ?? 1.05);
      final Thrown t;
      final double delay;
      if (side) {
        t = _sideThrow(r, kind, fromLeft);
        delay = i * 0.18;
      } else if (cluster && bomb) {
        // A bomb never hides inside a bunch: it flies its own path on the
        // other side of the board.
        final away = cx < size.width / 2 ? 0.62 : 0.12;
        t = _bottomThrow(
          r,
          kind,
          x: size.width * (away + _rnd.nextDouble() * 0.26),
          apex: 0.35 + _rnd.nextDouble() * 0.3,
          drift: 0,
        );
        delay = 0.35;
      } else if (cluster) {
        t = _bottomThrow(
          r,
          kind,
          x: cx + (_rnd.nextDouble() - 0.5) * unit * 2.2,
          apex: apex + (_rnd.nextDouble() - 0.5) * 0.06,
          drift: 0.02 * (_rnd.nextDouble() - 0.5),
        );
        delay = 0;
      } else {
        t = _bottomThrow(
          r,
          kind,
          x: size.width * (0.14 + _rnd.nextDouble() * 0.72),
          apex: 0.42 + _rnd.nextDouble() * 0.4,
        );
        delay = n > 1 ? _rnd.nextDouble() * 0.6 : 0;
      }
      _queued.add((time + delay, t));
    }
    _wavesThrown++;
    // Bigger waves give you a little longer before the next one.
    _nextWave = time + l.waveGap + (side ? 0.6 : 0) + n * 0.12 + 0.7 / l.speed;
    events.add(SliceEvent(SliceEventType.throwWave, count: n));
  }

  /// Thrown up from below the board. [apex] is the peak as a fraction of the
  /// board height from the bottom.
  Thrown _bottomThrow(
    double r,
    FruitKind? kind, {
    required double x,
    required double apex,
    double? drift,
  }) {
    final g = gravity;
    final rise = size.height * apex + r;
    final vy = -math.sqrt(2 * g * rise);
    final toTop = -vy / g;
    // Drift towards the middle so fruit stays on the board.
    final landing = drift != null
        ? x + size.width * drift * 10
        : size.width * (0.2 + _rnd.nextDouble() * 0.6);
    final vx = (landing - x) / (toTop * 2);
    return Thrown(
      kind: kind,
      pos: Offset(x, size.height + r),
      vel: Offset(vx, vy),
      r: r,
      spin: (_rnd.nextDouble() - 0.5) * 5,
      rot: _rnd.nextDouble() * math.pi * 2,
    );
  }

  Thrown _sideThrow(double r, FruitKind? kind, bool fromLeft) {
    final g = gravity;
    final y = size.height * (0.4 + _rnd.nextDouble() * 0.3);
    final up = size.height * (0.12 + _rnd.nextDouble() * 0.22);
    final vy = -math.sqrt(2 * g * up);
    final fall = size.height + r - y;
    final flight = (-vy + math.sqrt(vy * vy + 2 * g * fall)) / g;
    final vx = size.width * (0.55 + _rnd.nextDouble() * 0.3) / flight;
    return Thrown(
      kind: kind,
      pos: Offset(fromLeft ? -r : size.width + r, y),
      vel: Offset(fromLeft ? vx : -vx, vy),
      r: r,
      spin: (_rnd.nextDouble() - 0.5) * 6,
      rot: _rnd.nextDouble() * math.pi * 2,
    );
  }

  // ---------------------------------------------------------------- slicing

  void startSwipe() {
    _swiping = true;
  }

  void endSwipe() {
    _swiping = false;
    if (_swipeHits > 0) _finishCombo();
  }

  bool get swiping => _swiping;

  /// The blade moved from [a] to [b]. Cuts every fruit (and bomb) it touches.
  void slice(Offset a, Offset b) {
    if (over || size.isEmpty) return;
    final len = (b - a).distance;
    if (len < 2) return;
    final dir = (b - a) / len;
    final angle = math.atan2(dir.dy, dir.dx);
    for (final t in thrown) {
      if (t.gone) continue;
      if (_segmentDistance(t.pos, a, b) > t.r * 0.92) continue;
      t.gone = true;
      if (t.isBomb) {
        _explode(t);
        return;
      }
      _cut(t, angle, dir);
    }
    thrown.removeWhere((t) => t.gone);
  }

  void _cut(Thrown t, double angle, Offset dir) {
    final kind = t.kind!;
    sliced++;
    score++;
    _swipeHits++;
    _lastHit = time;
    _lastHitPos = t.pos;
    final normal = Offset(-dir.dy, dir.dx);
    final push = unit * 2.6;
    for (final side in const [1, -1]) {
      halves.add(
        Half(
          kind: kind,
          pos: t.pos + normal * (side * t.r * 0.08),
          vel: t.vel + normal * (push * side) + dir * unit * 1.2,
          r: t.r,
          rot: t.rot,
          spin: t.spin + side * (2.5 + _rnd.nextDouble() * 2),
          cut: angle - t.rot,
          side: side,
        ),
      );
    }
    final juice = kind.juice;
    for (var i = 0; i < 16; i++) {
      final spread = (_rnd.nextDouble() - 0.5) * 2.2;
      final along = dir * (_rnd.nextDouble() * 2 - 0.6);
      final v =
          (along + normal * spread) * unit * (4 + _rnd.nextDouble() * 6);
      drops.add(
        Drop(
          pos: t.pos,
          vel: t.vel * 0.3 + v,
          color: juice,
          size: t.r * (0.06 + _rnd.nextDouble() * 0.12),
          life: 0.5 + _rnd.nextDouble() * 0.5,
        ),
      );
    }
    splats.add(
      Splat(
        pos: t.pos,
        color: juice,
        r: t.r * (1.1 + _rnd.nextDouble() * 0.4),
        seed: _rnd.nextInt(1 << 20),
      ),
    );
    if (splats.length > 14) splats.removeAt(0);
    slashes.add(Slash(t.pos - dir * t.r * 1.6, t.pos + dir * t.r * 1.6));
    events.add(SliceEvent(SliceEventType.slice, kind: kind));
    _checkGoal();
  }

  void _finishCombo() {
    final n = _swipeHits;
    _swipeHits = 0;
    if (n < 3 || over) return;
    combos++;
    score += n;
    bestCombo = math.max(bestCombo, n);
    popups.add(Popup(_lastHitPos, '$n fruit combo  +$n', true));
    events.add(SliceEvent(SliceEventType.combo, count: n));
    _checkGoal();
  }

  void _checkGoal() {
    if (over || progress < level.target) return;
    solved = true;
    _queued.clear();
    events.add(const SliceEvent(SliceEventType.solved));
  }

  void _explode(Thrown t) {
    blast = t.pos;
    blastAge = 0;
    for (var i = 0; i < 40; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final s = unit * (5 + _rnd.nextDouble() * 12);
      drops.add(
        Drop(
          pos: t.pos,
          vel: Offset(math.cos(a), math.sin(a)) * s,
          color: i.isEven ? const Color(0xFFFFD34D) : const Color(0xFFFF6A2B),
          size: unit * (0.08 + _rnd.nextDouble() * 0.12),
          life: 0.5 + _rnd.nextDouble() * 0.6,
        ),
      );
    }
    events.add(const SliceEvent(SliceEventType.bomb));
    _fail(FailReason.bomb);
  }

  static double _segmentDistance(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final l2 = ab.dx * ab.dx + ab.dy * ab.dy;
    var t = l2 == 0 ? 0.0 : ((p - a).dx * ab.dx + (p - a).dy * ab.dy) / l2;
    t = t.clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }
}
