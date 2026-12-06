import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calmcorner/app/app.dart';
import 'package:calmcorner/core/providers.dart';
import 'package:calmcorner/core/persistence/prefs_store.dart';
import 'package:calmcorner/core/audio/audio_service_impl.dart';
import 'package:calmcorner/core/haptics/haptic_service_impl.dart';
import 'package:calmcorner/core/analytics/analytics_service.dart';
import 'package:calmcorner/core/monetization/ads_service.dart';
import 'package:calmcorner/core/monetization/purchase_service.dart';
import 'package:calmcorner/features/levels/level_game.dart';
import 'package:calmcorner/features/games/still_waters/module.dart';
import 'package:calmcorner/features/games/garden_streams/module.dart';
import 'package:calmcorner/features/games/clear_window/module.dart';
import 'package:calmcorner/features/games/paper_boats/module.dart';
import 'package:calmcorner/features/games/orchard_slice/module.dart';
import 'package:calmcorner/features/games/lantern_sky/module.dart';
import 'package:calmcorner/features/games/pottery_wheel/module.dart';
import 'package:calmcorner/features/games/lantern_sky/game.dart';
import 'package:calmcorner/features/games/pottery_wheel/game.dart';

Future<void> pumpApp(WidgetTester tester, Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final store = await PrefsStore.create();
  final purchases = FakePurchases();
  LevelGames.register(StillWatersModule());
  LevelGames.register(GardenStreamsModule());
  LevelGames.register(ClearWindowModule());
  LevelGames.register(PaperBoatsModule());
  LevelGames.register(OrchardSliceModule());
  LevelGames.register(LanternSkyModule());
  LevelGames.register(PotteryWheelModule());
  tester.view.physicalSize = const Size(400 * 3, 820 * 3);
  tester.view.devicePixelRatio = 3;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        prefsStoreProvider.overrideWithValue(store),
        audioServiceProvider.overrideWithValue(SoloudAudioService()),
        hapticServiceProvider.overrideWithValue(HapticServiceImpl()),
        analyticsProvider.overrideWithValue(NoopAnalytics()),
        adsProvider.overrideWithValue(NoopAds()),
        purchaseProvider.overrideWithValue(purchases),
        entitlementProvider.overrideWith((ref) => purchases.entitlement),
      ],
      child: const CalmCornerApp(),
    ),
  );
}

void main() {
  Future<void> passSplash(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('first run: splash -> onboarding -> home', (tester) async {
    await pumpApp(tester, {});
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Kalm Corner'), findsOneWidget); // splash wordmark
    await passSplash(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('NEXT'), findsOneWidget);

    await tester.tap(find.text('NEXT'));
    await passSplash(tester);
    expect(find.text('Play at your own pace'), findsOneWidget);
    await tester.tap(find.text('NEXT'));
    await passSplash(tester);
    expect(find.text('Make it yours'), findsOneWidget);

    // Turning vibration off is saved.
    await tester.tap(find.text('Vibration'));
    await tester.pump(const Duration(milliseconds: 100));
    final store = await PrefsStore.create();
    expect(store.getString('settings.haptics'), 'Off');

    await tester.tap(find.text("LET'S PLAY"));
    await passSplash(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Still Waters'), findsOneWidget);
    expect((await PrefsStore.create()).getBool('onboarding.done'), isTrue);
  });

  testWidgets('returning user: home -> level map -> level', (tester) async {
    await pumpApp(tester, {'onboarding.done': true});
    await passSplash(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Still Waters'), findsOneWidget);
    await tester.tap(find.text('PLAY').first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.text('LEVEL 1'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
  });

  testWidgets('Garden Streams level opens and a tap rotates a stone', (
    tester,
  ) async {
    await pumpApp(tester, {'onboarding.done': true});
    await passSplash(tester);
    await tester.scrollUntilVisible(find.text('Garden Streams'), 200);
    await tester.tap(find.text('Garden Streams'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('PLAY LEVEL 1'), findsOneWidget);
    await tester.tap(find.text('PLAY LEVEL 1'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('stones flowing'), findsOneWidget);
    await tester.tapAt(const Offset(200, 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Paper Boats level opens and Hint sails the boat out', (
    tester,
  ) async {
    await pumpApp(tester, {'onboarding.done': true});
    await passSplash(tester);
    await tester.scrollUntilVisible(find.text('Paper Boats'), 200);
    await tester.ensureVisible(find.text('Paper Boats'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Paper Boats'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('PLAY LEVEL 1'), findsOneWidget);
    await tester.tap(find.text('PLAY LEVEL 1'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.text('Drag a log along its length.'), findsOneWidget);
    // A drag on empty water does nothing.
    await tester.dragFrom(const Offset(30, 300), const Offset(60, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Drag a log along its length.'), findsOneWidget);
    // Level 1 needs one slide, so the hint finishes it.
    await tester.tap(find.text('Hint'));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.textContaining('fewest possible'), findsOneWidget);
  });

  testWidgets('Orchard Slice: dropping fruit fails, Try again restarts', (
    tester,
  ) async {
    await pumpApp(tester, {'onboarding.done': true});
    await passSplash(tester);
    await tester.scrollUntilVisible(find.text('Orchard Slice'), 200);
    await tester.ensureVisible(find.text('Orchard Slice'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Orchard Slice'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('PLAY LEVEL 1'), findsOneWidget);
    await tester.tap(find.text('PLAY LEVEL 1'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('SLICE 10 FRUITS'), findsOneWidget);
    expect(find.text('0 / 10 fruits'), findsOneWidget);
    // Do nothing: three fruits fall and the level is lost.
    for (var i = 0; i < 60 * 20 && find.text('TRY AGAIN').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Out of lives'), findsOneWidget);
    await tester.tap(find.text('TRY AGAIN'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('TRY AGAIN'), findsNothing);
    expect(find.text('0 / 10 fruits'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });


  testWidgets('Lantern Sky: lanterns light the stars and finish level 1', (
    tester,
  ) async {
    await pumpApp(tester, {'onboarding.done': true});
    await passSplash(tester);
    await tester.scrollUntilVisible(find.text('Lantern Sky'), 200);
    await tester.ensureVisible(find.text('Lantern Sky'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Lantern Sky'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('PLAY LEVEL 1'), findsOneWidget);
    await tester.tap(find.text('PLAY LEVEL 1'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('0 / 2'), findsOneWidget);
    expect(
      find.text('Touch the lake to light a lantern, then let go'),
      findsOneWidget,
    );
    final state = tester.state(find.byType(LanternSkyLevel)) as dynamic;
    final engine = state.debugEngine;
    for (final star in engine.stars) {
      final Offset at = engine.aimFor(star)!;
      final g = await tester.startGesture(at);
      await tester.pump(const Duration(milliseconds: 200));
      await g.up();
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      find.text('Touch the lake to light a lantern, then let go'),
      findsNothing,
    );
    for (var i = 0; i < 60 * 12 && find.textContaining('You drew').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.textContaining('You drew'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pottery Wheel: shape, glaze and fire level 1', (tester) async {
    await pumpApp(tester, {'onboarding.done': true});
    await passSplash(tester);
    await tester.scrollUntilVisible(find.text('Pottery Wheel'), 200);
    await tester.ensureVisible(find.text('Pottery Wheel'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Pottery Wheel'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('PLAY LEVEL 1'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Drag the sides of the clay'), findsOneWidget);
    expect(find.text('GLAZE IT'), findsNothing);

    final state = tester.state(find.byType(PotteryWheelLevel)) as dynamic;
    final e = state.debugEngine;
    final t = e.level.target;
    Future<void> pull(double u, double radius, int side) async {
      final double y = u * e.height;
      final Offset from = e.toPx(side * (e.radiusAt(y) as double), y);
      final Offset to = e.toPx(side * radius, y);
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

    for (var pass = 0; pass < 4 && !e.passing; pass++) {
      final g = await tester.startGesture(e.toPx(0.0, e.height));
      await g.moveTo(e.toPx(0.0, t.height));
      for (var s = 0; s < 40; s++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      for (var k = 0; k <= 10; k++) {
        final u = k / 10;
        await pull(u, t.radii[(u * (t.radii.length - 1)).round()], k.isEven ? 1 : -1);
      }
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(e.passing, isTrue);
    expect(find.textContaining('Drag the sides of the clay'), findsNothing);

    await tester.tap(find.text('GLAZE IT'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.bySemanticsLabel('Glaze').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('FIRE IN KILN'));
    for (var i = 0; i < 60 * 8 && find.textContaining('You made').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.textContaining('You made'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
