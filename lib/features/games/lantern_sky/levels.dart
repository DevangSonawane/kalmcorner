import 'dart:math' as math;
import 'dart:ui';

/// Wind at one height of the sky. Between bands the wind blends smoothly.
class WindBand {
  const WindBand(this.y, this.speed);

  /// Height as a fraction of the screen (0 top, 1 bottom).
  final double y;

  /// Sideways speed in screen widths per second (+ is to the right).
  final double speed;
}

/// A faint star a lantern has to float through. Some drift on a small loop.
class StarSpot {
  const StarSpot(
    this.x,
    this.y, {
    this.orbitX = 0,
    this.orbitY = 0,
    this.period = 9,
    this.phase = 0,
  });

  /// Centre, as fractions of the screen width and height.
  final double x;
  final double y;

  /// Half the size of the loop a drifting star follows (fractions).
  final double orbitX;
  final double orbitY;
  final double period;
  final double phase;

  bool get moves => orbitX != 0 || orbitY != 0;

  /// Where the star is at [t] seconds, as screen fractions.
  Offset at(double t) {
    if (!moves) return Offset(x, y);
    final a = phase + 2 * math.pi * t / period;
    return Offset(x + orbitX * math.sin(a), y + orbitY * math.cos(a));
  }
}

/// Every number that shapes how a lantern flies. Shared by the game and by
/// the level builder, so the builder can prove each star can be reached.
class SkyTuning {
  SkyTuning._();

  /// Top speed a lantern rises at, in screen heights per second.
  static const double riseSpeed = 0.125;

  /// Seconds for a lantern to fill with hot air and reach [riseSpeed].
  static const double riseTau = 0.75;

  /// Seconds for the wind to take over a lantern's sideways speed.
  static const double driftTau = 1.1;

  /// Highest point (fraction) where you can hold a lantern before letting go.
  static const double launchTop = 0.72;

  /// Lowest point where you can hold a lantern.
  static const double launchBottom = 0.93;

  /// Where the level builder imagines lanterns being let go.
  static const double launchY = 0.86;

  /// Water line of the lake.
  static const double waterTop = 0.79;

  /// Stars sit between these heights.
  static const double starTop = 0.18;
  static const double starBottom = 0.60;

  /// Distance (as a fraction of [unitOf]) at which a lantern lights a star.
  static const double catchRadius = 0.095;

  /// Fastest flick a lantern accepts, in widths / heights per second.
  static const double maxFlickX = 0.55;
  static const double maxFlickUp = 0.45;

  /// Base length for sizes, so phones and tablets look alike.
  static double unitOf(Size size) =>
      math.min(size.width, size.height * 0.55);
}

/// A lantern's flight state in screen fractions.
class Flight {
  Flight(this.x, this.y, {this.vx = 0, this.vy = 0});
  double x;
  double y;

  /// Widths per second.
  double vx;

  /// Heights per second (negative is up).
  double vy;

  /// Moves the lantern on by [dt] seconds at sky time [t].
  void step(SkyLevel level, double t, double dt) {
    final w = level.windAt(y, t);
    vx += (w - vx) * (1 - math.exp(-dt / SkyTuning.driftTau));
    vy += (-SkyTuning.riseSpeed - vy) * (1 - math.exp(-dt / SkyTuning.riseTau));
    x += vx * dt;
    y += vy * dt;
  }
}

/// Everything that makes one level. Built from the level number by
/// [SkyLevels.build], so there is no level data file to keep in sync.
class SkyLevel {
  const SkyLevel({
    required this.number,
    required this.chapter,
    required this.stars,
    required this.order,
    required this.wind,
    required this.gust,
    required this.gustPeriod,
    required this.name,
  });

  final int number;

  /// 0 .. 4.
  final int chapter;
  final List<StarSpot> stars;

  /// The order stars are joined by lines when the constellation appears.
  final List<int> order;

  /// Wind bands from top to bottom. Empty means still air.
  final List<WindBand> wind;

  /// How much the wind swells and fades (0 = steady, 0.4 = +-40%).
  final double gust;
  final double gustPeriod;

  /// Name of the constellation the stars draw.
  final String name;

  bool get calm => wind.every((b) => b.speed == 0);

  /// Sideways wind at height [y] at time [t], in widths per second.
  double windAt(double y, double t) {
    if (wind.isEmpty) return 0;
    double base;
    if (y <= wind.first.y) {
      base = wind.first.speed;
    } else if (y >= wind.last.y) {
      base = wind.last.speed;
    } else {
      base = wind.last.speed;
      for (var i = 0; i < wind.length - 1; i++) {
        final a = wind[i];
        final b = wind[i + 1];
        if (y >= a.y && y <= b.y) {
          final k = (y - a.y) / (b.y - a.y);
          final s = k * k * (3 - 2 * k);
          base = a.speed + (b.speed - a.speed) * s;
          break;
        }
      }
    }
    if (gust == 0) return base;
    return base * (1 + gust * math.sin(2 * math.pi * t / gustPeriod));
  }

  /// One line under the goal: what the wind is doing.
  String? get windHint {
    if (calm) return null;
    if (wind.length == 1 || wind.every((b) => b.speed.sign == wind.first.speed.sign)) {
      final dir = wind.first.speed > 0 ? 'right' : 'left';
      return gust > 0 ? 'Gusty wind to the $dir' : 'The wind blows $dir';
    }
    return gust > 0 ? 'Gusts change with height' : 'The wind changes with height';
  }

  String get goalText => 'Light ${stars.length} stars';
}

class SkyLevels {
  SkyLevels._();

  static const int levelCount = 60;

  /// Screen used to check that stars can be reached (a typical phone).
  static const Size checkSize = Size(400, 820);

  static const List<String> _names = [
    'the Little Kite',
    'the Teacup',
    'the Heron',
    'the Paper Boat',
    'the Sleeping Cat',
    'the Lantern Bearer',
    'the Willow',
    'the Snail',
    'the Fisher\'s Net',
    'the Two Sparrows',
    'the Open Book',
    'the Firefly',
    'the River Otter',
    'the Bell',
    'the Swing',
    'the Old Bridge',
    'the Lotus',
    'the Hare',
    'the Kettle',
    'the Wanderer',
    'the Pine Cone',
    'the Lighthouse',
    'the Dragonfly',
    'the Quiet Fox',
    'the Folded Crane',
    'the Harp',
    'the Mountain Goat',
    'the Seed',
    'the Rowboat',
    'the Owl',
  ];

  static SkyLevel build(int level) {
    assert(level >= 1 && level <= levelCount);
    final i = level - 1;
    final chapter = i ~/ 12;
    final inChapter = i % 12; // 0 .. 11
    final rnd = math.Random(level * 7919 + 17);

    // How many stars: a gentle climb in each chapter, more in later ones.
    final count = switch (chapter) {
      0 => 2 + inChapter ~/ 3, // 2..5
      1 => 4 + inChapter ~/ 5, // 4..6
      2 => 5 + inChapter ~/ 5, // 5..7
      3 => 6 + inChapter ~/ 5, // 6..8
      _ => 7 + inChapter ~/ 5, // 7..9
    };

    final dir = rnd.nextBool() ? 1.0 : -1.0;
    double s(double lo, double hi) => lo + (hi - lo) * rnd.nextDouble();
    final List<WindBand> wind;
    var gust = 0.0;
    var moving = 0;
    switch (chapter) {
      case 0:
        wind = inChapter < 4 ? const [] : [WindBand(0.5, dir * s(0.02, 0.035))];
      case 1:
        wind = [
          WindBand(0.25, dir * s(0.045, 0.06)),
          WindBand(0.7, dir * s(0.02, 0.035)),
        ];
      case 2:
        wind = [
          WindBand(0.28, dir * s(0.045, 0.06)),
          WindBand(0.68, -dir * s(0.04, 0.055)),
        ];
      case 3:
        wind = [
          WindBand(0.28, dir * s(0.04, 0.055)),
          WindBand(0.68, -dir * s(0.035, 0.05)),
        ];
        gust = 0.35;
        moving = inChapter < 4 ? 1 : 2;
      default:
        wind = [
          WindBand(0.22, dir * s(0.045, 0.06)),
          WindBand(0.45, -dir * s(0.04, 0.055)),
          WindBand(0.7, dir * s(0.03, 0.045)),
        ];
        gust = 0.4;
        moving = 2 + inChapter ~/ 6;
    }

    final probe = SkyLevel(
      number: level,
      chapter: chapter,
      stars: const [],
      order: const [],
      wind: wind,
      gust: gust,
      gustPeriod: 7,
      name: '',
    );
    final paths = _releasePaths(probe);

    final stars = <StarSpot>[];
    var tries = 0;
    while (stars.length < count) {
      tries++;
      // If a sky gets crowded, relax the spacing a little.
      final minGap = tries > 4000 ? 58.0 : 74.0;
      final spot = _candidate(rnd, moving: stars.length < moving);
      if (!_spaced(spot, stars, minGap)) continue;
      if (!_reachable(spot, paths)) continue;
      stars.add(spot);
    }

    return SkyLevel(
      number: level,
      chapter: chapter,
      stars: stars,
      order: _chain(stars),
      wind: wind,
      gust: gust,
      gustPeriod: 7,
      name: _names[(level * 7) % _names.length],
    );
  }

  static StarSpot _candidate(math.Random rnd, {required bool moving}) {
    final x = 0.12 + 0.76 * rnd.nextDouble();
    final y =
        SkyTuning.starTop +
        (SkyTuning.starBottom - SkyTuning.starTop) * rnd.nextDouble();
    if (!moving) return StarSpot(x, y);
    final horizontal = rnd.nextBool();
    return StarSpot(
      x.clamp(0.2, 0.8),
      y.clamp(SkyTuning.starTop + 0.03, SkyTuning.starBottom - 0.03),
      orbitX: horizontal ? 0.07 + 0.04 * rnd.nextDouble() : 0.03,
      orbitY: horizontal ? 0.015 : 0.03 + 0.015 * rnd.nextDouble(),
      period: 8 + 4 * rnd.nextDouble(),
      phase: rnd.nextDouble() * 2 * math.pi,
    );
  }

  static bool _spaced(StarSpot a, List<StarSpot> others, double gapPx) {
    for (final b in others) {
      final dx = (a.x - b.x) * checkSize.width;
      final dy = (a.y - b.y) * checkSize.height;
      final r = (a.orbitX + b.orbitX) * checkSize.width;
      if (math.sqrt(dx * dx + dy * dy) < gapPx + r) return false;
    }
    return true;
  }

  /// Flights of lanterns let go (no flick) all along the lake, with the wind
  /// at its average strength. Each flight is a list of points in pixels.
  static List<List<Offset>> _releasePaths(SkyLevel level) {
    final paths = <List<Offset>>[];
    final calmGust = SkyLevel(
      number: level.number,
      chapter: level.chapter,
      stars: const [],
      order: const [],
      wind: level.wind,
      gust: 0,
      gustPeriod: level.gustPeriod,
      name: '',
    );
    for (var x0 = 0.07; x0 <= 0.931; x0 += 0.02) {
      final f = Flight(x0, SkyTuning.launchY);
      final pts = <Offset>[];
      var t = 0.0;
      while (f.y > 0.05 && f.x > -0.1 && f.x < 1.1) {
        f.step(calmGust, t, 1 / 30);
        t += 1 / 30;
        pts.add(Offset(f.x * checkSize.width, f.y * checkSize.height));
      }
      paths.add(pts);
    }
    return paths;
  }

  /// A star counts as reachable when a plain release passes well inside its
  /// catch circle. Drifting stars must be reachable all along their loop.
  static bool _reachable(StarSpot spot, List<List<Offset>> paths) {
    final r = SkyTuning.catchRadius * SkyTuning.unitOf(checkSize) * 0.5;
    final points = spot.moves
        ? [
            for (var k = 0; k < 8; k++) spot.at(spot.period * k / 8),
          ]
        : [Offset(spot.x, spot.y)];
    for (final p in points) {
      final target = Offset(p.dx * checkSize.width, p.dy * checkSize.height);
      var hit = false;
      for (final path in paths) {
        for (final q in path) {
          if ((q - target).distance < r) {
            hit = true;
            break;
          }
        }
        if (hit) break;
      }
      if (!hit) return false;
    }
    return true;
  }

  /// Joins stars into one line, starting at the leftmost and always stepping
  /// to the nearest star not used yet.
  static List<int> _chain(List<StarSpot> stars) {
    if (stars.isEmpty) return const [];
    final left = <int>[for (var i = 0; i < stars.length; i++) i];
    left.sort((a, b) => stars[a].x.compareTo(stars[b].x));
    final order = <int>[left.removeAt(0)];
    while (left.isNotEmpty) {
      final last = stars[order.last];
      left.sort((a, b) {
        double d(int i) {
          final dx = (stars[i].x - last.x) * checkSize.width;
          final dy = (stars[i].y - last.y) * checkSize.height;
          return dx * dx + dy * dy;
        }

        return d(a).compareTo(d(b));
      });
      order.add(left.removeAt(0));
    }
    return order;
  }

  /// Short line shown before the first lantern.
  static String intro(SkyLevel l) => [l.goalText, ?l.windHint].join(' · ');
}
