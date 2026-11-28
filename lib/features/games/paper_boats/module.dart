import 'package:flutter/material.dart';

import 'package:calmcorner/features/levels/level_game.dart';

import 'game.dart';
import 'levels.dart';

class PaperBoatsModule extends LevelGameModule {
  @override
  String get id => 'paper_boats';

  @override
  String get title => 'Paper Boats';

  @override
  String get tagline =>
      'Nudge the floating logs and let the little boat sail home.';

  @override
  String get howToPlay =>
      'Drag a log along its length to slide it. Logs can only move the way '
      'they point, and rocks never move. Clear a path so the paper boat can '
      'float out through the gap on the right.\n\n'
      'Undo takes back a slide. Hint makes the next best slide for you.';

  @override
  IconData get icon => Icons.sailing_rounded;

  @override
  List<Color> get gradient => const [Color(0xFF9ED6E3), Color(0xFF4F8FB8)];

  @override
  List<LevelChapter> get chapters => const [
    LevelChapter(
      name: 'Rain Puddle',
      first: 1,
      last: 12,
      tint: Color(0xFFF4A6B8),
    ),
    LevelChapter(
      name: 'Lily Pond',
      first: 13,
      last: 24,
      tint: Color(0xFF8FD18A),
    ),
    LevelChapter(
      name: 'Willow Bend',
      first: 25,
      last: 36,
      tint: Color(0xFFF6C26B),
    ),
    LevelChapter(
      name: 'Lantern Lake',
      first: 37,
      last: 48,
      tint: Color(0xFFEF8A7A),
    ),
    LevelChapter(
      name: 'Moon Harbour',
      first: 49,
      last: 60,
      tint: Color(0xFFB79DF2),
    ),
  ];

  @override
  int get levelCount => PaperBoatsLevels.levelCount;

  @override
  Widget buildThumbnail(BuildContext context) => const _Thumb();

  @override
  Widget buildLevel(BuildContext context, LevelHost host) =>
      PaperBoatsLevel(host: host, tint: chapterOf(host.level).tint);
}

class _Thumb extends StatelessWidget {
  const _Thumb();

  static final BoatBoard _demo = BoatBoard.parse(
    'BB..C.'
    '...DC.'
    'AA.D..'
    'E..D..'
    'E.FF..'
    '......',
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        final side = (size.shortestSide * 0.72).clamp(0.0, size.width * 0.7);
        final rect = Rect.fromCenter(
          center: size.center(Offset.zero),
          width: side,
          height: side,
        );
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFCFEFF5), Color(0xFF8CC7DA)],
            ),
          ),
          child: CustomPaint(
            size: size,
            painter: PondPainter(
              board: _demo,
              rect: rect,
              vis: [
                for (final p in _demo.positions)
                  Offset(
                    (p % BoatBoard.size).toDouble(),
                    (p ~/ BoatBoard.size).toDouble(),
                  ),
              ],
              time: () => 0,
              sail: () => 0,
              hintPiece: () => null,
              hintT: () => 0,
              dragging: () => null,
              ripples: const [],
              palette: dark ? PondPalette.dark : PondPalette.light,
              tint: const Color(0xFFF4A6B8),
              still: true,
            ),
          ),
        );
      },
    );
  }
}
