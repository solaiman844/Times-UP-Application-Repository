import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'teacher_cache.dart';
import 'teacher_cloud.dart';
import 'teacher_snapshot.dart';

class TeacherSyncController extends ChangeNotifier {
  TeacherSyncController({required this.cache, required this.download});
  final TeacherCache cache;
  final Future<TeacherSnapshot> Function() download;
  TeacherSnapshot? snapshot;
  List<Map<String, dynamic>> history = [];
  String? error;
  bool syncing = false;
  bool lastAttemptFailed = false;
  bool? networkAvailable;
  bool reachedServer = false;
  final List<Map<String, dynamic>> notifications = [];
  int get unreadCount => notifications.where((n) => n['read'] != true).length;
  String get connectionLabel => networkAvailable == false
      ? 'Offline'
      : reachedServer
      ? 'Online'
      : lastAttemptFailed
      ? 'Sync unavailable'
      : 'Checking connection';
  StreamSubscription<List<ConnectivityResult>>? _connection;
  Future<void> _notificationWrite = Future<void>.value();
  Future<void>? _initializing;
  File get _notificationFile =>
      File('${cache.directory.path}/notifications.json');

  Future<void> markNotificationsRead() async {
    for (final item in notifications) {
      item['read'] = true;
    }
    _notify();
    await _saveNotifications();
  }

  Future<void> markNotificationRead(Map<String, dynamic> item) async {
    item['read'] = true;
    _notify();
    await _saveNotifications();
  }

  String _learningFingerprint(TeacherLearnerReport report) {
    Object? canonical(Object? value) {
      if (value is Map) {
        final keys = value.keys.map((key) => '$key').toList()..sort();
        return {for (final key in keys) key: canonical(value[key])};
      }
      if (value is List) return value.map(canonical).toList();
      return value;
    }

    // Upload timestamps change even when the learner's work is unchanged.
    final summary = Map<String, dynamic>.from(
      report.summary,
    )..removeWhere((key, _) => key.endsWith('_at') || key == 'teacher_user_id');
    return jsonEncode(
      canonical({'summary': summary, 'data': report.backup?['data']}),
    );
  }

  Future<void> _saveNotifications() {
    final data = jsonEncode(notifications);
    return _notificationWrite = _notificationWrite.then((_) async {
      try {
        await cache.directory.create(recursive: true);
        await _notificationFile.writeAsString(data, flush: true);
      } catch (_) {
        /* A notification save must not discard learning data. */
      }
    });
  }

  void _detectUpdates(TeacherSnapshot? previous, TeacherSnapshot next) {
    if (previous == null) return; // First download establishes the baseline.
    final old = {
      for (final r in previous.reports)
        teacherLearnerKey(r.userId, r.learner): r,
    };
    for (final report in next.reports) {
      final before = old[teacherLearnerKey(report.userId, report.learner)];
      if (before != null &&
          _learningFingerprint(before) == _learningFingerprint(report)) {
        continue;
      }
      notifications.insert(0, {
        'userId': report.userId,
        'learner': report.learner,
        'name': report.name,
        'message': before == null
            ? 'New student joined your class'
            : report.total > before.total
            ? '${report.total - before.total} new answers'
            : 'Learning progress updated',
        'at': next.syncedAt.toIso8601String(),
        'read': false,
      });
    }
    if (notifications.length > 100) {
      notifications.removeRange(100, notifications.length);
    }
  }

  Future<void> _monitorConnection() async {
    void update(List<ConnectivityResult> results) {
      if (_disposed) return;
      final available = results.any((r) => r != ConnectivityResult.none);
      final reconnect = networkAvailable == false && available;
      networkAvailable = available;
      if (!available) reachedServer = false;
      _notify();
      if (reconnect) unawaited(sync());
    }

    try {
      update(await Connectivity().checkConnectivity());
      if (_disposed) return;
      _connection = Connectivity().onConnectivityChanged.listen(
        update,
        onError: (_) {},
      );
    } catch (_) {
      /* A successful sync still verifies server access. */
    }
  }

  bool _disposed = false;
  Timer? _timer;
  Future<void>? _active;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize({bool autoSync = true}) =>
      _initializing ??= _initialize(autoSync: autoSync);

  Future<void> _initialize({required bool autoSync}) async {
    try {
      snapshot = await cache.read();
      history = await cache.history();
      if (await _notificationFile.exists()) {
        notifications.addAll(
          (jsonDecode(await _notificationFile.readAsString()) as List).map(
            (e) => Map<String, dynamic>.from(e as Map),
          ),
        );
      }
    } catch (failure) {
      error = failure.toString();
    }
    _notify();
    if (autoSync && !_disposed) {
      unawaited(_monitorConnection());
      _timer = Timer.periodic(
        const Duration(minutes: 1),
        (_) => unawaited(sync()),
      );
      unawaited(sync());
    }
  }

  Future<void> sync() => _active ??= _sync().whenComplete(() => _active = null);
  Future<void> _sync() async {
    if (_disposed) return;
    syncing = true;
    error = null;
    _notify();
    Map<String, dynamic> event;
    try {
      final next = await download();
      if (_disposed) return;
      reachedServer = true;
      networkAvailable = true;
      await cache.write(next);
      if (_disposed) return;
      _detectUpdates(snapshot, next);
      snapshot = next;
      await _saveNotifications();
      lastAttemptFailed = false;
      event = {
        'at': next.syncedAt.toIso8601String(),
        'success': true,
        'students': next.students.length,
      };
    } catch (failure) {
      if (failure is SocketException) networkAvailable = false;
      if (failure is! FileSystemException) reachedServer = false;
      lastAttemptFailed = true;
      if (failure is TeacherAccessDenied) {
        snapshot = null;
        notifications.clear();
        await _saveNotifications();
      }
      error = failure is TeacherAccessDenied
          ? failure.toString()
          : 'Download failed. Your last saved data is still available. Check the connection and teacher permissions, then retry.';
      event = {
        'at': DateTime.now().toUtc().toIso8601String(),
        'success': false,
        'message': error,
      };
    } finally {
      syncing = false;
      _notify();
    }
    try {
      await cache.recordHistory(event);
      history = await cache.history();
    } catch (_) {
      error = event['success'] == true
          ? 'Student data was saved, but the sync history could not be updated.'
          : '${error ?? 'Sync failed.'} The sync history could not be updated.';
    }
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    unawaited(_connection?.cancel());
    super.dispose();
  }
}
