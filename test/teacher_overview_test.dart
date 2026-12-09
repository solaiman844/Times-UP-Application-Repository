import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_cache.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_snapshot.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_sync_controller.dart';
import 'package:math_world/src/features/teacher_desktop/screens/teacher_overview.dart';

void main() {
  testWidgets(
    'overview shows alerts, connection status and opens each section',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const capture = bool.fromEnvironment('CAPTURE_TEACHER_PREVIEW');
      if (capture) {
        await tester.runAsync(() async {
          final font = FontLoader('Preview')
            ..addFont(
              File(
                'C:/Windows/Fonts/segoeui.ttf',
              ).readAsBytes().then(ByteData.sublistView),
            );
          await font.load();
          final icons = FontLoader('MaterialIcons')
            ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
          await icons.load();
        });
      }
      final snapshot = TeacherSnapshot(
        teacherId: 'preview',
        project: 'preview',
        syncedAt: DateTime(2026, 11, 20, 14, 31),
        students: [
          for (var i = 0; i < 6; i++)
            {
              'student_user_id': 'student-$i',
              'learner_id': 'learner-$i',
              'display_name': [
                'Ana Cruz',
                'Ben Santos',
                'Carla Reyes',
                'Dina Ramos',
                'Ella Lopez',
                'Faith Cruz',
              ][i],
              'total_attempts': 30,
              'correct_answers': 28 - i,
            },
        ],
        backups: {
          for (var i = 0; i < 6; i++)
            'student-$i/learner-$i': {
              'format': 'mathlab-backup',
              'version': 1,
              'learner': 'learner-$i',
              'data': {
                'attempts': [],
                'sessionProgress': {'1': 5, '2': 3},
                'sessionRecords': [
                  for (var session = 1; session <= 8; session++)
                    {
                      'id': 'session-$session',
                      'session': session,
                      'sector': 'play',
                      'answers': [
                        for (var j = 0; j < 5; j++)
                          {
                            'a': 2,
                            'b': 3,
                            'expected': 6,
                            'answer': j < (2 + session ~/ 2) ? 6 : 5,
                            'correct': j < (2 + session ~/ 2),
                            'hinted': false,
                          },
                      ],
                    },
                ],
              },
            },
        },
      );
      final sync =
          TeacherSyncController(
              cache: TeacherCache(
                Directory.systemTemp,
                teacherId: 'preview',
                project: 'preview',
              ),
              download: () async => snapshot,
            )
            ..snapshot = snapshot
            ..reachedServer = true;
      sync.notifications.add({'read': false});
      addTearDown(sync.dispose);
      final pressed = <String>[];
      final boundary = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: capture ? 'Preview' : null),
          home: Scaffold(
            body: RepaintBoundary(
              key: boundary,
              child: ColoredBox(
                color: const Color(0xFFE8F3FF),
                child: TeacherOverview(
                  sync: sync,
                  onStudents: () => pressed.add('students'),
                  onPractice: () => pressed.add('practice'),
                  onSessions: () => pressed.add('sessions'),
                  onHistory: () => pressed.add('history'),
                  onNotifications: () => pressed.add('notifications'),
                  onExport: () {},
                  onSignOut: () {},
                  onStudent: (_) => pressed.add('student'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Scrollable), findsNothing);
      expect(find.text('Online'), findsOneWidget);
      expect(find.byType(Badge), findsOneWidget);
      await tester.tap(find.byTooltip('Notifications'));
      await tester.tap(find.text('LEARNERS'));
      await tester.tap(find.text('NEEDS PRACTICE'));
      await tester.tap(find.text('Class learning by session'));
      await tester.tap(find.text('Online'));
      await tester.tap(find.text('Ana Cruz'));
      expect(pressed, [
        'notifications',
        'students',
        'practice',
        'sessions',
        'history',
        'student',
      ]);
      expect(tester.takeException(), isNull);
      if (capture) {
        await tester.runAsync(
          () => precacheImage(
            const AssetImage('assets/images/app-icon.png'),
            boundary.currentContext!,
          ),
        );
        await tester.pumpAndSettle();
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await render.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await Directory('build/previews').create(recursive: true);
          await File(
            'build/previews/teacher-dashboard.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    },
  );
}
