import 'package:flutter/material.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/learning_responses.dart';
import '../../../shared/models/question.dart';
import '../../../shared/widgets/menu_page.dart';
import '../../game_selection/models/session_curriculum.dart';
import '../../game_selection/screens/session_activity_screen.dart';
import '../../game_selection/screens/session_assessment_screen.dart';
import '../../leveled_practice/screens/practice_screen.dart';

class MistakeReviewScreen extends StatelessWidget {
  const MistakeReviewScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LearningStore.instance,
    builder: (context, _) {
      final mistakes =
          LearningStore.instance.responses.where((r) => !r.correct).toList()
            ..sort((a, b) => b.date.compareTo(a.date));
      final grouped = <String, List<LearningResponse>>{};
      for (final mistake in mistakes) {
        grouped.putIfAbsent(mistake.session, () => []).add(mistake);
      }
      return MenuPage(
        title: 'REVIEW MISTAKES',
        children: [
          MenuPanel(
            color: const Color(0xFFEE6262),
            child: Column(
              children: [
                Icon(
                  mistakes.isEmpty
                      ? Icons.celebration_rounded
                      : Icons.replay_rounded,
                  size: 64,
                  color: const Color(0xFFEE6262),
                ),
                Text(
                  mistakes.isEmpty
                      ? 'No mistakes to review!'
                      : '${mistakes.length} mistakes across ${grouped.length} sessions',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  mistakes.isEmpty
                      ? 'Keep practicing and doing your best.'
                      : 'Review your saved answers and feedback. Retrying keeps your original results for your teacher.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          for (final entry in grouped.entries.indexed)
            _SessionMistakes(number: entry.$1 + 1, responses: entry.$2.value),
        ],
      );
    },
  );
}

class _SessionMistakes extends StatelessWidget {
  const _SessionMistakes({required this.number, required this.responses});
  final int number;
  final List<LearningResponse> responses;
  @override
  Widget build(BuildContext context) {
    final record = responses.first.record;
    final session = record?['session'] as int?;
    final sector = record?['sector'];
    final date = responses.first.date.toLocal();
    final questions = <String, Question>{};
    for (final response in responses) {
      final q = response.attempt?.question;
      if (q != null) questions['${q.level}:${q.fact}'] = q;
    }
    return MenuPanel(
      color: const Color(0xFFEE6262),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        initiallyExpanded: number == 1,
        title: Text(
          session == null
              ? 'Session $number'
              : 'Session $session · ${sector ?? 'activity'}',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          '${date.year == 1970 ? 'Saved activity' : '${date.month}/${date.day}/${date.year}'} · ${responses.length} to review',
        ),
        children: [
          for (final response in responses) _MistakeRow(response: response),
          const SizedBox(height: 12),
          if (questions.isNotEmpty)
            MenuAction(
              title: 'Practice this session',
              icon: Icons.play_arrow_rounded,
              onPressed: () => _open(
                context,
                PracticeScreen(
                  mode: 'review',
                  reviewQuestions: questions.values.toList(),
                ),
              ),
            ),
          if (session != null &&
              session >= 1 &&
              session <= 8 &&
              sector != 'individual-exit')
            MenuAction(
              title: 'REOPEN ACTIVITY',
              icon: Icons.play_arrow_rounded,
              onPressed: () {
                if (sector == 'diagnostic' || sector == 'play') {
                  _open(
                    context,
                    SessionAssessmentScreen(
                      sessionNumber: session,
                      diagnostic: sector == 'diagnostic',
                      groupLevel: record?['level'] as String? ?? 'hard',
                    ),
                  );
                } else {
                  final activity = SessionActivity.values
                      .where((value) => value.name == sector)
                      .firstOrNull;
                  if (activity != null) {
                    _open(
                      context,
                      SessionActivityScreen(
                        sessionNumber: session,
                        activity: activity,
                      ),
                    );
                  }
                }
              },
            ),
        ],
      ),
    );
  }

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
}

class _MistakeRow extends StatelessWidget {
  const _MistakeRow({required this.response});
  final LearningResponse response;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .9),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _prompt(),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(
          'Your answer: ${response.given ?? 'No answer'}',
          style: const TextStyle(color: Color(0xFFC44D36)),
        ),
        Text(
          'Correct: ${response.expected}',
          style: const TextStyle(
            color: Color(0xFF27835D),
            fontWeight: FontWeight.w800,
          ),
        ),
        if (response.given == response.expected && !response.correct)
          const Text(
            'The final answer matched. Check the partial products or grid steps.',
          ),
        if (response.hinted) const Text('A hint was used.'),
        if (_explanation() case final explanation?) ...[
          const SizedBox(height: 8),
          Text(explanation),
        ],
      ],
    ),
  );

  // Older saves predate prompt/explanation fields. Recover the original bank
  // item where possible, including missing-digit questions.
  SessionItem? _item() {
    final record = response.record;
    if (record == null) return null;
    final number = record['session'] as int?;
    if (number == null || number < 1 || number > 8) return null;
    final index = int.tryParse(response.key.split(':').last);
    if (index == null) return null;
    final answers = record['answers'] as List?;
    if (answers == null || index >= answers.length) return null;
    final answer = answers[index] as Map;
    if (record['sector'] == 'learn' && answer['practiceItem'] is int) {
      return SessionCurriculum.learnPractice(
        number,
        answer['practiceItem'] as int,
      );
    }
    if (record['sector'] != 'play' && record['sector'] != 'diagnostic') {
      return null;
    }
    final snapshot = record['problems'];
    final item = answer['item'] as int? ?? index;
    if (snapshot is List) {
      if (item < 0 || item >= snapshot.length) return null;
      return SessionItem.fromJson(
        Map<String, dynamic>.from(snapshot[item] as Map),
      );
    }
    final items = record['sector'] == 'diagnostic'
        ? SessionCurriculum.diagnostic(number)
        : number >= 7
        ? SessionCurriculum.group(record['level'] as String? ?? 'hard')
        : SessionCurriculum.play(number);
    return item >= 0 && item < items.length ? items[item] : null;
  }

  String _prompt() {
    if (response.detail?['prompt'] is String) return response.prompt;
    final item = _item();
    if (item == null) return response.prompt;
    return '${item.prompt.en}${item.a == null ? '' : ' ${item.masked ?? item.a} × ${item.b}'}';
  }

  String? _explanation() =>
      response.detail?['explanation'] as String? ?? _item()?.explanation.en;
}
