import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/graphics_settings.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/features/home/screens/home_screen.dart';
import 'package:math_world/src/features/intro/screens/student_intro_screen.dart';
import 'helpers/progress_test_helpers.dart';

void main() {
  final store = LearningStore.instance;
  var learner = 0;
  setUpAll(() async {
    GraphicsSettings.quality.value = 'Low';
    SharedPreferences.setMockInitialValues({
      'soundEffects': false,
      'backgroundMusicEnabled': false,
    });
    await store.initialize();
  });
  setUp(() => store.switchLearner('intro-${++learner}'));

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: StudentIntroScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets('setup validates the name and keeps the player choice explicit', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('ENTER YOUR NAME'), findsOneWidget);
    await tester.ensureVisible(find.text('LET’S PLAY!'));
    await tester.tap(find.text('LET’S PLAY!'));
    await tester.pumpAndSettle();
    expect(find.text('Please type your name first.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Ana');
    await tester.ensureVisible(find.text('LET’S PLAY!'));
    await tester.tap(find.text('LET’S PLAY!'));
    await tester.pumpAndSettle();
    expect(find.text('Please choose an option.'), findsOneWidget);
    expect(store.studentName, isEmpty);
    expect(find.byType(HomeScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await flushProgressWrites(tester);
  });

  testWidgets(
    'small phone with keyboard saves the chosen profile and opens Home',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await open(tester);
      await tester.ensureVisible(find.text('Skip'));
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.enterText(find.byType(TextField), '  Ana  Cruz  ');
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await flushProgressWrites(tester);
      expect(store.studentName, 'Ana Cruz');
      expect(store.studentGender, 'prefer_not_to_say');
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await flushProgressWrites(tester);
    },
  );
}
