import 'dart:math' as math;

/// Every number that shapes the clay. Shared by the game and the level
/// builder, so targets are always shapes the clay can actually make.
class ClayTuning {
  ClayTuning._();

  /// Samples from the foot to the rim.
  static const int samples = 64;

  /// Thinnest and widest the wall can go (world units; the pot area is about
  /// one unit wide).
  static const double minRadius = 0.05;
  static const double maxRadius = 0.47;

  /// Shortest and tallest the pot can be.
  static const double minHeight = 0.22;
  static const double maxHeight = 1.08;

  /// The lump you start with.
  static const double startHeight = 0.40;
  static double startRadius(double u) => 0.34 * (1 - 0.38 * u * u);

  /// How wide a fingertip shapes (world units, one standard deviation).
  static const double touchWidth = 0.05;

  /// Seconds for the clay to follow the finger.
  static const double followTau = 0.16;

  /// Top band (world units) where a touch grabs the rim instead of the wall.
  static const double rimBand = 0.07;

  /// How much a nearby slice smooths into its neighbours each second.
  static const double smoothing = 0.9;

  /// Seen from a little above: ellipse height / width.
  static const double tilt = 0.2;

  /// Clay volume of the starting lump (kept constant while shaping).
  static final double volume = () {
    var v = 0.0;
    const n = samples;
    final dh = startHeight / (n - 1);
    for (var i = 0; i < n; i++) {
      final r = startRadius(i / (n - 1));
      v += math.pi * r * r * dh * (i == 0 || i == n - 1 ? 0.5 : 1);
    }
    return v;
  }();
}

/// A smooth outline given as radii at evenly spaced heights.
class ShapeCurve {
  const ShapeCurve(this.points);

  /// Relative radii from the foot (first) to the rim (last).
  final List<double> points;

  /// Radius at height fraction [u] (0 foot, 1 rim), Catmull-Rom smooth.
  double at(double u) {
    final n = points.length - 1;
    final x = (u.clamp(0.0, 1.0)) * n;
    final i = math.min(n - 1, x.floor());
    final t = x - i;
    double p(int k) => points[k.clamp(0, n)];
    final p0 = p(i - 1), p1 = p(i), p2 = p(i + 1), p3 = p(i + 2);
    final t2 = t * t, t3 = t2 * t;
    return 0.5 *
        ((2 * p1) +
            (-p0 + p2) * t +
            (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 +
            (-p0 + 3 * p1 - 3 * p2 + p3) * t3);
  }
}

/// One kind of pot the levels ask for.
class PotFamily {
  const PotFamily(this.name, this.curve, this.minH, this.maxH);
  final String name;
  final List<double> curve;

  /// Height range for this kind (world units).
  final double minH;
  final double maxH;
}

/// The pot a level asks for, already scaled to the clay you have.
class PotTarget {
  PotTarget({required this.name, required this.height, required this.radii});

  final String name;
  final double height;

  /// [ClayTuning.samples] radii from foot to rim.
  final List<double> radii;

  double radiusAt(double y) {
    if (y < 0 || y > height) return 0;
    final x = y / height * (radii.length - 1);
    final i = math.min(radii.length - 2, x.floor());
    final t = x - i;
    return radii[i] + (radii[i + 1] - radii[i]) * t;
  }
}

/// How closely outline A covers outline B (intersection over union of the
/// two silhouettes, 0..1). Each outline is radii from foot to rim.
double outlineMatch(List<double> a, double ha, List<double> b, double hb) {
  double at(List<double> r, double h, double y) {
    if (y < 0 || y > h) return 0;
    final x = y / h * (r.length - 1);
    final i = math.min(r.length - 2, x.floor());
    final t = x - i;
    return r[i] + (r[i + 1] - r[i]) * t;
  }

  final top = math.max(ha, hb);
  var inter = 0.0, union = 0.0;
  const k = 72;
  for (var j = 0; j < k; j++) {
    final y = (j + 0.5) / k * top;
    final p = at(a, ha, y);
    final q = at(b, hb, y);
    inter += math.min(p, q);
    union += math.max(p, q);
  }
  return union == 0 ? 0 : inter / union;
}

class PotLevel {
  const PotLevel({
    required this.number,
    required this.chapter,
    required this.target,
    required this.pass,
  });

  final int number;

  /// 0 .. 4.
  final int chapter;
  final PotTarget target;

  /// Match (0..1) needed before the pot can be glazed.
  final double pass;
}

class PotLevels {
  PotLevels._();

  static const int levelCount = 60;

  // Families by chapter, roughly easiest first.
  static const List<List<PotFamily>> _families = [
    [
      PotFamily('a little cup', [0.82, 0.86, 0.9, 0.94, 0.98], 0.42, 0.55),
      PotFamily('a breakfast bowl', [0.42, 0.7, 0.88, 0.97, 1.02], 0.28, 0.36),
      PotFamily('a plant pot', [0.72, 0.8, 0.88, 0.95, 1.0], 0.36, 0.48),
      PotFamily('a tall tumbler', [0.8, 0.82, 0.86, 0.9, 0.95], 0.6, 0.75),
    ],
    [
      PotFamily('a honey jar', [0.7, 0.95, 1.0, 0.92, 0.7, 0.62], 0.45, 0.6),
      PotFamily('a simple vase', [0.62, 0.9, 1.0, 0.78, 0.5, 0.55, 0.66], 0.6, 0.78),
      PotFamily('a soup bowl', [0.38, 0.72, 0.95, 1.0, 0.98], 0.3, 0.38),
      PotFamily('a mug', [0.88, 0.9, 0.92, 0.9, 0.88, 0.9], 0.5, 0.62),
    ],
    [
      PotFamily('a water bottle', [0.72, 0.98, 0.95, 0.6, 0.3, 0.26, 0.34], 0.7, 0.9),
      PotFamily('a round jug', [0.6, 0.92, 1.0, 0.85, 0.5, 0.42, 0.55], 0.6, 0.76),
      PotFamily('a flared vase', [0.55, 0.62, 0.5, 0.4, 0.52, 0.8, 1.0], 0.6, 0.8),
      PotFamily('a lidded jar', [0.66, 0.92, 1.0, 1.0, 0.88, 0.7], 0.5, 0.64),
    ],
    [
      PotFamily('a gourd', [0.72, 1.0, 0.85, 0.48, 0.7, 0.66, 0.32], 0.7, 0.9),
      PotFamily('an amphora', [0.3, 0.68, 1.0, 0.95, 0.62, 0.36, 0.4, 0.55], 0.75, 0.95),
      PotFamily('a lantern pot', [0.6, 0.95, 0.62, 0.92, 0.55, 0.6], 0.6, 0.8),
      PotFamily('a tea caddy', [0.85, 0.95, 1.0, 0.95, 0.55, 0.5], 0.55, 0.7),
    ],
    [
      PotFamily('a moon vase', [0.4, 0.85, 1.0, 0.95, 0.7, 0.3, 0.28, 0.38], 0.75, 0.95),
      PotFamily('a double gourd', [0.7, 1.0, 0.7, 0.42, 0.75, 0.72, 0.4, 0.3, 0.4], 0.85, 1.02),
      PotFamily('a tall urn', [0.5, 0.7, 0.95, 1.0, 0.8, 0.5, 0.45, 0.7, 0.85], 0.8, 1.0),
      PotFamily('a sake bottle', [0.8, 1.0, 0.9, 0.5, 0.25, 0.22, 0.3, 0.4], 0.8, 1.0),
    ],
  ];

  static PotLevel build(int level) {
    assert(level >= 1 && level <= levelCount);
    final i = level - 1;
    final chapter = i ~/ 12;
    final inChapter = i % 12;
    final rnd = math.Random(level * 4211 + 5);
    final families = _families[chapter];

    // Early levels forgive more; later ones ask for a closer match.
    final pass = 0.78 + 0.08 * (i / (levelCount - 1));

    // The lump you start with, to make sure the target needs real work.
    const n = ClayTuning.samples;
    final start = [for (var k = 0; k < n; k++) ClayTuning.startRadius(k / (n - 1))];

    late PotTarget target;
    for (var attempt = 0; ; attempt++) {
      final family = families[(inChapter + attempt) % families.length];
      // A little variety: nudge each control radius by up to +-6%.
      final curve = [
        for (final p in family.curve) p * (0.94 + 0.12 * rnd.nextDouble()),
      ];
      final wanted = family.minH + (family.maxH - family.minH) * rnd.nextDouble();
      target = fit(family.name, ShapeCurve(curve), wanted);
      final already = outlineMatch(start, ClayTuning.startHeight, target.radii, target.height);
      if (already < pass - 0.1 || attempt > 8) break;
    }
    return PotLevel(
      number: level,
      chapter: chapter,
      target: target,
      pass: (pass * 100).round() / 100,
    );
  }

  /// Scales a curve so it uses exactly the clay you have, at about [height],
  /// staying within the radius limits.
  static PotTarget fit(String name, ShapeCurve curve, double height) {
    const n = ClayTuning.samples;
    final rel = [for (var k = 0; k < n; k++) curve.at(k / (n - 1)).clamp(0.05, 2.0)];
    var meanSq = 0.0;
    for (var k = 0; k < n; k++) {
      meanSq += rel[k] * rel[k] * (k == 0 || k == n - 1 ? 0.5 : 1);
    }
    meanSq /= (n - 1);
    final maxRel = rel.reduce(math.max);
    final minRel = rel.reduce(math.min);
    var h = height.clamp(ClayTuning.minHeight + 0.04, ClayTuning.maxHeight - 0.04);
    double scaleFor(double h) => math.sqrt(ClayTuning.volume / (math.pi * h * meanSq));
    // Too wide: make it taller (thinner). Too thin: make it shorter.
    for (var guard = 0; guard < 200; guard++) {
      final s = scaleFor(h);
      if (s * maxRel > ClayTuning.maxRadius - 0.02 && h < ClayTuning.maxHeight - 0.04) {
        h += 0.01;
      } else if (s * minRel < ClayTuning.minRadius + 0.02 && h > ClayTuning.minHeight + 0.04) {
        h -= 0.01;
      } else {
        break;
      }
    }
    final s = scaleFor(h);
    return PotTarget(
      name: name,
      height: h,
      radii: [for (final r in rel) r * s],
    );
  }

  /// Clay colour names, one per chapter.
  static const List<String> clays = [
    'Terracotta',
    'Stoneware',
    'Porcelain',
    'Red Earth',
    'Night Clay',
  ];
}
