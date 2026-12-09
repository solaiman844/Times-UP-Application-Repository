import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:math_world/src/features/game_selection/models/hint_solution.dart';
import 'package:math_world/src/features/game_selection/models/session_curriculum.dart';
import 'package:math_world/src/features/game_selection/screens/session_widgets.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    SessionItem item, {
    LessonLanguage language = LessonLanguage.english,
    bool reducedMotion = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reducedMotion),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showSessionHintHud(
                context,
                hint: translate(language, item.hint.en, item.hint.fil),
                language: language,
                solution: HintSolution.fromItem(item),
              ),
              child: const Text('OPEN HINT'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OPEN HINT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));
  }

  testWidgets('numbers advance automatically and playback controls work', (
    tester,
  ) async {
    await open(tester, SessionItem.product(26, 3));
    expect(
      find.byKey(const ValueKey('hint-equation-6 × 3 = 18')),
      findsOneWidget,
    );
    expect(find.text('STEP 1 OF 3'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2900));
    expect(
      find.byKey(const ValueKey('hint-equation-2 × 3 + 1 = 7')),
      findsOneWidget,
    );
    await tap(tester, 'PAUSE');
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('STEP 2 OF 3'), findsOneWidget);
    await tap(tester, 'NEXT STEP');
    expect(
      find.byKey(const ValueKey('hint-equation-26 × 3 = 78')),
      findsOneWidget,
    );
    expect(find.text('REPLAY'), findsOneWidget);
    await tap(tester, 'REPLAY');
    expect(find.text('STEP 1 OF 3'), findsOneWidget);
    await tap(tester, 'NEXT STEP');
    await tap(tester, 'PREV STEP');
    expect(find.text('STEP 1 OF 3'), findsOneWidget);
    await tap(tester, 'BACK');
    expect(find.text('OPEN HINT'), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Back and controls remain visible on a small phone in every language',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final language in LessonLanguage.values) {
        await open(tester, SessionItem.product(8192, 68), language: language);
        expect(
          find.text(translate(language, 'BACK', 'BUMALIK')).hitTestable(),
          findsOneWidget,
        );
        expect(
          find
              .byKey(const ValueKey('hint-equation-8192 × 8 = 65536'))
              .hitTestable(),
          findsOneWidget,
        );
        expect(
          find.text(translate(language, 'NEXT STEP', 'SUNOD')).hitTestable(),
          findsOneWidget,
        );
        await tap(tester, translate(language, 'NEXT STEP', 'SUNOD'));
        expect(tester.takeException(), isNull);
        await tap(tester, translate(language, 'BACK', 'BUMALIK'));
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets('reduced motion allows manual steps without automatic playback', (
    tester,
  ) async {
    await open(tester, SessionItem.product(26, 3), reducedMotion: true);
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('STEP 1 OF 3'), findsOneWidget);
    expect(find.text('PLAY'), findsOneWidget);
    await tap(tester, 'NEXT STEP');
    expect(find.text('STEP 2 OF 3'), findsOneWidget);
    await tap(tester, 'BACK');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('automatic steps wait while the app is in the background', (
    tester,
  ) async {
    await open(tester, SessionItem.product(26, 3));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('STEP 1 OF 3'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 3200));
    expect(find.text('STEP 2 OF 3'), findsOneWidget);
    await tap(tester, 'BACK');
    await tester.pumpWidget(const SizedBox());
  });
}
