import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calmcorner/core/audio/audio_service_impl.dart';
import 'package:calmcorner/core/haptics/haptic_service_impl.dart';
import 'package:calmcorner/core/providers.dart';
import 'package:calmcorner/features/games/pottery_wheel/engine.dart';
import 'package:calmcorner/features/games/pottery_wheel/game.dart';
import 'package:calmcorner/features/games/pottery_wheel/module.dart';
import 'package:calmcorner/features/levels/level_game.dart';

import '_capture.dart';

/// Renders Pottery Wheel to build/visual/ for a human to look at.
void main() {
  testWidgets('pottery wheel thumbnail', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 2, 200 * 2);
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: Builder(builder: (c) => PotteryWheelModule().buildThumbnail(c)),
        ),
      ),
    );
    await capturePng(tester, key, 'build/visual/pottery_wheel_thumb.png');
  });

  for (final (level, dark) in [(1, false), (17, false), (30, false), (40, true), (55, true)]) {
    testWidgets('pottery wheel level $level ${dark ? 'dark' : 'light'}', (tester) async {
      final key = GlobalKey();
      final module = PotteryWheelModule();
      final audio = SoloudAudioService();
      final haptics = HapticServiceImpl();
      tester.view.physicalSize = const Size(400 * 2, 820 * 2);
      tester.view.devicePixelRatio = 2;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            audioServiceProvider.overrideWithValue(audio),
            hapticServiceProvider.overrideWithValue(haptics),
          ],
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
              home: Scaffold(
                body: PotteryWheelLevel(
                  tint: module.chapterOf(level).tint,
                  host: LevelHost(
                    audio: audio,
                    haptics: haptics,
                    level: level,
                    reduceMotion: false,
                    onSolved: ({note}) => noteOut(note),
                    onRestart: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final suffix = '$level${dark ? '_dark' : ''}';
      await capturePng(tester, key, 'build/visual/pottery_wheel_${suffix}_intro.png');

      final state = tester.state(find.byType(PotteryWheelLevel)) as dynamic;
      final ClayEngine e = state.debugEngine;
      final t = e.level.target;

      // Shape it with real drags, sweeping up the pot.
      Future<void> pull(double u, double radius, int side) async {
        final y = u * e.height;
        final from = e.toPx(side * e.radiusAt(y), y);
        final to = e.toPx(side * radius, y);
        final g = await tester.startGesture(from);
        for (var s = 1; s <= 6; s++) {
          await g.moveTo(Offset.lerp(from, to, s / 6)!);
          await tester.pump(const Duration(milliseconds: 16));
        }
        for (var s = 0; s < 14; s++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up();
      }

      for (var k = 0; k <= 10; k++) {
        final u = k / 10;
        await pull(u, t.radii[(u * (t.radii.length - 1)).round()], k.isEven ? 1 : -1);
        if (k == 5) {
          // Mid-shaping frame with a finger on the clay.
          final y = 0.3 * e.height;
          final g = await tester.startGesture(e.toPx(e.radiusAt(y), y));
          await tester.pump(const Duration(milliseconds: 50));
          await capturePng(tester, key, 'build/visual/pottery_wheel_$suffix.png');
          await g.up();
        }
      }
      for (var pass = 0; pass < 3 && !e.passing; pass++) {
        final g = await tester.startGesture(e.toPx(0, e.height));
        await g.moveTo(e.toPx(0, t.height));
        for (var s = 0; s < 40; s++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up();
        for (var k = 0; k <= 10; k++) {
          final u = k / 10;
          await pull(u, t.radii[(u * (t.radii.length - 1)).round()], k.isEven ? 1 : -1);
        }
      }
      await tester.pump(const Duration(milliseconds: 100));
      expect(e.passing, isTrue);
      await capturePng(tester, key, 'build/visual/pottery_wheel_${suffix}_shaped.png');

      await tester.tap(find.text('GLAZE IT'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.bySemanticsLabel('Glaze').at(level % 4));
      await tester.pump(const Duration(milliseconds: 300));
      await capturePng(tester, key, 'build/visual/pottery_wheel_${suffix}_glaze.png');
      await tester.tap(find.text('FIRE IN KILN'));
      for (var s = 0; s < 70; s++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await capturePng(tester, key, 'build/visual/pottery_wheel_${suffix}_kiln.png');
      for (var s = 0; s < 120; s++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await capturePng(tester, key, 'build/visual/pottery_wheel_${suffix}_done.png');
      expect(lastNote, startsWith('You made'));
    });
  }
}

String lastNote = '';
void noteOut(String? note) => lastNote = note ?? '';
