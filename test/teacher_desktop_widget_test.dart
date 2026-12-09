import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_cache.dart';
import 'package:math_world/src/features/teacher_desktop/data/teacher_sync_controller.dart';
import 'package:math_world/src/features/teacher_desktop/screens/desktop_dashboard_screen.dart';
import 'package:math_world/src/features/teacher_desktop/screens/student_detail_screen.dart';
import 'teacher_desktop_test.dart' show sample, project;

void main() {
  testWidgets('dashboard shows the saved sync time and search works offline', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late Directory temp;
    late TeacherSyncController sync;
    late SupabaseClient client;
    await tester.runAsync(() async {
      client = SupabaseClient(
        project,
        'sb_publishable_test',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      temp = await Directory.systemTemp.createTemp('mathlab-teacher-ui-');
      final cache = TeacherCache(
        temp,
        teacherId: 'teacher-a',
        project: project,
      );
      await cache.write(sample(DateTime.utc(2026, 11, 7, 3)));
      sync = TeacherSyncController(
        cache: cache,
        download: () async => throw const SocketException('offline'),
      );
      await sync.initialize(autoSync: false);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: DesktopDashboardScreen(
          client: client,
          project: project,
          teacherId: 'teacher-a',
          email: 'teacher@example.test',
          controller: sync,
          autoSync: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Teacher dashboard'), findsOneWidget);
    expect(find.text('ADD STUDENT'), findsNothing);
    expect(find.textContaining('Last sync'), findsOneWidget);
    expect(find.byType(Scrollable), findsNothing);
    expect(find.byTooltip('Notifications'), findsOneWidget);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('No new student updates yet.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(900, 600);
    await tester.pumpAndSettle();
    expect(find.byType(Scrollable), findsNothing);
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(1280, 720);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('LEARNERS'));
    await tester.pumpAndSettle();
    expect(find.text('Test pupil'), findsOneWidget);
    expect(find.byTooltip('Remove student'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove student'));
    await tester.pumpAndSettle();
    expect(find.text('Remove Test pupil?'), findsOneWidget);
    expect(find.text('REMOVE STUDENT'), findsOneWidget);
    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'missing-student');
    await tester.pump();
    expect(find.text('Test pupil'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Test');
    await tester.pump();
    expect(find.text('Test pupil'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await client.dispose();
      await temp.delete(recursive: true);
    });
  });

  testWidgets('student detail preserves scoring and offers mistake filtering', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final snapshot = sample(DateTime.utc(2026, 11, 7));
    await tester.pumpWidget(
      MaterialApp(
        home: StudentDetailScreen(
          report: snapshot.reports.single,
          syncedAt: snapshot.syncedAt,
        ),
      ),
    );
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Learning performance'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Answers and mistakes'), findsOneWidget);
    expect(find.text('Performance by level'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Learning by session'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Learning by session'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('SAVE TRANSFER BACKUP'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('SAVE TRANSFER BACKUP'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Mistakes only'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Mistakes only'));
    await tester.pump();
    expect(find.textContaining('2 matching answers.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
