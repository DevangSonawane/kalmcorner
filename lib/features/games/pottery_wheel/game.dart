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

enum PotPhase { shaping, glazing, firing, done }

class PotteryWheelLevel extends StatefulWidget {
  const PotteryWheelLevel({required this.host, required this.tint, super.key});

  final LevelHost host;
  final Color tint;

  @override
  State<PotteryWheelLevel> createState() => _PotteryWheelLevelState();
}

class _PotteryWheelLevelState extends State<PotteryWheelLevel>
    with SingleTickerProviderStateMixin {
  late final PotLevel _level = PotLevels.build(widget.host.level);
  late final ClayEngine _engine = ClayEngine(_level);
  late final StudioPalette _palette = StudioPalette.chapters[_level.chapter];
  late final Ticker _ticker = createTicker(_tick);
  final _repaint = ValueNotifier<int>(0);
  final Map<int, Grab> _grabs = {};
  Duration _last = Duration.zero;

  PotPhase _phase = PotPhase.shaping;
  Color? _glaze;
  double _fired = 0;
  double _kiln = 0; // 0..1 glow during firing
  double _fireT = 0;
  double _intro = 2.2;
  int _shownMatch = 0;
  bool _shownPassing = false;
  bool _touched = false;
  double _tickGap = 0;
  CalmSoundHandle? _clayLoop;

  static const double _fireTime = 2.6;

  @visibleForTesting
  ClayEngine get debugEngine => _engine;

  @override
  void initState() {
    super.initState();
    _ticker.start();
    widget.host.audio.playAmbience(SoundId.wheelLoop, volume: 0.22);
    widget.host.audio.play(SoundId.clayLoop, volume: 0, loop: true).then((h) {
      if (!mounted) {
        if (h != null) widget.host.audio.fadeAndStop(h, Duration.zero);
        return;
      }
      _clayLoop = h;
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    final loop = _clayLoop;
    if (loop != null) {
      widget.host.audio.fadeAndStop(loop, const Duration(milliseconds: 150));
    }
    widget.host.audio.stopAmbience();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _engine.update(dt);
    final introBefore = _intro;
    _intro -= dt;

    final loop = _clayLoop;
    if (loop != null) {
      widget.host.audio.setVolume(loop, (_engine.effort * 0.6).clamp(0.0, 0.5));
    }
    _tickGap -= dt;
    if (_engine.effort > 0.15 && _tickGap <= 0) {
      widget.host.haptics.fire(HapticEvent.sandTick);
      _tickGap = 0.12;
    }

    for (final ev in _engine.events) {
      switch (ev) {
        case ClayEventType.touch:
          if (!_touched) setState(() => _touched = true);
        case ClayEventType.crossedPass:
          widget.host.audio.play(SoundId.completeSoft, volume: 0.5);
          widget.host.haptics.fire(HapticEvent.stageUp);
        case ClayEventType.droppedBelowPass:
          break;
      }
    }
    _engine.events.clear();

    if (_phase == PotPhase.firing) {
      _fireT += dt;
      final k = (_fireT / _fireTime).clamp(0.0, 1.0);
      _kiln = math.sin(k * math.pi);
      _fired = (0.6 + 0.4 * ((k - 0.35) / 0.3).clamp(0.0, 1.0));
      if (k >= 1) {
        _phase = PotPhase.done;
        widget.host.onSolved(note: _note());
      }
      setState(() {});
    }

    final m = (_engine.match * 100).round();
    if (m != _shownMatch || _engine.passing != _shownPassing || (introBefore > 0)) {
      setState(() {
        _shownMatch = m;
        _shownPassing = _engine.passing;
      });
    }
    _repaint.value++;
  }

  String _note() {
    final name = _level.target.name;
    return 'You made ${name[0].toUpperCase()}${name.substring(1)} · $_shownMatch% match.';
  }

  // -------------------------------------------------------------- actions

  void _startGlazing() {
    if (_phase != PotPhase.shaping || !_engine.passing) return;
    for (final g in _grabs.values) {
      _engine.release(g);
    }
    _grabs.clear();
    _engine.locked = true;
    widget.host.audio.play(SoundId.uiTap, volume: 0.6);
    setState(() => _phase = PotPhase.glazing);
  }

  void _backToShaping() {
    if (_phase != PotPhase.glazing) return;
    _engine.locked = false;
    setState(() {
      _phase = PotPhase.shaping;
      _glaze = null;
      _fired = 0;
    });
  }

  void _pickGlaze(Color c) {
    if (_phase != PotPhase.glazing) return;
    widget.host.audio.play(SoundId.glazeDip, volume: 0.7);
    widget.host.haptics.fire(HapticEvent.uiTap);
    setState(() {
      _glaze = c;
      _fired = 0.6;
    });
  }

  void _fire() {
    if (_phase != PotPhase.glazing || _glaze == null) return;
    widget.host.audio.play(SoundId.kilnFire, volume: 0.8);
    widget.host.haptics.fire(HapticEvent.bloom);
    setState(() {
      _phase = PotPhase.firing;
      _fireT = 0;
    });
  }

  // -------------------------------------------------------------- touches

  void _down(PointerDownEvent e) {
    if (_phase != PotPhase.shaping) return;
    final g = _engine.grab(e.localPosition);
    if (g != null) _grabs[e.pointer] = g;
  }

  void _move(PointerMoveEvent e) {
    final g = _grabs[e.pointer];
    if (g != null) _engine.drag(g, e.localPosition);
  }

  void _up(PointerEvent e) {
    final g = _grabs.remove(e.pointer);
    if (g != null) _engine.release(g);
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final look = PotLook(glaze: _glaze, fired: _fired, bands: _level.chapter >= 2);

    return Stack(
      children: [
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, box) {
              _engine.size = Size(box.maxWidth, box.maxHeight);
              return Semantics(
                label:
                    'Pottery wheel. Drag the sides of the clay in or out, '
                    'drag the top to raise it. Make ${_level.target.name}. '
                    '$_shownMatch percent match.',
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _down,
                  onPointerMove: _move,
                  onPointerUp: _up,
                  onPointerCancel: _up,
                  child: CustomPaint(
                    size: Size(box.maxWidth, box.maxHeight),
                    painter: WheelPainter(
                      engine: _engine,
                      palette: _palette,
                      dark: dark,
                      still: widget.host.reduceMotion,
                      look: look,
                      showTarget: _phase == PotPhase.shaping,
                      repaint: _repaint,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (_kiln > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, 0.1),
                    radius: 1.0,
                    colors: [
                      const Color(0xFFFFB347).withValues(alpha: 0.55 * _kiln),
                      const Color(0xFFE0582B).withValues(alpha: 0.4 * _kiln),
                      const Color(0xFF5A1E0E).withValues(alpha: 0.5 * _kiln),
                    ],
                  ),
                ),
              ),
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
                  name: _level.target.name,
                  match: _shownMatch,
                  pass: (_level.pass * 100).round(),
                  passing: _shownPassing,
                  tint: widget.tint,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 22,
          child: SafeArea(top: false, child: _bottom()),
        ),
        if (_intro > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Opacity(
                  opacity: (_intro / 0.4).clamp(0.0, 1.0),
                  child: RibbonBanner(
                    text: 'Make ${_level.target.name}',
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

  Widget _bottom() {
    switch (_phase) {
      case PotPhase.shaping:
        if (_shownPassing) {
          return Center(
            child: ChunkyButton(
              color: widget.tint,
              onPressed: _startGlazing,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.brush_rounded),
                  SizedBox(width: 8),
                  Text('GLAZE IT'),
                ],
              ),
            ),
          );
        }
        if (!_touched && _level.number <= 3) {
          return const IgnorePointer(
            child: _HintPill(
              text: 'Drag the sides of the clay in or out.\nDrag the top up to make it taller.',
            ),
          );
        }
        return const SizedBox.shrink();
      case PotPhase.glazing:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _HintPill(text: 'Pick a glaze'),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final c in _palette.glazes)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: _Swatch(
                      color: c,
                      selected: _glaze == c,
                      onTap: () => _pickGlaze(c),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ChunkyIconButton(
                  icon: Icons.undo_rounded,
                  tooltip: 'Keep shaping',
                  color: darken(widget.tint, 0.1),
                  onPressed: _backToShaping,
                ),
                const SizedBox(width: 12),
                ChunkyButton(
                  color: widget.tint,
                  onPressed: _glaze == null ? null : _fire,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.local_fire_department_rounded),
                      SizedBox(width: 8),
                      Text('FIRE IN KILN'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        );
      case PotPhase.firing:
      case PotPhase.done:
        return const SizedBox.shrink();
    }
  }
}

class _Hud extends StatelessWidget {
  const _Hud({
    required this.name,
    required this.match,
    required this.pass,
    required this.passing,
    required this.tint,
  });

  final String name;
  final int match;
  final int pass;
  final bool passing;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final p = (match / 100).clamp(0.0, 1.0);
    return Semantics(
      label: '$match percent match, $pass needed',
      child: Container(
        constraints: const BoxConstraints(maxWidth: 260),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: BoxDecoration(
          color: const Color(0xFF2B1A12).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Match $match%',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (context, box) => SizedBox(
                height: 10,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Stack(
                        children: [
                          Container(height: 10, color: Colors.white24),
                          FractionallySizedBox(
                            widthFactor: p,
                            child: Container(
                              height: 10,
                              color: passing ? const Color(0xFF8ED081) : lighten(tint, 0.15),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Where "good enough" starts.
                    Positioned(
                      left: box.maxWidth * pass / 100 - 1,
                      top: -3,
                      child: Container(width: 2, height: 16, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.selected, required this.onTap});
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Glaze',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: selected ? 52 : 44,
          height: selected ? 52 : 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: const Alignment(-0.35, -0.4),
              colors: [lighten(color, 0.25), color, darken(color, 0.2)],
            ),
            border: Border.all(color: Colors.white, width: selected ? 4 : 2),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 3))],
          ),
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
          color: const Color(0xFF2B1A12).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
