import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calmcorner/core/audio/audio_service_impl.dart';
import 'package:calmcorner/core/haptics/haptic_service_impl.dart';
import 'package:calmcorner/features/games/paper_boats/game.dart';
import 'package:calmcorner/features/levels/level_game.dart';

import '_capture.dart';

/// Renders Paper Boats ponds to build/visual/ for a human to look at.
void main() {
  for (final (level, dark) in [(1, false), (37, false), (60, true)]) {
    testWidgets('paper boats level $level ${dark ? 'dark' : 'light'}', (
      tester,
    ) async {
      final key = GlobalKey();
      tester.view.physicalSize = const Size(400 * 2, 820 * 2);
      tester.view.devicePixelRatio = 2;
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: ThemeData(
              brightness: dark ? Brightness.dark : Brightness.light,
            ),
            home: Scaffold(
              body: PaperBoatsLevel(
                tint: const Color(0xFFB79DF2),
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
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await capturePng(
        tester,
        key,
        'build/visual/paper_boats_$level${dark ? '_dark' : ''}.png',
      );
    });
  }
}
