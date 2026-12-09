import 'dart:convert';

import '../../shared/models/student_progress.dart';

/// Only learner progress is portable; device settings and account tokens are not.
class LearnerBackup {
  LearnerBackup._(this.learner, this.data);
  static const maxBytes = 4 * 1024 * 1024;
  final String learner;
  final Map<String, dynamic> data;
  int get answerCount => (data['attempts'] as List).length;
  int get recordCount => (data['sessionRecords'] as List).length;

  factory LearnerBackup.parse(String source) {
    try {
      if (utf8.encode(source).length > maxBytes) {
        throw const FormatException('Backup must be smaller than 4 MB.');
      }
      final root = jsonDecode(source.replaceFirst(RegExp(r'^\uFEFF'), ''));
      if (root is! Map ||
          root['format'] != 'mathlab-backup' ||
          root['version'] != 1) {
        throw const FormatException(
          'Choose a Times UP JSON backup (version 1).',
        );
      }
      final learner = root['learner'];
      if (learner is! String ||
          !RegExp(r'^[a-zA-Z0-9_-]{1,20}$').hasMatch(learner)) {
        throw const FormatException('The backup has an invalid learner ID.');
      }
      final data = Map<String, dynamic>.from(root['data'] as Map);
      final attempts = data['attempts'] as List;
      final normalizedAttempts = <Map<String, dynamic>>[];
      for (final raw in attempts) {
        final attempt = Attempt.fromJson(Map<String, dynamic>.from(raw as Map));
        if (attempt.question.a < 1 ||
            attempt.question.b < 1 ||
            attempt.question.answer > 1000000 ||
            attempt.question.level < 1 ||
            attempt.question.level > 4 ||
            !attempt.seconds.isFinite ||
            attempt.seconds < 0 ||
            attempt.session.isEmpty ||
            attempt.mode.isEmpty ||
            (attempt.given != null &&
                (attempt.given! < 0 || attempt.given! > 1000000))) {
          throw const FormatException(
            'The backup contains an invalid answer record.',
          );
        }
        normalizedAttempts.add(attempt.toJson());
      }
      List<String>.from(data['completed'] as List);
      final highest = data['highestUnlocked'];
      final adventure = data['adventureHighestUnlocked'];
      if (highest is! int ||
          highest < 1 ||
          highest > 4 ||
          adventure is! int ||
          adventure < 1 ||
          adventure > 40) {
        throw const FormatException('The backup has invalid unlocked levels.');
      }
      _checkMap(data['sessionProgress'], 8, 0, 5);
      _checkMap(data['adventureStars'], 40, 1, 3);
      for (final raw in data['sessionRecords'] as List) {
        final record = Map<String, dynamic>.from(raw as Map);
        if (record['id'] is! String || (record['id'] as String).isEmpty) {
          throw const FormatException(
            'The backup has an invalid session record.',
          );
        }
        if (record['session'] is! int ||
            (record['session'] as int) < 1 ||
            (record['session'] as int) > 8 ||
            (record['sector'] != null && record['sector'] is! String) ||
            (record['level'] != null &&
                !['easy', 'average', 'hard'].contains(record['level'])) ||
            (record['date'] != null &&
                DateTime.tryParse('${record['date']}') == null)) {
          throw const FormatException(
            'The backup has invalid session details.',
          );
        }
        if (record['answers'] != null) {
          if (record['answers'] is! List) {
            throw const FormatException('Session answers must be a list.');
          }
          for (final answer in record['answers'] as List) {
            if (answer is! Map ||
                answer['expected'] is! int ||
                answer['correct'] is! bool ||
                (answer['answer'] != null && answer['answer'] is! int) ||
                (answer['item'] != null && answer['item'] is! int) ||
                (answer['page'] != null && answer['page'] is! int) ||
                (answer['prompt'] != null && answer['prompt'] is! String) ||
                (answer['explanation'] != null &&
                    answer['explanation'] is! String) ||
                (answer['practiceItem'] != null &&
                    (answer['practiceItem'] is! int ||
                        (answer['practiceItem'] as int) < 0)) ||
                (answer['seconds'] != null &&
                    (answer['seconds'] is! num ||
                        !(answer['seconds'] as num).isFinite ||
                        (answer['seconds'] as num) < 0))) {
              throw const FormatException(
                'The backup contains an invalid session answer.',
              );
            }
          }
        }
      }
      Map<String, dynamic>.from(data['sessionDrafts'] as Map);
      Map<String, dynamic>? profile;
      if (data['studentProfile'] != null) {
        profile = Map<String, dynamic>.from(data['studentProfile'] as Map);
        if (profile['name'] is! String ||
            (profile['name'] as String).length > 100 ||
            ![
              '',
              'boy',
              'girl',
              'prefer_not_to_say',
            ].contains(profile['gender'])) {
          throw const FormatException(
            'The backup has invalid student information.',
          );
        }
      }
      // Drafts are deliberately not restored: existing in-progress work stays
      // on the device, and imports cannot inject incompatible UI state.
      return LearnerBackup._(learner, {
        'studentProfile': ?profile,
        'attempts': normalizedAttempts,
        'completed': data['completed'],
        'highestUnlocked': highest,
        'adventureHighestUnlocked': adventure,
        'sessionProgress': data['sessionProgress'],
        'adventureStars': data['adventureStars'],
        'sessionRecords': data['sessionRecords'],
      });
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'This file is not a valid Times UP learner backup.',
      );
    }
  }

  static void _checkMap(dynamic value, int maxKey, int minValue, int maxValue) {
    for (final entry in (value as Map).entries) {
      final key = int.tryParse('${entry.key}');
      if (key == null ||
          key < 1 ||
          key > maxKey ||
          entry.value is! int ||
          (entry.value as int) < minValue ||
          (entry.value as int) > maxValue) {
        throw const FormatException(
          'The backup contains invalid progress values.',
        );
      }
    }
  }
}
