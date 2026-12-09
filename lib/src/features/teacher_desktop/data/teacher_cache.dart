import 'dart:convert';
import 'dart:io';
import 'teacher_snapshot.dart';

/// Owned by the signed-in teacher and Supabase project, not the learner app.
class TeacherCache {
  TeacherCache(
    this.directory, {
    required this.teacherId,
    required this.project,
  });
  final Directory directory;
  final String teacherId, project;

  static Directory rootDirectory() {
    final appData = Platform.environment['LOCALAPPDATA'];
    if (appData == null || appData.isEmpty) {
      throw StateError('Windows local app-data directory is unavailable.');
    }
    return Directory('$appData${Platform.pathSeparator}MathLabTeacher');
  }

  factory TeacherCache.forAccount(String project, String teacherId) {
    final host = Uri.parse(project).host;
    if (host.isEmpty || !RegExp(r'^[a-zA-Z0-9-]+$').hasMatch(teacherId)) {
      throw ArgumentError('Invalid project or account identity.');
    }
    return TeacherCache(
      Directory('${rootDirectory().path}/$host/teachers/$teacherId'),
      teacherId: teacherId,
      project: project,
    );
  }
  File _file(String name) => File('${directory.path}/$name');

  Future<TeacherSnapshot?> read() async {
    Object? failure;
    for (final name in ['snapshot.json', 'snapshot.previous.json']) {
      final file = _file(name);
      if (!await file.exists()) continue;
      try {
        final snapshot = TeacherSnapshot.fromJson(
          Map<String, dynamic>.from(
            jsonDecode(await file.readAsString()) as Map,
          ),
        );
        if (snapshot.teacherId != teacherId || snapshot.project != project) {
          throw const FormatException('Cache belongs to another account.');
        }
        return snapshot;
      } catch (error) {
        failure = error;
      }
    }
    if (failure != null) {
      throw const FormatException(
        'The local cache could not be read. Connect and sync again.',
      );
    }
    return null;
  }

  Future<void> write(TeacherSnapshot snapshot) async {
    if (snapshot.teacherId != teacherId || snapshot.project != project) {
      throw StateError('Cache identity mismatch.');
    }
    await directory.create(recursive: true);
    final pending = _file('snapshot.pending.json');
    await pending.writeAsString(jsonEncode(snapshot.toJson()), flush: true);
    // Re-read before replacing the previous successful download.
    TeacherSnapshot.fromJson(
      Map<String, dynamic>.from(
        jsonDecode(await pending.readAsString()) as Map,
      ),
    );
    final current = _file('snapshot.json');
    final previous = _file('snapshot.previous.json');
    if (await current.exists()) {
      if (await previous.exists()) await previous.delete();
      await current.rename(previous.path);
    }
    await pending.rename(current.path);
  }

  Future<List<Map<String, dynamic>>> history() async {
    final file = _file('sync-history.json');
    if (!await file.exists()) return [];
    try {
      return (jsonDecode(await file.readAsString()) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> recordHistory(Map<String, dynamic> entry) async {
    await directory.create(recursive: true);
    final entries = [entry, ...await history()].take(100).toList();
    await _file(
      'sync-history.json',
    ).writeAsString(jsonEncode(entries), flush: true);
  }
}
