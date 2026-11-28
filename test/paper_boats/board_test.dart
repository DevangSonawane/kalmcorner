import 'package:flutter_test/flutter_test.dart';

import 'package:calmcorner/features/games/paper_boats/levels.dart';

void main() {
  test('parse reads boat, logs and rocks', () {
    final b = BoatBoard.parse(
      'BB..C.'
      '...DC.'
      'AA.D..'
      'E..D.x'
      'E.FF..'
      '......',
    );
    expect(b.pieces.first.isBoat, isTrue);
    expect(b.positions.first, 12);
    final d = b.pieces.indexWhere((p) => p.symbol == 'D');
    expect(b.pieces[d].horizontal, isFalse);
    expect(b.pieces[d].length, 3);
    expect(b.pieces.where((p) => p.fixed).length, 1);
    expect(b.range(0), (0, 1));
  });

  test('rejects broken levels', () {
    expect(() => BoatBoard.parse('A' * 36), throwsFormatException);
    expect(() => BoatBoard.parse('.' * 36), throwsFormatException);
    // Boat in the wrong row.
    expect(() => BoatBoard.parse('AA${'.' * 34}'), throwsFormatException);
  });

  test('solver frees a simple boat', () {
    final b = BoatBoard.parse(
      '...B..'
      '...B..'
      'AA.B..'
      '......'
      '......'
      '......',
    );
    final path = b.solve()!;
    expect(path.length, 2); // log down, boat right
    for (final m in path) {
      b.apply(m);
    }
    expect(b.isSolved, isTrue);
  });

  test('every level is valid, unsolved and needs the stated slides', () {
    expect(PaperBoatsLevels.levelCount, 60);
    final seen = <String>{};
    var last = 0;
    for (var l = 1; l <= PaperBoatsLevels.levelCount; l++) {
      final b = PaperBoatsLevels.build(l);
      expect(seen.add(b.encode()), isTrue, reason: 'level $l is a repeat');
      expect(b.isSolved, isFalse, reason: 'level $l starts solved');
      final path = b.solve();
      expect(path, isNotNull, reason: 'level $l has no solution');
      expect(path!.length, PaperBoatsLevels.fewest(l), reason: 'level $l');
      // Never a big step backwards in difficulty.
      expect(path.length, greaterThanOrEqualTo(last - 3), reason: 'level $l');
      last = path.length;
      for (final m in path) {
        b.apply(m);
      }
      expect(b.isSolved, isTrue);
    }
  });
}
