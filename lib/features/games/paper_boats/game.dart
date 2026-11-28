import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:calmcorner/core/audio/audio_service.dart';
import 'package:calmcorner/core/haptics/haptic_service.dart';
import 'package:calmcorner/features/levels/level_game.dart';
import 'package:calmcorner/features/levels/level_tools.dart';

import 'levels.dart';

/// Colours for the pond.
class PondPalette {
  const PondPalette({
    required this.waterTop,
    required this.waterBottom,
    required this.ripple,
    required this.deck,
    required this.deckDark,
    required this.deckLine,
    required this.woods,
    required this.bark,
    required this.ring,
    required this.rock,
    required this.rockLight,
    required this.paper,
    required this.paperFold,
    required this.shadow,
  });

  final Color waterTop;
  final Color waterBottom;
  final Color ripple;
  final Color deck;
  final Color deckDark;
  final Color deckLine;
  final List<Color> woods;
  final Color bark;
  final Color ring;
  final Color rock;
  final Color rockLight;
  final Color paper;
  final Color paperFold;
  final Color shadow;

  static const light = PondPalette(
    waterTop: Color(0xFF9ED6E3),
    waterBottom: Color(0xFF5FAFC8),
    ripple: Color(0xFFE3F6FA),
    deck: Color(0xFFD9B48A),
    deckDark: Color(0xFFB98D63),
    deckLine: Color(0xFFA77B53),
    woods: [
      Color(0xFFC98F5E),
      Color(0xFFB57A4D),
      Color(0xFFD7A275),
      Color(0xFFA9724A),
      Color(0xFFCB9A6A),
    ],
    bark: Color(0xFF7F5233),
    ring: Color(0xFFF0D3A8),
    rock: Color(0xFF8E96A0),
    rockLight: Color(0xFFB9C0C8),
    paper: Color(0xFFFFFCF4),
    paperFold: Color(0xFFDCD6C8),
    shadow: Color(0xFF2E6A80),
  );

  static const dark = PondPalette(
    waterTop: Color(0xFF2C4F6B),
    waterBottom: Color(0xFF1C3550),
    ripple: Color(0xFF7FA9C6),
    deck: Color(0xFF6B5446),
    deckDark: Color(0xFF4E3C33),
    deckLine: Color(0xFF3F3029),
    woods: [
      Color(0xFF9C6D4C),
      Color(0xFF8A5E40),
      Color(0xFFAA7C58),
      Color(0xFF7F563A),
      Color(0xFFA0744F),
    ],
    bark: Color(0xFF5A3A26),
    ring: Color(0xFFCFAF86),
    rock: Color(0xFF6A7280),
    rockLight: Color(0xFF8C95A3),
    paper: Color(0xFFF2EEE4),
    paperFold: Color(0xFFC3BDB0),
    shadow: Color(0xFF0E1E2E),
  );
}

class PaperBoatsLevel extends StatefulWidget {
  const PaperBoatsLevel({required this.host, required this.tint, super.key});

  final LevelHost host;
  final Color tint;

  @override
  State<PaperBoatsLevel> createState() => _PaperBoatsLevelState();
}

class _PaperBoatsLevelState extends State<PaperBoatsLevel>
    with SingleTickerProviderStateMixin {
  late final BoatBoard _b = PaperBoatsLevels.build(widget.host.level);
  late final int _fewest = PaperBoatsLevels.fewest(widget.host.level);

  /// Drawn position of each piece in cells (x, y of its top-left).
  late final List<Offset> _vis = [
    for (var i = 0; i < _b.pieces.length; i++) _cellOffset(_b.positions[i]),
  ];
  final List<BoatMove> _history = [];
  final _repaint = ValueNotifier<int>(0);
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  double _time = 0;

  int? _drag;
  Offset _dragStart = Offset.zero;
  int _dragBack = 0;
  int _dragFwd = 0;
  double _dragOffset = 0;

  int? _hintPiece;
  double _hintT = 0;
  bool _thinking = false;

  bool _solved = false;
  double _sail = 0;
  final List<PondRipple> _ripples = [];

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  static Offset _cellOffset(int cell) => Offset(
    (cell % BoatBoard.size).toDouble(),
    (cell ~/ BoatBoard.size).toDouble(),
  );

  Offset _target(int i) {
    final base = _cellOffset(_b.positions[i]);
    if (i != _drag) return base;
    final p = _b.pieces[i];
    return base +
        (p.horizontal ? Offset(_dragOffset, 0) : Offset(0, _dragOffset));
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    _time += dt;
    final k = 1 - math.exp(-dt * (widget.host.reduceMotion ? 40 : 18));
    for (var i = 0; i < _vis.length; i++) {
      final t = _target(i);
      _vis[i] = i == _drag
          ? Offset.lerp(_vis[i], t, 0.6)!
          : Offset.lerp(_vis[i], t, k)!;
      if ((_vis[i] - t).distance < 0.002) _vis[i] = t;
    }
    if (_solved) {
      _sail = math.min(
        1.0,
        _sail + dt * (widget.host.reduceMotion ? 1.2 : 0.55),
      );
    }
    if (_hintPiece != null) {
      _hintT += dt;
      if (_hintT > 1.8) _hintPiece = null;
    }
    for (final r in _ripples) {
      r.age += dt;
    }
    _ripples.removeWhere((r) => r.age > 1.6);
    _repaint.value++;
  }

  // Input ------------------------------------------------------------------

  int? _pieceAt(Offset cell) {
    final x = cell.dx.floor(), y = cell.dy.floor();
    if (x < 0 || y < 0 || x >= BoatBoard.size || y >= BoatBoard.size) {
      return null;
    }
    final i = _b.occupancy()[y * BoatBoard.size + x];
    if (i < 0 || _b.pieces[i].fixed) return null;
    return i;
  }

  void _panStart(Offset cell) {
    if (_solved || _thinking) return;
    final i = _pieceAt(cell);
    if (i == null) return;
    final (back, fwd) = _b.range(i);
    _drag = i;
    _dragStart = cell;
    _dragBack = back;
    _dragFwd = fwd;
    _dragOffset = 0;
    _hintPiece = null;
    widget.host.haptics.fire(HapticEvent.uiTap);
  }

  void _panUpdate(Offset cell) {
    final i = _drag;
    if (i == null) return;
    final d = cell - _dragStart;
    final along = _b.pieces[i].horizontal ? d.dx : d.dy;
    // A little give past the ends so a blocked log feels blocked, not stuck.
    final lo = -_dragBack.toDouble(), hi = _dragFwd.toDouble();
    double soft(double v) {
      if (v < lo) return lo - (1 - math.exp((v - lo) * 2)) * 0.08;
      if (v > hi) return hi + (1 - math.exp((hi - v) * 2)) * 0.08;
      return v;
    }

    _dragOffset = soft(along);
  }

  void _panEnd() {
    final i = _drag;
    if (i == null) return;
    final steps = _dragOffset.round().clamp(-_dragBack, _dragFwd);
    _drag = null;
    _dragOffset = 0;
    if (steps == 0) {
      setState(() {});
      return;
    }
    final p = _b.pieces[i];
    final from = _b.positions[i];
    final to = from + steps * (p.horizontal ? 1 : BoatBoard.size);
    _commit(BoatMove(i, from, to));
  }

  void _commit(BoatMove m, {bool fromHint = false}) {
    _b.apply(m);
    _history.add(m);
    final p = _b.pieces[m.piece];
    final end =
        _cellOffset(m.to) +
        (p.horizontal ? Offset(p.length / 2, 0.5) : Offset(0.5, p.length / 2));
    _ripples.add(PondRipple(end));
    widget.host.audio.play(
      SoundId.stonePlace,
      volume: 0.3,
      rate: p.isBoat ? 1.15 : 0.8 + (m.piece % 4) * 0.05,
    );
    widget.host.haptics.fire(HapticEvent.stonePlace);
    if (!fromHint && _history.length % 3 == 0) {
      widget.host.audio.play(SoundId.waterDrop, volume: 0.18);
    }
    if (_b.isSolved) {
      _solved = true;
      Future<void>.delayed(const Duration(milliseconds: 250), () {
        if (!mounted) return;
        widget.host.audio.play(SoundId.completeSoft, volume: 0.5);
        widget.host.haptics.fire(HapticEvent.completeSoft);
      });
      Future<void>.delayed(
        Duration(milliseconds: widget.host.reduceMotion ? 900 : 1900),
        () {
          if (!mounted) return;
          final n = _history.length;
          final slides = n == 1 ? '1 slide' : '$n slides';
          widget.host.onSolved(
            note: n <= _fewest
                ? 'Sailed out in $slides, the fewest possible.'
                : 'Sailed out in $slides.',
          );
        },
      );
    }
    setState(() {});
  }

  void _undo() {
    if (_solved || _history.isEmpty || _drag != null) return;
    final m = _history.removeLast();
    _b.positions[m.piece] = m.from;
    _hintPiece = null;
    widget.host.audio.play(SoundId.uiBack, volume: 0.35);
    setState(() {});
  }

  Future<void> _hint() async {
    if (_solved || _thinking || _drag != null) return;
    setState(() => _thinking = true);
    // Let the button press draw before the search.
    await Future<void>.delayed(const Duration(milliseconds: 16));
    final path = _b.solve();
    if (!mounted) return;
    setState(() => _thinking = false);
    if (path == null || path.isEmpty) return;
    widget.host.audio.play(SoundId.windChime2, volume: 0.4);
    _hintPiece = path.first.piece;
    _hintT = 0;
    _commit(path.first, fromHint: true);
  }

  // Layout -----------------------------------------------------------------

  Rect _boardRect(Size size) {
    const n = BoatBoard.size;
    // Room for the wooden deck around the pond (0.35 tile each side).
    final tile = math.min(
      76.0,
      math.min(size.width / (n + 0.9), size.height / (n + 0.9)),
    );
    final w = tile * n;
    return Rect.fromLTWH((size.width - w) / 2, (size.height - w) / 2, w, w);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final palette = dark ? PondPalette.dark : PondPalette.light;
    final slides = _history.length;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(colors.surface, palette.waterTop, dark ? 0.25 : 0.4)!,
            colors.surface,
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 64),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final size = Size(box.maxWidth, box.maxHeight);
                  final board = _boardRect(size);
                  final tile = board.width / BoatBoard.size;
                  Offset toCell(Offset local) => (local - board.topLeft) / tile;
                  return Semantics(
                    label:
                        'Pond. Slide the logs to let the paper boat '
                        'float out of the gap on the right.',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (d) => _panStart(toCell(d.localPosition)),
                      onPanUpdate: (d) => _panUpdate(toCell(d.localPosition)),
                      onPanEnd: (_) => _panEnd(),
                      onPanCancel: _panEnd,
                      child: CustomPaint(
                        size: size,
                        painter: PondPainter(
                          board: _b,
                          rect: board,
                          vis: _vis,
                          time: () => _time,
                          sail: () => _sail,
                          hintPiece: () => _hintPiece,
                          hintT: () => _hintT,
                          dragging: () => _drag,
                          ripples: _ripples,
                          palette: palette,
                          tint: widget.tint,
                          still: widget.host.reduceMotion,
                          repaint: _repaint,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _solved
                  ? 'The little boat is on its way.'
                  : slides == 0
                  ? 'Drag a log along its length.'
                  : '$slides ${slides == 1 ? 'slide' : 'slides'} · fewest is $_fewest',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: LevelToolbar(
                children: [
                  LevelToolButton(
                    icon: Icons.undo_rounded,
                    label: 'Undo',
                    enabled: !_solved && _history.isNotEmpty,
                    onTap: _undo,
                  ),
                  LevelToolButton(
                    icon: Icons.lightbulb_outline_rounded,
                    label: 'Hint',
                    enabled: !_solved && !_thinking,
                    onTap: _hint,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PondRipple {
  PondRipple(this.at);
  final Offset at; // in cells
  double age = 0;
}

/// Draws the pond, the logs and the paper boat. Also used for the thumbnail
/// with fixed values.
class PondPainter extends CustomPainter {
  PondPainter({
    required this.board,
    required this.rect,
    required this.vis,
    required this.time,
    required this.sail,
    required this.hintPiece,
    required this.hintT,
    required this.dragging,
    required this.ripples,
    required this.palette,
    required this.tint,
    required this.still,
    super.repaint,
  });

  final BoatBoard board;
  final Rect rect;
  final List<Offset> vis;
  final double Function() time;
  final double Function() sail;
  final int? Function() hintPiece;
  final double Function() hintT;
  final int? Function() dragging;
  final List<PondRipple> ripples;
  final PondPalette palette;
  final Color tint;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    const n = BoatBoard.size;
    final t = rect.width / n;
    final now = still ? 0.0 : time();
    final deckW = t * 0.38;

    // Stream leading away from the exit gap, drawn first so the deck
    // overlaps its edges.
    final exitTop = rect.top + BoatBoard.exitRow * t;
    final stream = Rect.fromLTRB(
      rect.right,
      exitTop,
      size.width + 4,
      exitTop + t,
    );
    canvas.drawRect(
      stream,
      Paint()
        ..shader = LinearGradient(
          colors: [palette.waterBottom, palette.waterTop.withValues(alpha: 0)],
        ).createShader(stream),
    );

    // Wooden deck around the pond.
    final outer = RRect.fromRectAndRadius(
      rect.inflate(deckW),
      Radius.circular(t * 0.45),
    );
    canvas.drawRRect(
      outer.shift(Offset(0, t * 0.08)),
      Paint()..color = palette.shadow.withValues(alpha: 0.25),
    );
    canvas.drawRRect(outer, Paint()..color = palette.deck);
    final plank = Paint()
      ..color = palette.deckLine.withValues(alpha: 0.5)
      ..strokeWidth = 1.2;
    for (var k = 1; k < n * 2; k++) {
      final x = rect.left - deckW + k * (rect.width + deckW * 2) / (n * 2);
      canvas.drawLine(Offset(x, outer.top + 3), Offset(x, rect.top - 2), plank);
      canvas.drawLine(
        Offset(x, rect.bottom + 2),
        Offset(x, outer.bottom - 3),
        plank,
      );
    }

    // Water.
    final pond = RRect.fromRectAndRadius(rect, Radius.circular(t * 0.22));
    canvas.drawRRect(
      pond,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.waterTop, palette.waterBottom],
        ).createShader(rect),
    );
    // Gap in the deck where the boat leaves.
    canvas.drawRect(
      Rect.fromLTRB(
        rect.right - t * 0.3,
        exitTop,
        outer.right + 1,
        exitTop + t,
      ),
      Paint()..color = palette.waterBottom,
    );
    for (final dy in [0.0, t]) {
      canvas.drawLine(
        Offset(rect.right, exitTop + dy),
        Offset(outer.right, exitTop + dy),
        Paint()
          ..color = palette.deckDark
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(rect.left, rect.top, size.width + 4, rect.bottom),
        Radius.circular(t * 0.22),
      ),
    );
    _paintWaterLife(canvas, t, now);
    for (final r in ripples) {
      final f = r.age / 1.6;
      canvas.drawCircle(
        rect.topLeft + r.at * t,
        t * (0.3 + f * 0.9),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = palette.ripple.withValues(alpha: 0.6 * (1 - f)),
      );
    }

    final drag = dragging();
    final hint = hintPiece();
    for (var i = board.pieces.length - 1; i >= 0; i--) {
      final p = board.pieces[i];
      var o = vis[i];
      if (p.isBoat) o += Offset(sail() * sail() * (n - 2 + 3.0), 0);
      final bob = still || p.fixed
          ? 0.0
          : math.sin(now * 1.4 + i * 1.7) * t * 0.015;
      final r = Rect.fromLTWH(
        rect.left + o.dx * t,
        rect.top + o.dy * t + bob,
        (p.horizontal ? p.length : 1) * t,
        (p.horizontal ? 1 : p.length) * t,
      );
      if (p.fixed) {
        _paintRock(canvas, r, i);
      } else if (p.isBoat) {
        _paintBoat(canvas, r, now, lifted: drag == i);
      } else {
        _paintLog(canvas, r, p, i, lifted: drag == i);
      }
      if (hint == i) {
        final a = (1 - hintT() / 1.8).clamp(0.0, 1.0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            r.deflate(t * 0.04),
            Radius.circular(t * 0.3),
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0xFFFFC85A).withValues(alpha: a),
        );
      }
    }
    canvas.restore();
  }

  void _paintWaterLife(Canvas canvas, double t, double now) {
    // Slow light glints drifting across the water.
    final rng = math.Random(board.pieces.length * 13 + board.positions.first);
    final glint = Paint()
      ..color = palette.ripple.withValues(alpha: 0.35)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var k = 0; k < 14; k++) {
      final x = rng.nextDouble();
      final y = rng.nextDouble();
      final speed = 0.01 + rng.nextDouble() * 0.015;
      final px = rect.left + ((x + now * speed) % 1.0) * rect.width;
      final py = rect.top + y * rect.height + math.sin(now * 0.8 + k) * 3;
      final len = t * (0.12 + rng.nextDouble() * 0.15);
      canvas.drawLine(Offset(px, py), Offset(px + len, py), glint);
    }
  }

  void _paintLog(
    Canvas canvas,
    Rect r,
    BoatPiece p,
    int i, {
    required bool lifted,
  }) {
    final t = rect.width / BoatBoard.size;
    final inset = t * 0.09;
    final body = r.deflate(inset);
    final radius = Radius.circular(t * 0.32);
    final rr = RRect.fromRectAndRadius(body, radius);
    final lift = lifted ? t * 0.06 : 0.0;
    canvas.drawRRect(
      rr.shift(Offset(0, t * 0.07 + lift)),
      Paint()..color = palette.shadow.withValues(alpha: lifted ? 0.32 : 0.22),
    );
    final top = rr.shift(Offset(0, -lift));
    final wood = palette.woods[i % palette.woods.length];
    canvas.drawRRect(
      top,
      Paint()
        ..shader = LinearGradient(
          begin: p.horizontal ? Alignment.topCenter : Alignment.centerLeft,
          end: p.horizontal ? Alignment.bottomCenter : Alignment.centerRight,
          colors: [
            Color.lerp(wood, Colors.white, 0.18)!,
            wood,
            Color.lerp(wood, palette.bark, 0.35)!,
          ],
          stops: const [0, 0.5, 1],
        ).createShader(top.outerRect),
    );
    // Bark grain along the log.
    final grain = Paint()
      ..color = palette.bark.withValues(alpha: 0.35)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final b = top.outerRect;
    final rng = math.Random(i * 97);
    for (var k = 0; k < 3; k++) {
      final f = 0.28 + k * 0.22 + rng.nextDouble() * 0.06;
      final s0 = 0.18 + rng.nextDouble() * 0.15;
      final s1 = 0.62 + rng.nextDouble() * 0.2;
      if (p.horizontal) {
        final y = b.top + b.height * f;
        canvas.drawLine(
          Offset(b.left + b.width * s0, y),
          Offset(b.left + b.width * s1, y),
          grain,
        );
      } else {
        final x = b.left + b.width * f;
        canvas.drawLine(
          Offset(x, b.top + b.height * s0),
          Offset(x, b.top + b.height * s1),
          grain,
        );
      }
    }
    // Cut end with rings.
    final endC = p.horizontal
        ? Offset(b.right - b.height * 0.42, b.center.dy)
        : Offset(b.center.dx, b.bottom - b.width * 0.42);
    final er = (p.horizontal ? b.height : b.width) * 0.3;
    canvas.drawCircle(endC, er, Paint()..color = palette.ring);
    canvas.drawCircle(
      endC,
      er * 0.6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = palette.bark.withValues(alpha: 0.45),
    );
    canvas.drawCircle(
      endC,
      er * 0.18,
      Paint()..color = palette.bark.withValues(alpha: 0.5),
    );
  }

  void _paintRock(Canvas canvas, Rect r, int i) {
    final t = rect.width / BoatBoard.size;
    final c = r.center;
    final path = Path();
    final rng = math.Random(i * 31 + 5);
    const k = 9;
    for (var j = 0; j <= k; j++) {
      final a = j / k * 2 * math.pi;
      final rad = t * (0.36 + rng.nextDouble() * 0.06);
      final pt = c + Offset(math.cos(a) * rad, math.sin(a) * rad * 0.85);
      j == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    canvas.drawPath(
      path.shift(Offset(0, t * 0.06)),
      Paint()..color = palette.shadow.withValues(alpha: 0.3),
    );
    canvas.drawPath(path, Paint()..color = palette.rock);
    canvas.drawOval(
      Rect.fromCenter(
        center: c + Offset(-t * 0.08, -t * 0.1),
        width: t * 0.3,
        height: t * 0.18,
      ),
      Paint()..color = palette.rockLight,
    );
  }

  void _paintBoat(Canvas canvas, Rect r, double now, {required bool lifted}) {
    final t = rect.width / BoatBoard.size;
    final b = r.deflate(t * 0.06);
    final lift = lifted ? t * 0.05 : 0.0;
    final rock = still ? 0.0 : math.sin(now * 1.8) * 0.025;

    // Soft halo so the boat always stands out from the logs.
    canvas.drawOval(
      Rect.fromCenter(
        center: b.center + Offset(0, t * 0.22),
        width: b.width * 0.95,
        height: t * 0.36,
      ),
      Paint()..color = palette.ripple.withValues(alpha: 0.45),
    );

    canvas.save();
    canvas.translate(b.center.dx, b.center.dy - lift);
    canvas.rotate(rock);
    final w = b.width, h = b.height;
    // Hull.
    final hull = Path()
      ..moveTo(-w * 0.48, h * 0.05)
      ..lineTo(w * 0.48, h * 0.05)
      ..lineTo(w * 0.32, h * 0.34)
      ..lineTo(-w * 0.32, h * 0.34)
      ..close();
    canvas.drawPath(
      hull.shift(Offset(0, t * 0.05)),
      Paint()..color = palette.shadow.withValues(alpha: 0.25),
    );
    canvas.drawPath(hull, Paint()..color = palette.paper);
    // Fold lines.
    final fold = Paint()
      ..color = palette.paperFold
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(-w * 0.32, h * 0.2),
      Offset(w * 0.32, h * 0.2),
      fold,
    );
    canvas.drawPath(hull, fold);
    // Sail: a folded paper triangle in the chapter colour.
    final sail = Path()
      ..moveTo(-w * 0.22, h * 0.05)
      ..lineTo(w * 0.02, -h * 0.4)
      ..lineTo(w * 0.24, h * 0.05)
      ..close();
    canvas.drawPath(
      sail,
      Paint()..color = Color.lerp(palette.paper, tint, 0.55)!,
    );
    final half = Path()
      ..moveTo(w * 0.02, -h * 0.4)
      ..lineTo(w * 0.24, h * 0.05)
      ..lineTo(w * 0.02, h * 0.05)
      ..close();
    canvas.drawPath(
      half,
      Paint()..color = Color.lerp(palette.paper, tint, 0.8)!,
    );
    canvas.drawPath(sail, fold);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PondPainter old) =>
      old.rect != rect ||
      old.palette != palette ||
      old.tint != tint ||
      old.board != board;
}
