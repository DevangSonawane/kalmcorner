import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:calmcorner/core/audio/audio_service.dart';
import 'package:calmcorner/core/haptics/haptic_service.dart';
import 'package:calmcorner/core/widgets/game_ui.dart';
import 'package:calmcorner/features/levels/level_game.dart';

import 'engine.dart';
import 'levels.dart';
import 'painter.dart';

class OrchardSliceLevel extends StatefulWidget {
  const OrchardSliceLevel({
    required this.host,
    required this.tint,
    this.seed,
    super.key,
  });

  final LevelHost host;
  final Color tint;

  /// Fixed random seed (tests). Defaults to one per level.
  final int? seed;

  @override
  State<OrchardSliceLevel> createState() => _OrchardSliceLevelState();
}

class _OrchardSliceLevelState extends State<OrchardSliceLevel>
    with SingleTickerProviderStateMixin {
  late final SliceLevel _level = SliceLevels.build(widget.host.level);
  late final SliceEngine _engine = SliceEngine(_level, seed: widget.seed);
  late final Ticker _ticker = createTicker(_tick);
  final _repaint = ValueNotifier<int>(0);
  final List<BladePoint> _trail = [];
  Duration _last = Duration.zero;
  double _clock = 0;

  int? _pointer;
  Offset? _bladeAt;

  // What the HUD last showed, so it rebuilds only when something changes.
  int _shownProgress = 0;
  int _shownLives = 0;
  bool _showFail = false;
  int _sliceSound = 0;

  @override
  void initState() {
    super.initState();
    _shownLives = _engine.lives;
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _clock += dt;
    _engine.update(dt);
    _trail.removeWhere((p) => _clock - p.time > 0.14);
    _handleEvents();
    if (_engine.progress != _shownProgress || _engine.lives != _shownLives) {
      setState(() {
        _shownProgress = _engine.progress;
        _shownLives = _engine.lives;
      });
    }
    _repaint.value++;
  }

  void _handleEvents() {
    final audio = widget.host.audio;
    final haptics = widget.host.haptics;
    for (final e in _engine.events) {
      switch (e.type) {
        case SliceEventType.throwWave:
          audio.play(SoundId.throwWhoosh, volume: 0.35);
        case SliceEventType.slice:
          const ids = [SoundId.slice0, SoundId.slice1, SoundId.slice2];
          audio.play(
            ids[_sliceSound++ % 3],
            volume: 0.85,
            rate: 0.94 + (_sliceSound % 5) * 0.03,
          );
          haptics.fire(HapticEvent.popSmall);
        case SliceEventType.combo:
          audio.play(SoundId.sliceCombo, volume: 0.8);
          haptics.fire(HapticEvent.popMedium);
        case SliceEventType.miss:
          audio.play(SoundId.fruitDrop, volume: 0.8);
          haptics.fire(HapticEvent.invalid);
        case SliceEventType.bomb:
          audio.play(SoundId.bombBlast, volume: 0.9);
          haptics.fire(HapticEvent.popLarge);
        case SliceEventType.solved:
          _endSwipe();
          widget.host.onSolved(note: _note());
        case SliceEventType.failed:
          _endSwipe();
          Future<void>.delayed(const Duration(milliseconds: 1100), () {
            if (mounted) setState(() => _showFail = true);
          });
      }
    }
    _engine.events.clear();
  }

  String _note() {
    final parts = <String>['${_engine.sliced} fruits sliced'];
    if (_engine.bestCombo >= 3) parts.add('best combo ${_engine.bestCombo}');
    if (_engine.lives == _level.lives) parts.add('nothing dropped');
    return '${parts.join(' · ')}.';
  }

  // ---------------------------------------------------------------- blade

  void _down(PointerDownEvent e) {
    if (_pointer != null || _engine.over) return;
    _pointer = e.pointer;
    _bladeAt = e.localPosition;
    _trail
      ..clear()
      ..add(BladePoint(e.localPosition, _clock));
    _engine.startSwipe();
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    final from = _bladeAt;
    _bladeAt = e.localPosition;
    _trail.add(BladePoint(e.localPosition, _clock));
    if (_trail.length > 24) _trail.removeAt(0);
    if (from != null) _engine.slice(from, e.localPosition);
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _endSwipe();
  }

  void _endSwipe() {
    _pointer = null;
    _bladeAt = null;
    _engine.endSwipe();
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = dark ? TablePalette.dark : TablePalette.light;
    final introLeft = SliceEngine.introTime - _engine.time;

    return Stack(
      children: [
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, box) {
              _engine.size = Size(box.maxWidth, box.maxHeight);
              return Semantics(
                label:
                    'Fruit board. Swipe across fruits to slice them. '
                    '${_level.goalText}. Avoid the bombs.',
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _down,
                  onPointerMove: _move,
                  onPointerUp: _up,
                  onPointerCancel: _up,
                  child: CustomPaint(
                    size: Size(box.maxWidth, box.maxHeight),
                    painter: OrchardPainter(
                      engine: _engine,
                      trail: _trail,
                      palette: palette,
                      now: () => _clock,
                      still: widget.host.reduceMotion,
                      repaint: _repaint,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: IgnorePointer(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 70, 16, 0),
                child: _Hud(
                  level: _level,
                  progress: _shownProgress,
                  lives: _shownLives,
                  tint: widget.tint,
                ),
              ),
            ),
          ),
        ),
        if (introLeft > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Opacity(
                  opacity: (introLeft / 0.4).clamp(0.0, 1.0),
                  child: RibbonBanner(
                    text: SliceLevels.intro(_level),
                    color: widget.tint,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
          ),
        if (_showFail)
          Positioned.fill(
            child: _FailCard(
              reason: _engine.failed!,
              progress: _engine.progress,
              level: _level,
              tint: widget.tint,
              onRetry: widget.host.onRestart,
            ),
          ),
      ],
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud({
    required this.level,
    required this.progress,
    required this.lives,
    required this.tint,
  });

  final SliceLevel level;
  final int progress;
  final int lives;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final p = (progress / level.target).clamp(0.0, 1.0);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 240),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            decoration: BoxDecoration(
              color: const Color(0xFF2B1A0E).withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${math.min(progress, level.target)} / ${level.target} ${level.goalUnit}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Stack(
                    children: [
                      Container(height: 8, color: Colors.white24),
                      FractionallySizedBox(
                        widthFactor: p,
                        child: Container(height: 8, color: lighten(tint, 0.1)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF2B1A0E).withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Semantics(
            label: '$lives of ${level.lives} lives left',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < level.lives; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Icon(
                      i < lives
                          ? Icons.favorite_rounded
                          : Icons.heart_broken_rounded,
                      size: 24,
                      color: i < lives
                          ? const Color(0xFFFF4D5E)
                          : Colors.white38,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FailCard extends StatelessWidget {
  const _FailCard({
    required this.reason,
    required this.progress,
    required this.level,
    required this.tint,
    required this.onRetry,
  });

  final FailReason reason;
  final int progress;
  final SliceLevel level;
  final Color tint;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final title = reason == FailReason.bomb ? 'Boom!' : 'Out of lives';
    final sub = reason == FailReason.bomb
        ? 'You sliced a bomb.'
        : 'Too many fruits hit the floor.';
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => ColoredBox(
        color: Colors.black.withValues(alpha: 0.45 * t.clamp(0.0, 1.0)),
        child: Center(
          child: Transform.scale(scale: 0.7 + 0.3 * t, child: child),
        ),
      ),
      child: Container(
        width: math.min(MediaQuery.sizeOf(context).width - 40, 360),
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF5),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: tint, width: 5),
          boxShadow: [
            BoxShadow(color: darken(tint, 0.45), offset: const Offset(0, 8)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: darken(tint, 0.35),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              sub,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF6E6780),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$progress of ${level.target} ${level.goalUnit}',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF6E6780),
              ),
            ),
            const SizedBox(height: 20),
            ChunkyButton(
              color: tint,
              expand: true,
              onPressed: onRetry,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.replay_rounded),
                  SizedBox(width: 6),
                  Text('TRY AGAIN'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
