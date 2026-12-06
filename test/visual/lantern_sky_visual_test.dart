import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calmcorner/core/audio/audio_service_impl.dart';
import 'package:calmcorner/core/haptics/haptic_service_impl.dart';
import 'package:calmcorner/features/games/lantern_sky/game.dart';
import 'package:calmcorner/features/games/lantern_sky/module.dart';
import 'package:calmcorner/features/levels/level_game.dart';

import '_capture.dart';

/// Renders Lantern Sky to build/visual/ for a human to look at.
void main() {
  testWidgets('lantern sky thumbnail', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 2, 200 * 2);
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: Builder(builder: (c) => LanternSkyModule().buildThumbnail(c)),
        ),
      ),
    );
    await capturePng(tester, key, 'build/visual/lantern_sky_thumb.png');
  });

  for (final (level, dark) in [(1, false), (20, false), (30, true), (44, false), (58, true)]) {
    testWidgets('lantern sky level $level ${dark ? 'dark' : 'light'}', (
      tester,
    ) async {
      final key = GlobalKey();
      final module = LanternSkyModule();
      tester.view.physicalSize = const Size(400 * 2, 820 * 2);
      tester.view.devicePixelRatio = 2;
      var solvedNote = '';
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              brightness: dark ? Brightness.dark : Brightness.light,
            ),
            home: Scaffold(
              body: LanternSkyLevel(
                tint: module.chapterOf(level).tint,
                host: LevelHost(
                  audio: SoloudAudioService(),
                  haptics: HapticServiceImpl(),
                  level: level,
                  reduceMotion: false,
                  onSolved: ({note}) => solvedNote = note ?? '',
                  onRestart: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      final suffix = '$level${dark ? '_dark' : ''}';
      await capturePng(tester, key, 'build/visual/lantern_sky_${suffix}_intro.png');

      // Hold one lantern, flick a few into the wind.
      for (final x in [70.0, 160.0, 250.0, 330.0]) {
        final g = await tester.startGesture(Offset(x, 720));
        await tester.pump(const Duration(milliseconds: 200));
        await g.moveTo(Offset(x + 10, 700));
        await g.up();
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
      final held = await tester.startGesture(const Offset(200, 730));
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await capturePng(tester, key, 'build/visual/lantern_sky_$suffix.png');
      await held.up();

      // Keep sending lanterns where they are needed until the sky is done.
      final state = tester.state(find.byType(LanternSkyLevel)) as dynamic;
      final engine = state.debugEngine;
      for (var round = 0; round < 80 && !engine.allLit; round++) {
        for (final s in engine.stars) {
          if (s.lit) continue;
          final Offset? at = engine.aimFor(s);
          if (at == null) continue;
          final g = await tester.startGesture(at);
          await g.up();
          break;
        }
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
      }
      expect(engine.allLit, isTrue);
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await capturePng(tester, key, 'build/visual/lantern_sky_${suffix}_done.png');
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(solvedNote, startsWith('You drew'));
    });
  }
}
