import 'dart:math' as math;

import 'fruit.dart';

/// What the player must do to finish a level.
enum SliceGoal {
  /// Slice [SliceLevel.target] fruits.
  fruits,

  /// Reach [SliceLevel.target] points.
  score,

  /// Slice three or more fruits in one swipe, [SliceLevel.target] times.
  combos,
}

/// Everything that makes one level easy or hard. Built from the level number
/// by [SliceLevels.build], so there is no level data file to keep in sync.
class SliceLevel {
  const SliceLevel({
    required this.number,
    required this.goal,
    required this.target,
    required this.lives,
    required this.kinds,
    required this.waveGap,
    required this.minWave,
    required this.maxWave,
    required this.speed,
    required this.bombChance,
    required this.sideThrows,
    required this.clusterChance,
  });

  final int number;
  final SliceGoal goal;
  final int target;

  /// Fruits you may drop before the level is lost.
  final int lives;

  /// Fruits that can be thrown in this level.
  final List<FruitKind> kinds;

  /// Seconds between waves (the next wave also waits for the screen to calm).
  final double waveGap;
  final int minWave;
  final int maxWave;

  /// Gravity multiplier: higher means faster, shorter throws.
  final double speed;

  /// Chance that any one thrown object is a bomb.
  final double bombChance;

  /// Fruits can be thrown in from the left and right edges.
  final bool sideThrows;

  /// Chance that a wave comes as a tight bunch you can slice in one swipe.
  final double clusterChance;

  String get goalText => switch (goal) {
    SliceGoal.fruits => 'Slice $target fruits',
    SliceGoal.score => 'Score $target points',
    SliceGoal.combos => 'Make $target combos',
  };

  String get goalUnit => switch (goal) {
    SliceGoal.fruits => 'fruits',
    SliceGoal.score => 'points',
    SliceGoal.combos => 'combos',
  };
}

class SliceLevels {
  SliceLevels._();

  static const int levelCount = 60;

  /// Order fruits join the game. Big, slow fruits first, small ones later.
  static const List<FruitKind> _unlockOrder = [
    FruitKind.watermelon,
    FruitKind.orange,
    FruitKind.apple,
    FruitKind.lemon,
    FruitKind.peach,
    FruitKind.pear,
    FruitKind.coconut,
    FruitKind.pineapple,
    FruitKind.plum,
    FruitKind.kiwi,
  ];

  static SliceLevel build(int level) {
    assert(level >= 1 && level <= levelCount);
    final i = level - 1;
    final t = i / (levelCount - 1); // 0 .. 1 across the game
    final inChapter = i % 12; // 0 .. 11

    // Goal: a gentle rotation, with a combo level every fourth level once
    // you have had time to learn the swipe.
    final SliceGoal goal;
    if (level >= 6 && inChapter % 4 == 3) {
      goal = SliceGoal.combos;
    } else if (inChapter % 3 == 1) {
      goal = SliceGoal.score;
    } else {
      goal = SliceGoal.fruits;
    }

    final target = switch (goal) {
      SliceGoal.fruits => 10 + (t * 50).round(),
      SliceGoal.score => 15 + (t * 105).round(),
      SliceGoal.combos => 2 + (t * 8).round(),
    };

    final kinds = _unlockOrder.take(math.min(10, 3 + (level + 1) ~/ 5)).toList();

    // The last chapter has "one life" levels.
    final lives = level >= 49 && inChapter % 4 == 2 ? 1 : 3;

    return SliceLevel(
      number: level,
      goal: goal,
      target: target,
      lives: lives,
      kinds: kinds,
      waveGap: 1.7 - 1.0 * t,
      minWave: 1 + (t * 2).floor(),
      maxWave: 1 + (level <= 2 ? 0 : 1 + (t * 5).round()),
      speed: 1.0 + 0.45 * t,
      bombChance: level < 5 ? 0 : 0.07 + 0.17 * t,
      sideThrows: level >= 25,
      clusterChance: goal == SliceGoal.combos ? 0.65 : 0.15 + 0.2 * t,
    );
  }

  /// Short line shown before the first wave.
  static String intro(SliceLevel l) {
    final extra = <String>[
      if (l.lives == 1) 'One life only',
      if (l.bombChance > 0 && l.number <= 6) "Don't slice the bombs",
    ];
    return [l.goalText, ...extra].join(' · ');
  }
}
