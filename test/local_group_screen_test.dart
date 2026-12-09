import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:math_world/src/core/services/graphics_settings.dart';
import 'package:math_world/src/core/services/storage_service.dart';
import 'package:math_world/src/features/game_selection/screens/local_group_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_activity_screen.dart';
import 'package:math_world/src/features/game_selection/screens/session_widgets.dart';
import 'package:math_world/src/features/game_selection/services/local_group_game.dart';

void main() {
  setUpAll(() async {
    GraphicsSettings.quality.value = 'Low';
    SharedPreferences.setMockInitialValues({'soundEffects': false});
    await LearningStore.instance.initialize();
  });

  testWidgets('sessions 7 and 8 open the multiplayer host setup', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final session in [7, 8]) {
      await tester.pumpWidget(
        MaterialApp(
          home: SessionActivityScreen(
            key: ValueKey(session),
            sessionNumber: session,
            activity: SessionActivity.play,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(LocalGroupScreen), findsOneWidget);
      expect(find.text('HOST GROUP'), findsOneWidget);
      expect(find.text('JOIN GROUP'), findsOneWidget);
      await tester.ensureVisible(find.text('HOST GROUP'));
      await tester.tap(find.text('HOST GROUP'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('HOST A GROUP'), findsOneWidget);
      expect(find.text('4 players'), findsOneWidget);
      expect(find.text('Easy'), findsOneWidget);
      await tester.ensureVisible(find.text('BACK').last);
      await tester.tap(find.text('BACK').last);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('JOIN GROUP'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a joined player leaves the game when the host disconnects', (
    tester,
  ) async {
    final host = LocalGroupGame(session: 7, playerName: 'Pay');
    var hostDisposed = false;
    addTearDown(() {
      if (!hostDisposed) host.dispose();
    });
    await tester.runAsync(
      () => host.host(name: 'Pay', maxPlayers: 2, level: 'easy'),
    );
    await tester.pumpWidget(
      const MaterialApp(home: LocalGroupScreen(sessionNumber: 7)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.ensureVisible(find.text('JOIN GROUP'));
    await tester.tap(find.text('JOIN GROUP'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 3300)),
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.ensureVisible(
      find.widgetWithText(TextField, 'Host address (IP address)'),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Host address (IP address)'),
      '127.0.0.1',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Port'),
      '${host.hostPort}',
    );
    await tester.ensureVisible(find.text('JOIN BY ADDRESS'));
    await tester.pump();
    for (var attempt = 0; attempt < 8; attempt++) {
      if (tester
              .widget<SessionReferenceButton>(
                find.widgetWithText(SessionReferenceButton, 'JOIN BY ADDRESS'),
              )
              .onPressed !=
          null) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump(const Duration(seconds: 1));
    }
    expect(
      tester
          .widget<SessionReferenceButton>(
            find.widgetWithText(SessionReferenceButton, 'JOIN BY ADDRESS'),
          )
          .onPressed,
      isNotNull,
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('JOIN BY ADDRESS'));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pump();
    expect(
      find.text('Waiting for the host to start.'),
      findsOneWidget,
      reason:
          'members: ${host.members} | ${tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).whereType<String>().join(' | ')}',
    );
    await tester.runAsync(() async {
      host.start();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(find.text('Group answer'), findsOneWidget);
    await tester.runAsync(() async {
      host.dispose();
      hostDisposed = true;
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pump();
    expect(find.text('PLAY TOGETHER'), findsOneWidget);
    expect(
      find.textContaining('Connection to the host was lost'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
