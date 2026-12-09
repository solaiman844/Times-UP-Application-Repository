import 'package:math_world/src/shared/widgets/image_number.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/core/services/graphics_settings.dart';
import 'package:math_world/src/shared/widgets/game_button.dart';
import 'package:math_world/src/features/leveled_practice/screens/practice_screen.dart';
import 'package:math_world/src/features/solver/screens/step_by_step_screen.dart';
import 'package:math_world/src/features/game_selection/screens/game_selection_screen.dart';
import 'package:math_world/src/features/mini_games/screens/beat_the_clock_screen.dart';
import 'package:math_world/src/features/adventure/screens/adventure_map_screen.dart';
import 'package:math_world/src/features/mini_games/screens/falling_numbers_screen.dart';
import 'package:math_world/src/features/mini_games/screens/matching_cards_screen.dart';
import 'package:math_world/src/features/settings/screens/settings_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    GraphicsSettings.quality.value = 'Low';
    SharedPreferences.setMockInitialValues({
      'soundEffects': false,
      'voiceEnabled': false,
    });
    await LearningStore.instance.initialize();
    await LearningStore.instance.switchLearner('widget');
  });
  testWidgets('Trainer records one answer, provides feedback and advances', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: PracticeScreen(mode: 'trainer', table: 1)),
    );
    await tester.pumpAndSettle();
    final question = tester
        .widgetList<ImageNumber>(find.byType(ImageNumber))
        .map((t) => t.value)
        .firstWhere((s) => RegExp(r'^1 × \d+$').hasMatch(s));
    final answer = question.split(' × ').last;
    for (final digit in answer.split('')) {
      final key = find.byKey(ValueKey('number-key-$digit'));
      await tester.ensureVisible(key);
      await tester.tap(key);
      await tester.pump();
    }
    await tester.ensureVisible(find.text('Check answer'));
    await tester.runAsync(() async {
      await tester.tap(find.text('Check answer'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('You did it!'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('You did it!'), findsOneWidget);
    expect(LearningStore.instance.attempts, hasLength(1));
    expect(LearningStore.instance.attempts.single.correct, true);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Check answer'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Solver validates inputs and displays the box model', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: StepByStepScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '0');
    await tester.tap(find.text('Show my steps'));
    await tester.pumpAndSettle();
    expect(find.text('Choose numbers within the range above.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('See why: box model'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.widgetWithText(TextButton, 'See why: box model'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('See why: box model'));
    await tester.pumpAndSettle();
    expect(find.text('Area / box model'), findsOneWidget);
    expect(find.text('800 + 140 + 120 + 21\n= 1081'), findsOneWidget);
  });
  testWidgets('Games menu fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: GameSelectionScreen()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('SESSION 1'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('SESSION 8'), 400);
    expect(find.text('SESSION 8'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Beat the clock opens and pause controls work', (tester) async {
    tester.view.physicalSize = const Size(430, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: BeatTheClockScreen()));
    await tester.pump();

    expect(find.text('TIME : 02:00'), findsOneWidget);
    expect(find.bySemanticsLabel('Show a hint'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('Pause game'));
    await tester.pump();
    expect(find.text('PAUSED'), findsNothing);
    expect(find.bySemanticsLabel('Restart game'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Resume game'));
    await tester.pump();
    expect(find.text('PAUSED'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('Show a hint'));
    await tester.pump();
    expect(find.text('HINT'), findsOneWidget);
    expect(find.bySemanticsLabel('Back to game'), findsOneWidget);
    final hintFruits = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => image.image)
        .whereType<AssetImage>()
        .map((image) => image.assetName)
        .where((asset) => asset.startsWith('assets/images/Fruits/'))
        .toSet();
    expect(hintFruits, hasLength(1));
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('Back to game'));
    await tester.pump();
    expect(find.text('HINT'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Adventure map opens level one and starts the game', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: AdventureMapScreen()));
    await tester.pump();
    expect(find.text('DAY'), findsOneWidget);
    expect(find.bySemanticsLabel('Adventure level 1, 0 stars'), findsOneWidget);
    expect(find.bySemanticsLabel('Adventure level 10 locked'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('Adventure level 1, 0 stars'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Start adventure level'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('Start adventure level'));
    await tester.pump();
    expect(find.bySemanticsLabel('Pause adventure'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('Pause adventure'));
    await tester.pump();
    expect(find.bySemanticsLabel('Resume adventure'), findsOneWidget);
    expect(find.bySemanticsLabel('Restart adventure level'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Falling numbers pauses and rotates its seasonal theme', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<String> openAndReadTheme() async {
      await tester.pumpWidget(const MaterialApp(home: FallingNumbersScreen()));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('Pause falling numbers'), findsOneWidget);
      expect(find.text('02:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
      return tester
          .widgetList<Image>(find.byType(Image))
          .map((image) => image.image)
          .whereType<AssetImage>()
          .map((image) => image.assetName)
          .firstWhere((asset) => asset.contains('adventure_ingame_ui'));
    }

    final firstTheme = await openAndReadTheme();
    await tester.tap(find.bySemanticsLabel('Pause falling numbers'));
    await tester.pump();
    expect(find.bySemanticsLabel('Resume falling numbers'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    final secondTheme = await openAndReadTheme();
    expect(secondTheme, isNot(firstTheme));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Falling numbers result HUD fits a short phone', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: FallingNumbersScreen()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 121));
    await tester.pump();

    expect(find.bySemanticsLabel('Play falling numbers again'), findsOneWidget);
    expect(find.bySemanticsLabel('Back to mini games'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Matching cards board and seasonal menus fit a short phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: MatchingCardsScreen()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    expect(find.text('02:00'), findsOneWidget);
    expect(find.text('PAIRS 0/6'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Card ')), findsNWidgets(12));
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('Pause matching cards'));
    await tester.pump();
    expect(find.bySemanticsLabel('Resume matching cards'), findsOneWidget);
    expect(find.bySemanticsLabel('Restart matching cards'), findsOneWidget);
    expect(find.bySemanticsLabel('Back to mini games'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('Resume matching cards'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 121));
    await tester.pump();
    expect(find.bySemanticsLabel('Play matching cards again'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Settings opens the interactive tutorial', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byWidgetPredicate(
        (widget) =>
            widget is GameMenuButton && widget.title == 'START TUTORIAL',
      ),
      450,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is GameMenuButton && widget.title == 'START TUTORIAL',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TUTORIAL 1/8'), findsOneWidget);
    expect(find.text('What Is Multiplication?'), findsOneWidget);
    expect(find.byTooltip('Exit tutorial'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });
}
