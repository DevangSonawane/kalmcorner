import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:calmcorner/core/audio/audio_service.dart';
import 'package:calmcorner/core/haptics/haptic_service.dart';
import 'package:calmcorner/core/widgets/game_ui.dart';
import 'package:calmcorner/features/levels/level_game.dart';

import 'engine.dart';
import 'levels.dart';
import 'painter.dart';

class LanternSkyLevel extends StatefulWidget {
  const LanternSkyLevel({required this.host, required this.tint, super.key});

  final LevelHost host;
  final Color tint;

  @override
  State<LanternSkyLevel> createState() => _LanternSkyLevelState();
}

class _Hold {
  _Hold(this.lantern, this.tracker);
  final Lantern lantern;
  final VelocityTracker tracker;
}

class _LanternSkyLevelState extends State<LanternSkyLevel>
    with SingleTickerProviderStateMixin {
  late final SkyLevel _level = SkyLevels.build(widget.host.level);
  late final SkyEngine _engine = SkyEngine(_level);
  late final Ticker _ticker = createTicker(_tick);
  final _repaint = ValueNotifier<int>(0);
  final Map<int, _Hold> _holds = {};
  Duration _last = Duration.zero;

  /// Intro banner time left (seconds).
  double _intro = 2.2;
  int _shownLit = 0;
  bool _showHint = true;

  @visibleForTesting
  SkyEngine get debugEngine => _engine;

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

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _engine.update(dt);
    final intro = _intro;
    _intro -= dt;
    _handleEvents();
    if (_engine.litCount != _shownLit || (intro > 0) != (_intro > 0)) {
      setState(() => _shownLit = _engine.litCount);
    } else if (_intro > 0) {
      setState(() {});
    }
    _repaint.value++;
  }

  void _handleEvents() {
    final audio = widget.host.audio;
    final haptics = widget.host.haptics;
    for (final e in _engine.events) {
      switch (e.type) {
        case SkyEventType.light:
          audio.play(SoundId.lanternLight, volume: 0.55);
          haptics.fire(HapticEvent.toggle);
        case SkyEventType.release:
          audio.play(SoundId.lanternRise, volume: 0.35);
          if (_showHint) setState(() => _showHint = false);
        case SkyEventType.star:
          const notes = [
            SoundId.star0,
            SoundId.star1,
            SoundId.star2,
            SoundId.star3,
            SoundId.star4,
          ];
          // Climb the scale as more stars light; past the top, an octave up.
          final i = e.index - 1;
          audio.play(
            notes[i % 5],
            volume: 0.75,
            rate: i >= 5 ? 1.5 : 1,
          );
          haptics.fire(HapticEvent.moteCatch);
        case SkyEventType.allLit:
          audio.play(SoundId.constellation, volume: 0.8);
          haptics.fire(HapticEvent.bloom);
          for (final h in _holds.values) {
            _engine.release(h.lantern, Offset.zero);
          }
          _holds.clear();
        case SkyEventType.solved:
          widget.host.onSolved(note: _note());
      }
    }
    _engine.events.clear();
  }

  String _note() {
    final n = _engine.released;
    final lanterns = n == 1 ? '1 lantern' : '$n lanterns';
    return 'You drew ${_level.name} with $lanterns.';
  }

  // -------------------------------------------------------------- touches

  void _down(PointerDownEvent e) {
    final l = _engine.grab(e.localPosition);
    if (l == null) return;
    final tracker = VelocityTracker.withKind(e.kind)
      ..addPosition(e.timeStamp, e.localPosition);
    _holds[e.pointer] = _Hold(l, tracker);
  }

  void _move(PointerMoveEvent e) {
    final h = _holds[e.pointer];
    if (h == null) return;
    h.tracker.addPosition(e.timeStamp, e.localPosition);
    _engine.drag(h.lantern, e.localPosition);
  }

  void _up(PointerUpEvent e) {
    final h = _holds.remove(e.pointer);
    if (h == null) return;
    h.tracker.addPosition(e.timeStamp, e.localPosition);
    _engine.release(h.lantern, h.tracker.getVelocity().pixelsPerSecond);
  }

  void _cancel(PointerCancelEvent e) {
    final h = _holds.remove(e.pointer);
    if (h != null) _engine.release(h.lantern, Offset.zero);
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = SkyPalette.chapters[_level.chapter];

    return Stack(
      children: [
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, box) {
              _engine.size = Size(box.maxWidth, box.maxHeight);
              return Semantics(
                label:
                    'Night sky over a lake. Touch the lake to light a lantern '
                    'and let go to send it up. ${_level.goalText}. '
                    '$_shownLit lit.',
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _down,
                  onPointerMove: _move,
                  onPointerUp: _up,
                  onPointerCancel: _cancel,
                  child: CustomPaint(
                    size: Size(box.maxWidth, box.maxHeight),
                    painter: SkyPainter(
                      engine: _engine,
                      palette: palette,
                      dark: dark,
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
                child: Align(
                  alignment: Alignment.topLeft,
                  child: _Hud(
                    lit: _shownLit,
                    total: _level.stars.length,
                    tint: widget.tint,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_showHint && _level.number <= 3)
          Positioned(
            left: 24,
            right: 24,
            bottom: 28,
            child: IgnorePointer(
              child: SafeArea(
                top: false,
                child: _HintPill(
                  text: _level.number == 1
                      ? 'Touch the lake to light a lantern, then let go'
                      : 'Flick up and sideways to steer',
                ),
              ),
            ),
          ),
        if (_intro > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Opacity(
                  opacity: (_intro / 0.4).clamp(0.0, 1.0),
                  child: RibbonBanner(
                    text: SkyLevels.intro(_level),
                    color: widget.tint,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud({required this.lit, required this.total, required this.tint});

  final int lit;
  final int total;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$lit of $total stars lit',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0F24).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < total; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Icon(
                  Icons.star_rounded,
                  size: 22,
                  color: i < lit ? const Color(0xFFFFD86B) : Colors.white24,
                ),
              ),
            const SizedBox(width: 8),
            Text(
              '$lit / $total',
              style: TextStyle(
                color: lighten(tint, 0.45),
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HintPill extends StatelessWidget {
  const _HintPill({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0F24).withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
