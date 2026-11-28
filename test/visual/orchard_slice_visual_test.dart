import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calmcorner/core/audio/audio_service_impl.dart';
import 'package:calmcorner/core/haptics/haptic_service_impl.dart';
import 'package:calmcorner/features/games/orchard_slice/fruit.dart';
import 'package:calmcorner/features/games/orchard_slice/game.dart';
import 'package:calmcorner/features/games/orchard_slice/module.dart';
import 'package:calmcorner/features/levels/level_game.dart';

import '_capture.dart';

/// Renders Orchard Slice to build/visual/ for a human to look at.
void main() {
  testWidgets('orchard slice fruit gallery', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(600 * 2, 520 * 2);
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: const ColoredBox(
          color: Color(0xFFC99460),
          child: CustomPaint(painter: _Gallery(), size: Size(600, 520)),
        ),
      ),
    );
    await capturePng(tester, key, 'build/visual/orchard_slice_gallery.png');
  });

  testWidgets('orchard slice thumbnail', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 2, 200 * 2);
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: Builder(builder: (c) => OrchardSliceModule().buildThumbnail(c)),
        ),
      ),
    );
    await capturePng(tester, key, 'build/visual/orchard_slice_thumb.png');
  });

  for (final (level, dark) in [(3, false), (30, false), (55, true)]) {
    testWidgets('orchard slice level $level ${dark ? 'dark' : 'light'}', (
      tester,
    ) async {
      final key = GlobalKey();
      tester.view.physicalSize = const Size(400 * 2, 820 * 2);
      tester.view.devicePixelRatio = 2;
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              brightness: dark ? Brightness.dark : Brightness.light,
            ),
            home: Scaffold(
              body: OrchardSliceLevel(
                tint: const Color(0xFFF2B630),
                host: LevelHost(
                  audio: SoloudAudioService(),
                  haptics: HapticServiceImpl(),
                  level: level,
                  reduceMotion: false,
                  onSolved: ({note}) {},
                  onRestart: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await capturePng(
        tester,
        key,
        'build/visual/orchard_slice_${level}_intro${dark ? '_dark' : ''}.png',
      );
      // Let fruit fly, then slash across the board.
      for (var i = 0; i < 60 * 4; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final g = await tester.startGesture(const Offset(10, 700));
      for (var i = 1; i <= 26; i++) {
        await g.moveTo(Offset(10 + i * 15.0, 700 - i * 22.0));
        await tester.pump(const Duration(milliseconds: 8));
      }
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await capturePng(
        tester,
        key,
        'build/visual/orchard_slice_$level${dark ? '_dark' : ''}.png',
      );
      await g.up();
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
  }
}

class _Gallery extends CustomPainter {
  const _Gallery();

  @override
  void paint(Canvas canvas, Size size) {
    const r = 34.0;
    final kinds = FruitKind.values;
    for (var i = 0; i < kinds.length; i++) {
      final col = i % 5;
      final row = i ~/ 5;
      final center = Offset(60 + col * 120.0, 70 + row * 240.0);
      final kr = r * kinds[i].size * 0.8;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      FruitArt.paintWhole(canvas, kinds[i], kr);
      canvas.restore();
      for (final side in const [-1, 1]) {
        canvas.save();
        canvas.translate(center.dx + side * 18, center.dy + 110 + side * 8);
        canvas.rotate(side * 0.25);
        FruitArt.paintHalf(canvas, kinds[i], kr, 0.3, side);
        canvas.restore();
      }
    }
    canvas.save();
    canvas.translate(size.width - 50, size.height - 40);
    FruitArt.paintBomb(canvas, 24, 0.3);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
