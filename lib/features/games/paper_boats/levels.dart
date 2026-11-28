import 'board.dart';
import 'levels_data.dart';

export 'board.dart';

class PaperBoatsLevels {
  PaperBoatsLevels._();

  static int get levelCount => paperBoatsLevels.length;

  /// Fresh pond for [level] (1-based).
  static BoatBoard build(int level) =>
      BoatBoard.parse(paperBoatsLevels[level - 1].$1);

  /// Fewest slides that free the boat.
  static int fewest(int level) => paperBoatsLevels[level - 1].$2;
}
