import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:math_world/src/core/services/storage_service.dart';

/// Timer-driven saves alternate Flutter's fake clock with platform replies.
Future<void> flushProgressWrites(
  WidgetTester tester, {
  bool Function()? until,
}) async {
  var flushed = false;
  if (until != null) {
    for (var poll = 0; poll < 50 && !until(); poll++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(until(), true, reason: 'Progress did not finish saving.');
  }
  // Leave the serialized save tail in the real async zone for the next test.
  await tester.runAsync(() async {
    unawaited(LearningStore.instance.save().then((_) => flushed = true));
  });
  for (var poll = 0; poll < 50; poll++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
    if (flushed && (until?.call() ?? true)) return;
  }
  fail('Progress did not finish saving.');
}
