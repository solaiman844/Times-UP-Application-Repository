import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/learning_responses.dart';
import '../../../shared/widgets/menu_page.dart';
import '../../game_selection/models/session_curriculum.dart';
import '../data/teacher_snapshot.dart';
import '../data/teacher_student_export.dart';
import 'desktop_dashboard_screen.dart';

class StudentDetailScreen extends StatefulWidget {
  const StudentDetailScreen({
    super.key,
    required this.report,
    required this.syncedAt,
    this.exportDirectory,
  });

  final TeacherLearnerReport report;
  final DateTime syncedAt;
  final Directory? exportDirectory;

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  bool _mistakesOnly = false;
  bool _exporting = false;
  String _sector = 'All';
  int _visible = 50;
  String? _exportMessage;

  Future<void> _exportBackup() async {
    final directory = widget.exportDirectory;
    if (_exporting || directory == null) return;
    setState(() {
      _exporting = true;
      _exportMessage = null;
    });
    try {
      final file = await TeacherStudentExport.save(widget.report, directory);
      if (mounted) {
        setState(
          () => _exportMessage = 'Transfer backup saved to ${file.path}',
        );
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _exportMessage = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _exportMessage =
              'Could not save the transfer backup. Check free disk space.',
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _copyBackup() async {
    final backup = widget.report.backup;
    if (backup == null) return;
    await Clipboard.setData(
      ClipboardData(text: const JsonEncoder.withIndent('  ').convert(backup)),
    );
    if (mounted) {
      setState(
        () => _exportMessage =
            'Transfer backup copied. Paste it into Import / export on the new phone.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final answers = report.responses
        .where(
          (answer) =>
              (!_mistakesOnly || !answer.correct) &&
              (_sector == 'All' || answer.mode == _sector),
        )
        .toList();
    final sectors = report.responses.map((r) => r.mode).toSet().toList()
      ..sort();
    return Scaffold(
      appBar: AppBar(
        title: Text(report.name),
        foregroundColor: const Color(0xFF17354C),
        backgroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/backgrounds/back.png',
              fit: BoxFit.cover,
            ),
          ),
          const Positioned.fill(child: ColoredBox(color: Color(0xEAF1F8FF))),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: ListView(
                padding: const EdgeInsets.all(26),
                children: [
                  _studentHeader(report),
                  _monitoringCards(report),
                  if (!report.hasDetails)
                    const MenuPanel(
                      color: Color(0xFFFF9633),
                      child: Text(
                        'Full learning detail is not available yet. Open the updated student game online and let automatic sync finish, then press Sync now on the teacher dashboard.',
                      ),
                    )
                  else ...[
                    _learningCharts(report),
                    _sessionGraph(report),
                    _transferPanel(report),
                    _answerReview(answers, sectors),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _studentHeader(TeacherLearnerReport report) {
    final status = report.total == 0
        ? ('NEW LEARNER', const Color(0xFF687889))
        : report.accuracy >= .8
        ? ('ON TRACK', const Color(0xFF168B58))
        : ('NEEDS SUPPORT', const Color(0xFFCF6816));
    return Container(
      margin: const EdgeInsets.only(bottom: 22),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF7559DF), Color(0xFF3989EC)],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(color: Color(0xFF563AA9), offset: Offset(0, 7)),
        ],
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 20,
        runSpacing: 14,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                report.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'Learner ID: ${report.learner}',
                style: const TextStyle(color: Colors.white),
              ),
              Text(
                'Last learning activity: ${teacherDate(report.lastLearningAt)}',
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              status.$1,
              style: TextStyle(color: status.$2, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _monitoringCards(TeacherLearnerReport report) => LayoutBuilder(
    builder: (context, size) {
      final width = size.maxWidth >= 850
          ? (size.maxWidth - 48) / 4
          : (size.maxWidth - 16) / 2;
      return Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          _MonitorCard(
            width: width,
            label: 'ACCURACY',
            value: report.total == 0
                ? '—'
                : '${(report.accuracy * 100).round()}%',
            detail: '${report.correct}/${report.total} correct',
            icon: Icons.insights_rounded,
            color: const Color(0xFF22B774),
          ),
          _MonitorCard(
            width: width,
            label: 'COMPLETION',
            value: '${report.completedActivities}/40',
            detail: 'session activities',
            icon: Icons.flag_rounded,
            color: const Color(0xFF3989EC),
          ),
          _MonitorCard(
            width: width,
            label: 'MISTAKES',
            value: '${report.mistakes}',
            detail: 'answers to review',
            icon: Icons.refresh_rounded,
            color: const Color(0xFFFF9633),
          ),
          _MonitorCard(
            width: width,
            label: 'HINTS USED',
            value: '${report.hintsUsed}',
            detail: 'guided answers',
            icon: Icons.lightbulb_rounded,
            color: const Color(0xFF7658D9),
          ),
        ],
      );
    },
  );

  Widget _learningCharts(TeacherLearnerReport report) => MenuPanel(
    color: const Color(0xFF7658D9),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Learning performance',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        const Text(
          'The pie chart explains answer mistakes. The bar chart compares recorded practice across Levels 1 to 4.',
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, size) {
            final width = size.maxWidth >= 850
                ? (size.maxWidth - 18) / 2
                : size.maxWidth;
            return Wrap(
              spacing: 18,
              runSpacing: 18,
              children: [
                SizedBox(width: width, child: _mistakePie(report)),
                SizedBox(width: width, child: _levelBars(report)),
              ],
            );
          },
        ),
      ],
    ),
  );

  Widget _mistakePie(TeacherLearnerReport report) {
    final mistakeRate = report.total == 0
        ? 0
        : (report.mistakes / report.total * 100).round();
    final explanation = report.total == 0
        ? 'No answers are recorded yet. The chart will explain this student\'s correct answers and mistakes after practice begins.'
        : report.mistakes == 0
        ? 'All ${report.total} recorded answers are correct. Keep watching new work to make sure this understanding stays consistent.'
        : report.accuracy >= .8
        ? '$mistakeRate% of recorded answers are mistakes. The student is on track; review the ${report.mistakes} missed ${report.mistakes == 1 ? 'answer' : 'answers'} to strengthen accuracy.'
        : report.accuracy >= .6
        ? '$mistakeRate% of recorded answers are mistakes. The student is developing this skill and would benefit from reviewing missed problems before advancing.'
        : '$mistakeRate% of recorded answers are mistakes. Begin with the answer review below and provide focused practice on the repeated problem types.';
    return _ChartCard(
      title: 'Answers and mistakes',
      child: Column(
        children: [
          Semantics(
            label:
                '${report.correct} correct answers and ${report.mistakes} mistakes out of ${report.total} answers',
            child: SizedBox.square(
              dimension: 190,
              child: CustomPaint(
                painter: _AnswerPiePainter(
                  correct: report.correct,
                  mistakes: report.mistakes,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 18,
            children: [
              _ChartLegend(
                color: const Color(0xFF22B774),
                label: 'Correct ${report.correct}',
              ),
              _ChartLegend(
                color: const Color(0xFFFF7043),
                label: 'Mistakes ${report.mistakes}',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(explanation, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _levelBars(TeacherLearnerReport report) {
    final levels = [
      for (var level = 1; level <= 4; level++) report.levelStats(level),
    ];
    const colors = [
      Color(0xFF3989EC),
      Color(0xFF7658D9),
      Color(0xFFFF9633),
      Color(0xFF22B774),
    ];
    return _ChartCard(
      title: 'Performance by level',
      child: Semantics(
        label: levels
            .map(
              (stats) => stats.accuracy == null
                  ? 'Level ${stats.level}: no answers'
                  : 'Level ${stats.level}: ${(stats.accuracy! * 100).round()} percent accuracy from ${stats.answers} answers',
            )
            .join(', '),
        child: SizedBox(
          height: 285,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var index = 0; index < levels.length; index++)
                Expanded(
                  child: _LevelBar(stats: levels[index], color: colors[index]),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sessionGraph(TeacherLearnerReport report) => MenuPanel(
    color: const Color(0xFF3989EC),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Learning by session',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        const Text(
          'Accuracy uses recorded answers. Completion shows finished activities out of five.',
        ),
        const SizedBox(height: 18),
        for (final session in SessionCurriculum.order)
          _SessionGraphRow(stats: report.sessionStats(session)),
      ],
    ),
  );

  Widget _transferPanel(TeacherLearnerReport report) => MenuPanel(
    color: const Color(0xFF22B774),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Continue on a new phone',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        const Text(
          'Export this learner’s complete Times UP JSON backup. On the new phone, open Settings → Import / export complete JSON and choose the file or paste the copied backup.',
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: widget.exportDirectory == null || _exporting
                  ? null
                  : _exportBackup,
              icon: const Icon(Icons.save_alt_rounded),
              label: Text(_exporting ? 'SAVING…' : 'SAVE TRANSFER BACKUP'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF22B774),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(16),
              ),
            ),
            OutlinedButton.icon(
              onPressed: report.backup == null ? null : _copyBackup,
              icon: const Icon(Icons.copy_rounded),
              label: const Text('COPY BACKUP'),
            ),
          ],
        ),
        if (_exportMessage != null) ...[
          const SizedBox(height: 12),
          SelectableText(
            _exportMessage!,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ],
    ),
  );

  Widget _answerReview(List<LearningResponse> answers, List<String> sectors) =>
      MenuPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Answer review',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  label: const Text('Mistakes only'),
                  selected: _mistakesOnly,
                  onSelected: (value) => setState(() {
                    _mistakesOnly = value;
                    _visible = 50;
                  }),
                ),
                for (final sector in ['All', ...sectors])
                  ChoiceChip(
                    label: Text(sector),
                    selected: _sector == sector,
                    onSelected: (_) => setState(() {
                      _sector = sector;
                      _visible = 50;
                    }),
                  ),
              ],
            ),
            Text('${answers.length} matching answers.'),
            for (final answer in answers.take(_visible)) _answerCard(answer),
            if (answers.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No matching answers.'),
              ),
            if (answers.length > _visible)
              MenuAction(
                title: 'SHOW MORE',
                icon: Icons.expand_more_rounded,
                onPressed: () => setState(() => _visible += 50),
              ),
          ],
        ),
      );

  Widget _answerCard(LearningResponse answer) => Card(
    elevation: 0,
    child: ListTile(
      leading: Icon(
        answer.correct ? Icons.check_circle_rounded : Icons.refresh_rounded,
        color: answer.correct ? Colors.green : Colors.deepOrange,
      ),
      title: Text(answer.prompt),
      subtitle: Text(
        'Answer: ${answer.given ?? 'No answer'} • Expected: ${answer.expected}\n${answer.mode} • ${answer.hinted ? 'Hint used' : 'No hint'}${answer.record?['group'] != null ? ' • Group: ${answer.record!['group']}' : ''}',
      ),
    ),
  );
}

class _MonitorCard extends StatelessWidget {
  const _MonitorCard({
    required this.width,
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    required this.color,
  });

  final double width;
  final String label, value, detail;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    margin: const EdgeInsets.only(bottom: 18),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: .55), width: 2),
      boxShadow: [
        BoxShadow(
          color: color.withValues(alpha: .28),
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: Row(
      children: [
        CircleAvatar(
          backgroundColor: color.withValues(alpha: .14),
          child: Icon(icon, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                label,
                style: TextStyle(color: color, fontWeight: FontWeight.w900),
              ),
              Text(detail, style: const TextStyle(fontSize: 11)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .88),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
    ],
  );
}

class _AnswerPiePainter extends CustomPainter {
  const _AnswerPiePainter({required this.correct, required this.mistakes});

  final int correct;
  final int mistakes;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final total = correct + mistakes;
    final shadowRect = rect.deflate(7).translate(0, 7);
    canvas.drawOval(shadowRect, Paint()..color = const Color(0x33472F91));
    final pieRect = rect.deflate(7);
    if (total == 0) {
      canvas.drawOval(pieRect, Paint()..color = const Color(0xFFDCE7F0));
    } else {
      final correctSweep = math.pi * 2 * correct / total;
      canvas.drawArc(
        pieRect,
        -math.pi / 2,
        correctSweep,
        true,
        Paint()..color = const Color(0xFF22B774),
      );
      canvas.drawArc(
        pieRect,
        -math.pi / 2 + correctSweep,
        math.pi * 2 - correctSweep,
        true,
        Paint()..color = const Color(0xFFFF7043),
      );
    }
    canvas.drawOval(
      pieRect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(_AnswerPiePainter oldDelegate) =>
      oldDelegate.correct != correct || oldDelegate.mistakes != mistakes;
}

class _LevelBar extends StatelessWidget {
  const _LevelBar({required this.stats, required this.color});

  final LevelLearningStats stats;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final accuracy = stats.accuracy;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Column(
        children: [
          Text(
            accuracy == null ? '—' : '${(accuracy * 100).round()}%',
            style: TextStyle(
              color: accuracy == null ? const Color(0xFF687889) : color,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Expanded(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: accuracy == null ? .04 : math.max(.06, accuracy),
                widthFactor: .68,
                child: Container(
                  decoration: BoxDecoration(
                    color: accuracy == null ? const Color(0xFFDCE7F0) : color,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: .22),
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'LEVEL ${stats.level}',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
          ),
          Text(
            '${stats.answers} ${stats.answers == 1 ? 'answer' : 'answers'}',
            style: const TextStyle(fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _SessionGraphRow extends StatelessWidget {
  const _SessionGraphRow({required this.stats});

  final SessionLearningStats stats;

  @override
  Widget build(BuildContext context) {
    final accuracy = stats.accuracy;
    final color = accuracy == null
        ? const Color(0xFF9AA8B5)
        : accuracy >= .8
        ? const Color(0xFF22B774)
        : accuracy >= .6
        ? const Color(0xFFFF9633)
        : const Color(0xFFEE6262);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .78),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              '${stats.session}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  SessionCurriculum.topic(stats.session).en,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 7),
                LinearProgressIndicator(
                  value: accuracy ?? 0,
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(10),
                  color: color,
                  backgroundColor: const Color(0xFFDCE7F0),
                ),
                const SizedBox(height: 6),
                Text(
                  accuracy == null
                      ? 'No answers yet • ${stats.completed}/5 activities complete'
                      : '${(accuracy * 100).round()}% accuracy • ${stats.correct}/${stats.answers} correct • ${stats.completed}/5 complete${stats.hints == 0 ? '' : ' • ${stats.hints} hints'}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
