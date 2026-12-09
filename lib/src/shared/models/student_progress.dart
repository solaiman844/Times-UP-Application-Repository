import 'question.dart';

class Attempt {
  Attempt({
    required this.question,
    required this.given,
    required this.seconds,
    required this.mode,
    required this.session,
    required this.date,
    this.hinted = false,
  });
  final Question question;
  final int? given;
  final double seconds;
  final String mode;
  final String session;
  final DateTime date;
  final bool hinted;
  bool get correct => given == question.answer;
  Map<String, dynamic> toJson() => {
    'a': question.a,
    'b': question.b,
    'level': question.level,
    'given': given,
    'seconds': seconds,
    'mode': mode,
    'session': session,
    'date': date.toIso8601String(),
    'hinted': hinted,
  };
  factory Attempt.fromJson(Map<String, dynamic> json) => Attempt(
    question: Question(
      json['a'] as int,
      json['b'] as int,
      level: json['level'] as int,
    ),
    given: json['given'] as int?,
    seconds: (json['seconds'] as num).toDouble(),
    mode: json['mode'] as String,
    session: json['session'] as String,
    date: DateTime.parse(json['date'] as String),
    hinted: json['hinted'] == true,
  );
}
