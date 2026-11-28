// Generates the 60 Paper Boats levels.
//
//   dart run tools/gen_paper_boats.dart collect <seconds> <pool.json>
//   dart run tools/gen_paper_boats.dart select <pool.json>
//
// `collect` makes random ponds, explores every arrangement reachable from
// each one, and keeps the arrangement that is farthest (in slides) from a
// free boat. `select` picks 60 of them on a gentle difficulty ramp and
// writes lib/features/games/paper_boats/levels_data.dart.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:calmcorner/features/games/paper_boats/board.dart';

const _letters = 'BCDEFGHIJKLMNOPQRSTUVWYZ';

void main(List<String> args) {
  if (args.isNotEmpty && args[0] == 'collect') {
    _collect(int.parse(args[1]), args[2]);
  } else if (args.isNotEmpty && args[0] == 'select') {
    _select(args[1]);
  } else {
    stderr.writeln('usage: collect <seconds> <pool.json> | select <pool.json>');
    exit(64);
  }
}

String? _randomLayout(Random r, int logs, int rocks) {
  const n = BoatBoard.size;
  final g = List<String>.filled(BoatBoard.cells, '.');
  final boatCol = r.nextInt(n - 3);
  g[BoatBoard.exitRow * n + boatCol] = 'A';
  g[BoatBoard.exitRow * n + boatCol + 1] = 'A';
  var placed = 0;
  for (var tries = 0; placed < logs && tries < 400; tries++) {
    final len = r.nextDouble() < 0.72 ? 2 : 3;
    final horizontal = r.nextBool();
    final x = r.nextInt(horizontal ? n - len + 1 : n);
    final y = r.nextInt(horizontal ? n : n - len + 1);
    // A sideways log in the boat's row could never get out of the way.
    if (horizontal && y == BoatBoard.exitRow) continue;
    final cells = [
      for (var k = 0; k < len; k++)
        horizontal ? y * n + x + k : (y + k) * n + x,
    ];
    if (cells.any((c) => g[c] != '.')) continue;
    for (final c in cells) {
      g[c] = _letters[placed];
    }
    placed++;
  }
  if (placed < logs) return null;
  for (var k = 0; k < rocks; k++) {
    for (var tries = 0; tries < 50; tries++) {
      final c = r.nextInt(BoatBoard.cells);
      if (c ~/ n == BoatBoard.exitRow || g[c] != '.') continue;
      g[c] = 'x';
      break;
    }
  }
  return g.join();
}

/// Farthest-from-solved arrangement in the component of [start].
(int, String)? _hardest(BoatBoard start, Random r, {int cap = 60000}) {
  final all = <int, BoatBoard>{start.key: start};
  final queue = <BoatBoard>[start];
  for (var head = 0; head < queue.length; head++) {
    if (all.length > cap) return null;
    final b = queue[head];
    for (final m in b.moves()) {
      final nb = b.copy()..apply(m);
      if (all.containsKey(nb.key)) continue;
      all[nb.key] = nb;
      queue.add(nb);
    }
  }
  final dist = <int, int>{};
  final frontier = <BoatBoard>[];
  for (final e in all.entries) {
    if (e.value.isSolved) {
      dist[e.key] = 0;
      frontier.add(e.value);
    }
  }
  if (frontier.isEmpty) return null;
  var best = 0;
  var bestBoards = <BoatBoard>[];
  for (var head = 0; head < frontier.length; head++) {
    final b = frontier[head];
    final d = dist[b.key]!;
    if (d > best) {
      best = d;
      bestBoards = [b];
    } else if (d == best && d > 0) {
      bestBoards.add(b);
    }
    for (final m in b.moves()) {
      final nb = b.copy()..apply(m);
      if (dist.containsKey(nb.key)) continue;
      dist[nb.key] = d + 1;
      frontier.add(nb);
    }
  }
  if (best == 0) return null;
  return (best, bestBoards[r.nextInt(bestBoards.length)].encode());
}

void _collect(int seconds, String path) {
  final r = Random(DateTime.now().microsecondsSinceEpoch);
  final pool = <String, Map<String, Object>>{};
  final file = File(path);
  if (file.existsSync()) {
    for (final e in (jsonDecode(file.readAsStringSync()) as List)) {
      final m = (e as Map).cast<String, Object>();
      pool[m['p']! as String] = m;
    }
  }
  final sw = Stopwatch()..start();
  var tried = 0;
  while (sw.elapsed.inSeconds < seconds) {
    tried++;
    // Hard ponds need many logs; easy ones are plentiful anyway.
    final logs = r.nextDouble() < 0.2 ? 3 + r.nextInt(6) : 9 + r.nextInt(5);
    final rocks = r.nextDouble() < 0.3 ? 1 + r.nextInt(2) : 0;
    final s = _randomLayout(r, logs, rocks);
    if (s == null) continue;
    final res = _hardest(BoatBoard.parse(s), r);
    if (res == null) continue;
    final (d, p) = res;
    pool.putIfAbsent(p, () => {'p': p, 'd': d, 'n': logs, 'x': rocks});
    if (tried % 500 == 0) {
      final top = pool.values.map((e) => e['d']! as int).fold(0, max);
      stdout.writeln('tried $tried, pool ${pool.length}, hardest $top');
    }
  }
  file.writeAsStringSync(jsonEncode(pool.values.toList()));
  final hist = <int, int>{};
  for (final e in pool.values) {
    hist.update(e['d']! as int, (v) => v + 1, ifAbsent: () => 1);
  }
  final keys = hist.keys.toList()..sort();
  stdout.writeln(
    'distribution: ${[for (final k in keys) '$k:${hist[k]}'].join(' ')}',
  );
}

/// Minimum slides wanted for each level, 1-based.
int _target(int level) {
  const ramp = <int>[
    // Rain Puddle 1-12: learn to slide.
    1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7,
    // Lily Pond 13-24.
    7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13,
    // Willow Bend 25-36.
    13, 14, 14, 15, 15, 16, 16, 17, 17, 18, 18, 19,
    // Lantern Lake 37-48.
    19, 20, 20, 21, 21, 22, 22, 23, 23, 24, 25, 26,
    // Moon Harbour 49-60.
    26, 27, 28, 29, 30, 31, 32, 33, 34, 36, 38, 44,
  ];
  return ramp[level - 1];
}

void _select(String path) {
  final pool = [
    for (final e in (jsonDecode(File(path).readAsStringSync()) as List))
      (e as Map).cast<String, Object>(),
  ];
  final byDist = <int, List<Map<String, Object>>>{};
  for (final e in pool) {
    byDist.putIfAbsent(e['d']! as int, () => []).add(e);
  }
  final r = Random(7);
  for (final l in byDist.values) {
    l.shuffle(r);
  }
  final used = <String>{};
  final out = <(String, int)>[];
  for (var level = 1; level <= 60; level++) {
    final want = _target(level);
    // Early levels: fewest logs, so the pond stays readable.
    Map<String, Object>? pick;
    for (var d = want; d >= 1 && pick == null; d--) {
      final options = (byDist[d] ?? [])
          .where((e) => !used.contains(e['p']))
          .toList();
      if (options.isEmpty) continue;
      if (level <= 12) {
        options.sort((a, b) => (a['n']! as int).compareTo(b['n']! as int));
      }
      // Rocks only from Lantern Lake on.
      final noRock = options.where((e) => e['x'] == 0).toList();
      final rock = options.where((e) => e['x'] != 0).toList();
      if (level < 37 && noRock.isNotEmpty) {
        pick = noRock.first;
      } else if (level >= 37 && level % 3 == 1 && rock.isNotEmpty) {
        pick = rock.first;
      } else {
        pick = options.first;
      }
    }
    if (pick == null) throw StateError('no puzzle for level $level');
    used.add(pick['p']! as String);
    // Double check with the in-app solver.
    final sol = BoatBoard.parse(pick['p']! as String).solve();
    if (sol == null || sol.length != pick['d']) {
      throw StateError('solver disagrees on level $level');
    }
    out.add((pick['p']! as String, sol.length));
  }
  final b = StringBuffer()
    ..writeln(
      '// GENERATED by tools/gen_paper_boats.dart. Do not edit by hand.',
    )
    ..writeln('//')
    ..writeln('// Each level: 36 cells row by row. `.` water, `A` boat, other')
    ..writeln('// letters logs, `x` rock. The number is the fewest slides.')
    ..writeln()
    ..writeln('const List<(String, int)> paperBoatsLevels = [');
  for (var i = 0; i < out.length; i++) {
    b.writeln("  ('${out[i].$1}', ${out[i].$2}), // ${i + 1}");
  }
  b.writeln('];');
  File('lib/features/games/paper_boats/levels_data.dart')
      .writeAsStringSync(b.toString());
  stdout.writeln([for (final o in out) o.$2].join(' '));
}
