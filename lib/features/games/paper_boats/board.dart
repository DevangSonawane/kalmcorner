/// Paper Boats: a 6x6 pond of floating logs. Slide logs along their length
/// to clear a channel so the paper boat can float out of the gap on the
/// right edge of its row.
///
/// Pure Dart so the level generator in `tools/` and the tests can use it.
library;

/// One floating thing on the pond.
class BoatPiece {
  const BoatPiece({
    required this.symbol,
    required this.horizontal,
    required this.length,
    this.fixed = false,
  });

  /// Letter used in the level string. `A` is always the boat.
  final String symbol;
  final bool horizontal;
  final int length;

  /// Rocks never move.
  final bool fixed;

  bool get isBoat => symbol == 'A';
}

/// A single slide: piece [piece] moves from cell [from] to cell [to]
/// (anchor = top-left cell index).
class BoatMove {
  const BoatMove(this.piece, this.from, this.to);
  final int piece;
  final int from;
  final int to;

  @override
  String toString() => 'BoatMove($piece: $from -> $to)';
}

class BoatBoard {
  BoatBoard._(this.pieces, this.positions);

  static const int size = 6;
  static const int cells = size * size;

  /// Row the boat floats in. The exit is the gap at the right end of it.
  static const int exitRow = 2;

  /// pieces[0] is the boat.
  final List<BoatPiece> pieces;

  /// Anchor (top-left) cell of each piece.
  final List<int> positions;

  /// Parse a 36 character level string, row by row.
  /// `.` water, `A` the boat, `B`-`Z` logs, `x` rock.
  factory BoatBoard.parse(String s) {
    if (s.length != cells) {
      throw FormatException('level must have $cells cells', s);
    }
    final pieces = <BoatPiece>[];
    final positions = <int>[];
    final seen = <String>{};
    // Boat first, so it is always index 0.
    final order = <int>[
      s.indexOf('A'),
      for (var i = 0; i < cells; i++)
        if (s[i] != 'A') i,
    ];
    if (order.first < 0) throw FormatException('level has no boat', s);
    for (final i in order) {
      final ch = s[i];
      if (ch == '.') continue;
      if (ch == 'x') {
        pieces.add(
          const BoatPiece(
            symbol: 'x',
            horizontal: true,
            length: 1,
            fixed: true,
          ),
        );
        positions.add(i);
        continue;
      }
      if (seen.contains(ch)) continue;
      seen.add(ch);
      final x = i % size;
      final horizontal = x + 1 < size && s[i + 1] == ch;
      var len = 1;
      while (true) {
        final j = horizontal ? i + len : i + len * size;
        final inside = horizontal ? x + len < size : j < cells;
        if (!inside || s[j] != ch) break;
        len++;
      }
      if (len < 2) throw FormatException('piece $ch is too short', s);
      pieces.add(BoatPiece(symbol: ch, horizontal: horizontal, length: len));
      positions.add(i);
    }
    final boat = pieces.first;
    if (!boat.horizontal || positions.first ~/ size != exitRow) {
      throw FormatException('boat must lie across row $exitRow', s);
    }
    final board = BoatBoard._(pieces, positions);
    if (board.encode() != s) throw FormatException('overlapping pieces', s);
    return board;
  }

  BoatBoard copy() => BoatBoard._(pieces, List<int>.from(positions));

  /// Cells covered by piece [i] when anchored at [at].
  Iterable<int> cellsOf(int i, [int? at]) sync* {
    final p = pieces[i];
    final a = at ?? positions[i];
    for (var k = 0; k < p.length; k++) {
      yield p.horizontal ? a + k : a + k * size;
    }
  }

  /// Which piece covers each cell, or -1.
  List<int> occupancy() {
    final grid = List<int>.filled(cells, -1);
    for (var i = 0; i < pieces.length; i++) {
      for (final c in cellsOf(i)) {
        grid[c] = i;
      }
    }
    return grid;
  }

  /// How far piece [i] can slide: (steps back, steps forward).
  /// Back is left/up, forward is right/down.
  (int, int) range(int i, [List<int>? grid]) {
    final p = pieces[i];
    if (p.fixed) return (0, 0);
    final g = grid ?? occupancy();
    final a = positions[i];
    final x = a % size, y = a ~/ size;
    final step = p.horizontal ? 1 : size;
    var back = 0;
    var fwd = 0;
    final backLimit = p.horizontal ? x : y;
    while (back < backLimit && g[a - (back + 1) * step] == -1) {
      back++;
    }
    final fwdLimit = size - p.length - (p.horizontal ? x : y);
    while (fwd < fwdLimit && g[a + (p.length - 1 + fwd + 1) * step] == -1) {
      fwd++;
    }
    return (back, fwd);
  }

  /// Every legal single slide (any distance counts as one move).
  List<BoatMove> moves() {
    final g = occupancy();
    final out = <BoatMove>[];
    for (var i = 0; i < pieces.length; i++) {
      final p = pieces[i];
      if (p.fixed) continue;
      final (back, fwd) = range(i, g);
      final step = p.horizontal ? 1 : size;
      final a = positions[i];
      for (var d = 1; d <= back; d++) {
        out.add(BoatMove(i, a, a - d * step));
      }
      for (var d = 1; d <= fwd; d++) {
        out.add(BoatMove(i, a, a + d * step));
      }
    }
    return out;
  }

  void apply(BoatMove m) => positions[m.piece] = m.to;

  /// The boat has reached the gap in the right edge.
  bool get isSolved => positions[0] % size + pieces[0].length == size;

  /// Number key for this arrangement. Base-6 arithmetic (no bit tricks) so
  /// it is exact on the web too.
  int get key {
    var k = 0;
    for (var i = 0; i < pieces.length; i++) {
      if (pieces[i].fixed) continue;
      final a = positions[i];
      k = k * size + (pieces[i].horizontal ? a % size : a ~/ size);
    }
    return k;
  }

  String encode() {
    final chars = List<String>.filled(cells, '.');
    for (var i = 0; i < pieces.length; i++) {
      for (final c in cellsOf(i)) {
        if (chars[c] != '.') return '!overlap';
        chars[c] = pieces[i].symbol;
      }
    }
    return chars.join();
  }

  /// Shortest list of slides that frees the boat, or null if there is none.
  /// [limit] caps the number of arrangements explored.
  List<BoatMove>? solve({int limit = 400000}) {
    if (isSolved) return const [];
    final start = copy();
    final parent = <int, (int, BoatMove)?>{start.key: null};
    final boards = <BoatBoard>[start];
    var head = 0;
    while (head < boards.length && parent.length < limit) {
      final b = boards[head++];
      final bk = b.key;
      for (final m in b.moves()) {
        final next = b.copy()..apply(m);
        final nk = next.key;
        if (parent.containsKey(nk)) continue;
        parent[nk] = (bk, m);
        if (next.isSolved) {
          final path = <BoatMove>[];
          int? k = nk;
          while (true) {
            final link = parent[k];
            if (link == null) break;
            path.add(link.$2);
            k = link.$1;
          }
          return path.reversed.toList();
        }
        boards.add(next);
      }
    }
    return null;
  }
}
