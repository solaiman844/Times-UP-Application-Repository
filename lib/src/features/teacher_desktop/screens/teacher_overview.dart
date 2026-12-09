import 'package:flutter/material.dart';
import '../data/teacher_snapshot.dart';
import '../data/teacher_sync_controller.dart';

class TeacherOverview extends StatelessWidget {
  const TeacherOverview({
    super.key,
    required this.sync,
    required this.onStudents,
    required this.onPractice,
    required this.onSessions,
    required this.onHistory,
    required this.onNotifications,
    required this.onExport,
    required this.onSignOut,
    required this.onStudent,
  });
  final TeacherSyncController sync;
  final VoidCallback onStudents,
      onPractice,
      onSessions,
      onHistory,
      onNotifications,
      onExport,
      onSignOut;
  final ValueChanged<TeacherLearnerReport> onStudent;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      // Keep every overview card visible even when the desktop window is resized.
      final width = bounds.maxWidth < 900 ? 900.0 : bounds.maxWidth;
      final height = bounds.maxHeight < 650 ? 650.0 : bounds.maxHeight;
      final students = sync.snapshot?.reports ?? <TeacherLearnerReport>[];
      final total = students.fold<int>(0, (n, r) => n + r.total);
      final correct = students.fold<int>(0, (n, r) => n + r.correct);
      final support = students
          .where((r) => r.total > 0 && r.accuracy < .8)
          .length;
      final sessionValues = List<double?>.generate(8, (i) {
        final stats = students.map((r) => r.sessionStats(i + 1));
        final answers = stats.fold<int>(0, (n, r) => n + r.answers);
        return answers == 0
            ? null
            : stats.fold<int>(0, (n, r) => n + r.correct) / answers;
      });
      final saved = sync.snapshot?.syncedAt.toLocal();
      String two(int n) => '$n'.padLeft(2, '0');
      final lastSync = saved == null
          ? 'Not synced yet'
          : 'Last sync ${two(saved.month)}/${two(saved.day)} ${two(saved.hour)}:${two(saved.minute)}';
      return FittedBox(
        fit: BoxFit.contain,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: width,
          height: height,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF7559DF), Color(0xFF3989EC)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: const [
                      BoxShadow(color: Color(0xFF563AA9), offset: Offset(0, 5)),
                    ],
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/images/app-icon.png',
                          width: 48,
                          height: 48,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Teacher dashboard',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 25,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'TIMES UP • Class overview',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      Tooltip(
                        message: 'Student updates',
                        child: Badge(
                          isLabelVisible: sync.unreadCount > 0,
                          label: Text('${sync.unreadCount}'),
                          child: IconButton(
                            tooltip: 'Notifications',
                            onPressed: onNotifications,
                            icon: const Icon(
                              Icons.notifications_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      FilledButton.icon(
                        onPressed: sync.syncing ? null : sync.sync,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF22B774),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.sync),
                        label: Text(sync.syncing ? 'SYNCING' : 'SYNC'),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Dashboard actions',
                        iconColor: Colors.white,
                        onSelected: (value) {
                          if (value == 'export') {
                            onExport();
                          } else if (value == 'history') {
                            onHistory();
                          } else {
                            onSignOut();
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'export',
                            enabled: sync.snapshot != null,
                            child: const Text('Export report'),
                          ),
                          const PopupMenuItem(
                            value: 'history',
                            child: Text('Sync history'),
                          ),
                          const PopupMenuItem(
                            value: 'signout',
                            child: Text('Sign out'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 13),
                InkWell(
                  onTap: onHistory,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          sync.connectionLabel == 'Online'
                              ? Icons.cloud_done
                              : Icons.cloud_off,
                          size: 18,
                          color: sync.connectionLabel == 'Online'
                              ? const Color(0xFF168B58)
                              : const Color(0xFFCF6816),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          sync.connectionLabel,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            '$lastSync • Saved on this laptop',
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (sync.error != null)
                          const Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: Icon(
                              Icons.error_outline,
                              size: 18,
                              color: Colors.deepOrange,
                            ),
                          ),
                        const Icon(Icons.chevron_right, size: 18),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 94,
                  child: Row(
                    children: [
                      _metric(
                        'LEARNERS',
                        '${students.length}',
                        Icons.groups,
                        const Color(0xFF7658D9),
                        onStudents,
                      ),
                      const SizedBox(width: 12),
                      _metric(
                        'ANSWERS',
                        '$total',
                        Icons.fact_check,
                        const Color(0xFF3989EC),
                        onStudents,
                      ),
                      const SizedBox(width: 12),
                      _metric(
                        'CLASS ACCURACY',
                        total == 0
                            ? '—'
                            : '${(correct / total * 100).round()}%',
                        Icons.insights,
                        const Color(0xFF22B774),
                        onSessions,
                      ),
                      const SizedBox(width: 12),
                      _metric(
                        'NEEDS PRACTICE',
                        '$support',
                        Icons.spa,
                        const Color(0xFFFF9633),
                        onPractice,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 17),
                Expanded(
                  flex: 5,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _panel(
                          'Class accuracy by session',
                          onSessions,
                          Column(
                            children: [
                              Expanded(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          '100%',
                                          style: TextStyle(fontSize: 10),
                                        ),
                                        Text(
                                          '50%',
                                          style: TextStyle(fontSize: 10),
                                        ),
                                        Text(
                                          '0%',
                                          style: TextStyle(fontSize: 10),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Semantics(
                                        label: List.generate(
                                          8,
                                          (i) =>
                                              'Session ${i + 1}: ${sessionValues[i] == null ? 'No answers' : '${(sessionValues[i]! * 100).round()} percent'}',
                                        ).join(', '),
                                        child: CustomPaint(
                                          painter: _AccuracyPainter(
                                            sessionValues,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const SizedBox(width: 36),
                                  for (var i = 1; i <= 8; i++)
                                    Expanded(
                                      child: Text(
                                        'S$i',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Recorded accuracy • Tap for details',
                                style: TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _panel(
                          'Class learning by session',
                          onSessions,
                          Column(
                            children: [
                              for (var i = 0; i < 8; i++)
                                Expanded(
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 76,
                                        child: Text(
                                          'Session ${i + 1}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: LinearProgressIndicator(
                                          value: sessionValues[i] ?? 0,
                                          minHeight: 7,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          color: const Color(0xFF7658D9),
                                          backgroundColor: const Color(
                                            0xFFE9E3F9,
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 48,
                                        child: Text(
                                          sessionValues[i] == null
                                              ? '—'
                                              : '${(sessionValues[i]! * 100).round()}%',
                                          textAlign: TextAlign.right,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  flex: 3,
                  child: _panel(
                    'Students (${students.length})',
                    onStudents,
                    students.isEmpty
                        ? const Center(
                            child: Text(
                              'Students appear after their first sync.',
                            ),
                          )
                        : Column(
                            children: [
                              for (final student in students.take(3))
                                Expanded(
                                  child: InkWell(
                                    onTap: () => onStudent(student),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.person_outline,
                                          color: Color(0xFF7658D9),
                                          size: 20,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            student.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        Text('${student.total} answers'),
                                        const SizedBox(width: 24),
                                        Text(
                                          student.total == 0
                                              ? 'New learner'
                                              : '${(student.accuracy * 100).round()}% correct',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        const Icon(
                                          Icons.chevron_right,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _metric(
    String label,
    String value,
    IconData icon,
    Color color,
    VoidCallback tap,
  ) => Expanded(
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: .5), width: 2),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: .35),
                offset: const Offset(0, 5),
              ),
            ],
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: color, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 28,
                        height: 1.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _panel(String title, VoidCallback tap, Widget child) =>
      GestureDetector(
        onTap: tap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xF5FFFFFF),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0x557658D9), offset: Offset(0, 5)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: tap,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.open_in_full,
                      size: 17,
                      color: Color(0xFF7658D9),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(child: child),
            ],
          ),
        ),
      );
}

class _AccuracyPainter extends CustomPainter {
  _AccuracyPainter(this.values);
  final List<double?> values;
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i <= 2; i++) {
      final y = 5 + (size.height - 10) * i / 2;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()..color = const Color(0xFFE1D9F5),
      );
    }
    Offset? previous;
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == null) {
        previous = null;
        continue;
      }
      final point = Offset(
        size.width * (i + .5) / 8,
        5 + (size.height - 10) * (1 - value),
      );
      if (previous != null) {
        canvas.drawLine(
          previous,
          point,
          Paint()
            ..color = const Color(0xFF7658D9)
            ..strokeWidth = 3,
        );
      }
      canvas.drawCircle(point, 4, Paint()..color = const Color(0xFF7658D9));
      canvas.drawCircle(point, 2, Paint()..color = Colors.white);
      previous = point;
    }
  }

  @override
  bool shouldRepaint(_AccuracyPainter oldDelegate) => true;
}
