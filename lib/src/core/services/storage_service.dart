import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/models/student_progress.dart';
import '../../shared/models/question.dart';
import '../math_engine/regrouping_checker.dart';
import 'sync_service.dart';
import 'learner_backup.dart';
import 'learning_responses.dart';

class LearningStore extends ChangeNotifier {
  LearningStore._();
  static final instance = LearningStore._();
  late SharedPreferences _prefs;
  String learner = 'Learner-1';
  String studentName = '';
  String studentGender = '';
  List<Attempt> attempts = [];
  List<String> completedSessions = [];
  bool ready = false;
  bool _reviewModeEnabled = false;
  bool get reviewModeEnabled => _reviewModeEnabled;
  int highestUnlocked = 1;
  int adventureHighestUnlocked = 1;
  Map<int, int> adventureStars = {};
  Map<int, int> sessionProgress = {};
  List<Map<String, dynamic>> sessionRecords = [];
  Map<String, dynamic> sessionDrafts = {};
  Future<void> _pending = Future<void>.value();

  List<LearningResponse> get responses =>
      LearningResponse.collect(attempts, sessionRecords);

  Future<void> initialize() async {
    if (ready) return;
    _prefs = await SharedPreferences.getInstance();
    _reviewModeEnabled = _prefs.getBool('reviewModeEnabled') ?? false;
    learner = _prefs.getString('activeLearner') ?? 'Learner-1';
    _readLearner();
    // Move the old device-wide name onto the active learner once. Other
    // students on a shared device must never inherit that name.
    if (studentName.isEmpty && _prefs.containsKey('studentName')) {
      studentName = _prefs.getString('studentName') ?? '';
      studentGender = _prefs.getString('studentGender') ?? '';
      if (!await _prefs.setString(
        'learning:$learner',
        jsonEncode(_localSnapshot()),
      )) {
        throw StateError('Could not save student profile.');
      }
      await _prefs.remove('studentName');
      await _prefs.remove('studentGender');
    }
    ready = true;
  }

  void _readLearner() {
    final raw = _prefs.getString('learning:$learner');
    final json = raw == null
        ? <String, dynamic>{}
        : jsonDecode(raw) as Map<String, dynamic>;
    _applySnapshot(json);
  }

  void _applySnapshot(Map<String, dynamic> json) {
    final profile = json['studentProfile'] as Map? ?? {};
    studentName = profile['name'] as String? ?? '';
    studentGender = profile['gender'] as String? ?? '';
    highestUnlocked = (json['highestUnlocked'] as int? ?? 1).clamp(1, 4);
    adventureHighestUnlocked = (json['adventureHighestUnlocked'] as int? ?? 1)
        .clamp(1, 40);
    adventureStars = (json['adventureStars'] as Map? ?? {}).map(
      (key, value) => MapEntry(int.parse('$key'), (value as num).toInt()),
    );
    sessionProgress = (json['sessionProgress'] as Map? ?? {}).map(
      (key, value) =>
          MapEntry(int.parse('$key'), (value as num).toInt().clamp(0, 5)),
    );
    attempts = (json['attempts'] as List? ?? [])
        .map((e) => Attempt.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    completedSessions = List<String>.from(json['completed'] as List? ?? []);
    sessionRecords = (json['sessionRecords'] as List? ?? [])
        .map((value) => Map<String, dynamic>.from(value as Map))
        .toList();
    sessionDrafts = Map<String, dynamic>.from(
      json['sessionDrafts'] as Map? ?? {},
    );
  }

  Future<void> switchLearner(String id) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,20}$').hasMatch(id)) {
      throw ArgumentError('Use 1–20 letters, numbers, - or _.');
    }
    await _pending;
    await _prefs.setString('activeLearner', id);
    learner = id;
    _readLearner();
    notifyListeners();
    try {
      await SyncService.instance.enqueue(_syncSnapshot());
    } catch (error) {
      debugPrint('Could not queue learner sync: $error');
    }
  }

  Future<void> saveStudentProfile({
    required String name,
    required String gender,
  }) async {
    final cleanName = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleanName.length < 2 || cleanName.length > 100) {
      throw ArgumentError('Enter a name between 2 and 100 characters.');
    }
    studentName = cleanName;
    studentGender = gender;
    await save();
    notifyListeners();
  }

  Future<void> save() {
    final key = 'learning:$learner';
    final data = jsonEncode(_localSnapshot());
    // Capture both snapshots for the same learner before another save or
    // learner switch can change the in-memory state.
    final syncSnapshot = _syncSnapshot();
    final operation = _pending.then((_) async {
      if (!await _prefs.setString(key, data)) {
        throw StateError('Could not save progress.');
      }
      try {
        await SyncService.instance.enqueue(syncSnapshot);
      } catch (error) {
        // The local save already succeeded; sync must not block offline play.
        debugPrint('Could not queue progress sync: $error');
      }
    });
    _pending = operation.catchError((Object _) {});
    return operation;
  }

  Map<String, dynamic> _localSnapshot() => {
    'studentProfile': {'name': studentName, 'gender': studentGender},
    'attempts': attempts.map((a) => a.toJson()).toList(),
    'completed': completedSessions,
    'sessionRecords': sessionRecords,
    'sessionDrafts': sessionDrafts,
    'highestUnlocked': highestUnlocked,
    'adventureHighestUnlocked': adventureHighestUnlocked,
    'adventureStars': adventureStars.map(
      (key, value) => MapEntry('$key', value),
    ),
    'sessionProgress': sessionProgress.map(
      (key, value) => MapEntry('$key', value),
    ),
  };

  Future<String> exportBackup() async {
    await initialize();
    await _pending;
    return const JsonEncoder.withIndent('  ').convert({
      'format': 'mathlab-backup',
      'version': 1,
      'learner': learner,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'data': _localSnapshot(),
    });
  }

  /// Manual sync also requeues older students whose data was saved before
  /// Supabase was connected. Keep the selected learner unchanged.
  Future<SyncResult> syncAllLearners() async {
    await initialize();
    await save();
    final activeLearner = learner;
    for (final key in _prefs.getKeys().where(
      (key) => key.startsWith('learning:'),
    )) {
      final id = key.substring('learning:'.length);
      if (id == activeLearner) continue;
      final raw = _prefs.getString(key);
      if (raw == null) continue;
      final report = LearningStore._()..learner = id;
      report._applySnapshot(Map<String, dynamic>.from(jsonDecode(raw) as Map));
      await SyncService.instance.enqueue(report._syncSnapshot());
    }
    // Explicitly requeue the current student too: a queue-write failure during
    // save must be reported by the manual action, not mistaken for success.
    await SyncService.instance.enqueue(_syncSnapshot());
    return SyncService.instance.syncPending();
  }

  Future<void> importBackup(LearnerBackup backup) async {
    await initialize();
    await _pending;
    final key = 'learning:${backup.learner}';
    final saved = _prefs.getString(key);
    final current = backup.learner == learner
        ? _localSnapshot()
        : saved == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(saved) as Map);
    final incoming = backup.data;
    List<dynamic> union(List<dynamic> first, List<dynamic> second) {
      final seen = <String>{};
      return [
        ...first,
        ...second,
      ].where((item) => seen.add(jsonEncode(item))).toList();
    }

    Map<String, dynamic> maxMap(dynamic first, dynamic second) {
      final merged = Map<String, dynamic>.from(first as Map? ?? {});
      for (final entry in (second as Map).entries) {
        merged['${entry.key}'] = max(
          (merged['${entry.key}'] as int? ?? 0),
          entry.value as int,
        );
      }
      return merged;
    }

    final records = <String, dynamic>{
      for (final record in incoming['sessionRecords'] as List)
        '${record['id']}': record,
      for (final record in current['sessionRecords'] as List? ?? [])
        '${record['id']}': record,
    };
    final merged = {
      ...current,
      if (incoming['studentProfile'] != null)
        'studentProfile': incoming['studentProfile'],
      'attempts': union(
        current['attempts'] as List? ?? [],
        incoming['attempts'] as List,
      ),
      'completed': union(
        current['completed'] as List? ?? [],
        incoming['completed'] as List,
      ),
      'highestUnlocked': max(
        current['highestUnlocked'] as int? ?? 1,
        incoming['highestUnlocked'] as int,
      ),
      'adventureHighestUnlocked': max(
        current['adventureHighestUnlocked'] as int? ?? 1,
        incoming['adventureHighestUnlocked'] as int,
      ),
      'sessionProgress': maxMap(
        current['sessionProgress'],
        incoming['sessionProgress'],
      ),
      'adventureStars': maxMap(
        current['adventureStars'],
        incoming['adventureStars'],
      ),
      'sessionRecords': records.values.toList(),
      'sessionDrafts': current['sessionDrafts'] ?? <String, dynamic>{},
    };
    if (!await _prefs.setString(key, jsonEncode(merged))) {
      throw StateError('Could not save imported progress.');
    }
    // Keep the active learner unchanged when importing another pupil's backup.
    if (backup.learner == learner) {
      _readLearner();
      notifyListeners();
    }
    // Build a report without changing the selected learner.
    final report = LearningStore._()..learner = backup.learner;
    report._applySnapshot(Map<String, dynamic>.from(merged));
    final snapshot = report._syncSnapshot();
    try {
      await SyncService.instance.enqueue(snapshot);
    } catch (error) {
      debugPrint('Could not queue imported progress sync: $error');
    }
  }

  Map<String, dynamic> _syncSnapshot() {
    final now = DateTime.now().toUtc().toIso8601String();
    final allResponses = responses;
    final correctAnswers = allResponses
        .where((response) => response.correct)
        .length;
    final achievements = <String, bool>{
      'first_steps': attempts.isNotEmpty,
      'ten_bright_stars': stars >= 10,
      'three_day_explorer': streak >= 3,
      'table_champion': masteredSet(1, false) && masteredSet(1, true),
      'fifty_star_friend': stars >= 50,
    };

    return {
      'schema_version': 1,
      'learner_id': learner,
      'student_profile': {
        'display_name': studentName.isEmpty ? learner : studentName,
        'student_info': {if (studentGender.isNotEmpty) 'gender': studentGender},
      },
      'device_updated_at': now,
      'progress': {
        'stars': stars,
        'streak': streak,
        'total_attempts': allResponses.length,
        'correct_answers': correctAnswers,
        'highest_unlocked': highestUnlocked,
        'adventure_highest_unlocked': adventureHighestUnlocked,
        'completed_sessions': completedSessions,
        'session_progress': sessionProgress.map(
          (key, value) => MapEntry('$key', value),
        ),
        'adventure_stars': adventureStars.map(
          (key, value) => MapEntry('$key', value),
        ),
        'status': {
          'accuracy': allResponses.isEmpty
              ? 0.0
              : correctAnswers / allResponses.length,
          'mistakes': allResponses.length - correctAnswers,
          'starting_level': startingLevel,
        },
      },
      'achievements': [
        for (final achievement in achievements.entries)
          {
            'achievement_key': achievement.key,
            'unlocked': achievement.value,
            'device_updated_at': now,
          },
      ],
      'sessions': [
        {
          'session_key': 'learner-backup:v1',
          'record': {
            'format': 'mathlab-backup',
            'version': 1,
            'learner': learner,
            'exportedAt': now,
            'data': _localSnapshot(),
          },
          'device_updated_at': now,
        },
        // Separate rows make every correct and incorrect response inspectable
        // in Supabase, including curriculum digit and partial-product answers.
        for (final response in allResponses)
          {
            'session_key': 'answer:${response.key}',
            'record': {
              'kind': 'answer',
              'session': response.session,
              'mode': response.mode,
              'prompt': response.prompt,
              'given_answer': response.given,
              'correct_answer': response.expected,
              'correct': response.correct,
              'hinted': response.hinted,
              'occurred_at': response.date.toUtc().toIso8601String(),
              if (response.attempt case final attempt?) ...{
                'factor_a': attempt.question.a,
                'factor_b': attempt.question.b,
                'level': attempt.question.level,
                'seconds': attempt.seconds,
              },
            },
            'device_updated_at': now,
          },
        for (final entry in sessionRecords.indexed)
          {
            'session_key': 'record:${entry.$2['id']?.toString() ?? entry.$1}',
            'record': entry.$2,
            'device_updated_at': now,
          },
        for (final entry in sessionProgress.entries)
          {
            'session_key': 'learning:${entry.key}',
            'record': {
              'session_number': entry.key,
              'activities_completed': entry.value,
              'completed': entry.value >= 5,
            },
            'device_updated_at': now,
          },
      ],
      'mistakes': [
        for (final entry in attempts.indexed)
          if (!entry.$2.correct)
            {
              'mistake_key':
                  '${entry.$2.date.microsecondsSinceEpoch}:${entry.$1}',
              'session_key': entry.$2.session,
              'mode': entry.$2.mode,
              'level': entry.$2.question.level,
              'factor_a': entry.$2.question.a,
              'factor_b': entry.$2.question.b,
              'correct_answer': entry.$2.question.answer,
              'given_answer': entry.$2.given,
              'hinted': entry.$2.hinted,
              'seconds': entry.$2.seconds,
              'occurred_at': entry.$2.date.toUtc().toIso8601String(),
            },
      ],
    };
  }

  Future<void> record(Attempt attempt) async {
    attempts.add(attempt);
    while (highestUnlocked < 4 &&
        masteredSet(highestUnlocked, false) &&
        masteredSet(highestUnlocked, true)) {
      highestUnlocked++;
    }
    notifyListeners();
    await save();
  }

  Future<void> complete(String session) async {
    if (!completedSessions.contains(session)) completedSessions.add(session);
    await save();
    notifyListeners();
  }

  bool masteredSet(int level, bool regrouping) {
    final recent = attempts
        .where(
          (a) =>
              a.mode == 'practice' &&
              a.question.level == level &&
              needsRegrouping(a.question) == regrouping,
        )
        .toList()
        .reversed
        .take(10)
        .toList();
    return recent.length == 10 &&
        recent.where((a) => a.correct && !a.hinted).length >= 8;
  }

  /// Device-only access override; never changes or syncs earned progress.
  Future<void> setReviewModeEnabled(bool enabled) async {
    await initialize();
    if (!await _prefs.setBool('reviewModeEnabled', enabled)) {
      throw StateError('Could not save review mode.');
    }
    _reviewModeEnabled = enabled;
    notifyListeners();
  }

  bool unlocked(int level) =>
      level >= 1 &&
      level <= 4 &&
      (reviewModeEnabled || level <= highestUnlocked);

  bool adventureUnlocked(int level) =>
      level >= 1 &&
      level <= 40 &&
      (reviewModeEnabled || level <= adventureHighestUnlocked);

  int adventureStarsFor(int level) => adventureStars[level] ?? 0;

  Future<void> completeAdventureLevel(int level, int stars) async {
    if (level < 1 || level > 40 || stars < 1) return;
    adventureStars[level] = max(adventureStars[level] ?? 0, stars.clamp(1, 3));
    if (level == adventureHighestUnlocked && level < 40) {
      adventureHighestUnlocked = level + 1;
    }
    notifyListeners();
    await save();
  }

  int sessionProgressFor(int session) => sessionProgress[session] ?? 0;

  bool sessionActivityUnlocked(int session, int activity) =>
      session >= 1 &&
      session <= 8 &&
      activity >= 1 &&
      activity <= 5 &&
      (reviewModeEnabled || sessionProgressFor(session) >= activity - 1);

  Future<void> completeSessionActivity(int session, int activity) async {
    if (session < 1 || session > 8 || activity < 1 || activity > 5) return;
    final current = sessionProgressFor(session);
    if (current < activity - 1) return;
    // Replaying an earlier sector must never reset later unlocks.
    if (activity <= current) return;
    sessionProgress[session] = max(current, activity);
    try {
      await save();
    } catch (_) {
      sessionProgress[session] = current;
      rethrow;
    }
    notifyListeners();
  }

  Future<void> saveSessionDraft(String key, Map<String, dynamic> data) async {
    sessionDrafts[key] = data;
    await save();
  }

  Future<void> saveSessionRecord(Map<String, dynamic> data) async {
    data = Map<String, dynamic>.from(jsonDecode(jsonEncode(data)) as Map);
    final id = data['id'];
    final index = sessionRecords.indexWhere((record) => record['id'] == id);
    if (index < 0) {
      sessionRecords.add(data);
    } else {
      sessionRecords[index] = data;
    }
    await save();
    notifyListeners();
  }

  List<Attempt> assessment(String mode) {
    final matching = attempts
        .where((a) => a.mode == mode && completedSessions.contains(a.session))
        .toList();
    if (matching.isEmpty) return [];
    return matching.where((a) => a.session == matching.last.session).toList();
  }

  int get startingLevel {
    final pre = assessment('pretest');
    if (pre.isEmpty) return 1;
    for (int level = 1; level <= 4; level++) {
      final items = pre.where((a) => a.question.level == level).toList();
      if (items.isEmpty ||
          items.where((a) => a.correct).length / items.length < .8) {
        return level;
      }
    }
    return 4;
  }

  int get stars => attempts.where((a) => a.correct && !a.hinted).length;
  int get streak {
    final dates = attempts
        .map((a) => DateTime(a.date.year, a.date.month, a.date.day))
        .toSet();
    final now = DateTime.now();
    var day = DateTime(now.year, now.month, now.day);
    if (!dates.contains(day)) day = DateTime(day.year, day.month, day.day - 1);
    int count = 0;
    while (dates.contains(day)) {
      count++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return count;
  }

  List<Question> get weakFacts {
    final scores = <String, int>{};
    final facts = <String, Question>{};
    for (final a in attempts.where((a) => a.question.level == 1)) {
      final key = a.question.fact;
      facts[key] = a.question;
      final score = (scores[key] ?? 0) + (a.correct && !a.hinted ? -1 : 2);
      scores[key] = score.clamp(0, 100);
    }
    final keys = scores.keys.where((k) => scores[k]! > 0).toList()
      ..sort((a, b) => scores[b]!.compareTo(scores[a]!));
    return keys.map((k) => facts[k]!).toList();
  }
}
