import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/widgets/menu_page.dart';
import '../../game_selection/models/session_curriculum.dart';
import '../data/teacher_cache.dart';
import '../data/teacher_cloud.dart';
import '../data/teacher_roster_service.dart';
import '../data/teacher_snapshot.dart';
import '../data/teacher_sync_controller.dart';
import 'student_detail_screen.dart';
import 'teacher_overview.dart';

String teacherDate(DateTime? value) {
  if (value == null) return 'Never synced';
  final date = value.toLocal();
  String two(int v) => '$v'.padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)} ${two(date.hour)}:${two(date.minute)}';
}

class DesktopDashboardScreen extends StatefulWidget {
  const DesktopDashboardScreen({
    super.key,
    required this.client,
    required this.project,
    required this.teacherId,
    required this.email,
    this.controller,
    this.autoSync = true,
  });
  final SupabaseClient client;
  final String project, teacherId, email;
  final TeacherSyncController? controller;
  final bool autoSync;
  @override
  State<DesktopDashboardScreen> createState() => _DesktopDashboardScreenState();
}

class _DesktopDashboardScreenState extends State<DesktopDashboardScreen>
    with WidgetsBindingObserver {
  late TeacherSyncController _sync;
  final _search = TextEditingController();
  final _detailChanges = ValueNotifier<int>(0);
  void _updateDetails(VoidCallback change) {
    setState(change);
    _detailChanges.value++;
  }

  var _filter = 'All learners';
  var _visibleStudents = 50;
  String? _notice;
  String? _removingStudent;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sync =
        widget.controller ??
        TeacherSyncController(
          cache: TeacherCache.forAccount(widget.project, widget.teacherId),
          download: () => TeacherCloud(
            widget.client,
            widget.project,
          ).download(widget.teacherId),
        );
    unawaited(_sync.initialize(autoSync: widget.autoSync));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.autoSync) {
      unawaited(_sync.sync());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sync.dispose();
    _search.dispose();
    _detailChanges.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    final snapshot = _sync.snapshot;
    if (snapshot == null) return;
    String cell(Object? value) {
      var text = '$value';
      if (RegExp(r'^[=+@\-\t\r]').hasMatch(text)) text = "'$text";
      return '"${text.replaceAll('"', '""')}"';
    }

    final content = [
      [
        'Name',
        'Learner ID',
        'Student device ID',
        'Answers',
        'Correct',
        'Accuracy',
        'Activities completed',
        'Downloaded at',
      ],
      for (final report in snapshot.reports)
        [
          report.name,
          report.learner,
          report.userId,
          report.total,
          report.correct,
          '${(report.accuracy * 100).toStringAsFixed(1)}%',
          report.hasDetails
              ? '${report.completedActivities}/40'
              : 'Details unavailable',
          snapshot.syncedAt.toIso8601String(),
        ],
    ].map((row) => row.map(cell).join(',')).join('\r\n');
    try {
      final directory = Directory('${_sync.cache.directory.path}/exports');
      await directory.create(recursive: true);
      final file = File(
        '${directory.path}/class-report-${DateTime.now().millisecondsSinceEpoch}.csv',
      );
      await file.writeAsString(content, flush: true);
      if (mounted) setState(() => _notice = 'Report saved to ${file.path}');
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice = 'Could not save the report. Check free disk space.',
        );
      }
    }
  }

  Future<void> _removeStudent(TeacherLearnerReport report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Remove ${report.name}?'),
        content: const Text(
          'This student will be removed from your teacher roster. Their learning history stays safely stored, and other approved teachers can still monitor them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.person_remove_rounded),
            label: const Text('REMOVE STUDENT'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD94B4B),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _updateDetails(() {
      _removingStudent = report.userId;
      _notice = null;
    });
    try {
      await TeacherRosterService(
        widget.client,
        widget.teacherId,
      ).remove(report);
      await _sync.sync();
      if (mounted) {
        setState(
          () => _notice = '${report.name} was removed from your roster.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _notice =
              'Could not remove ${report.name}. Check your connection and apply the latest Supabase migration.',
        );
      }
    } finally {
      if (mounted) _updateDetails(() => _removingStudent = null);
    }
  }

  void _openStudent(TeacherLearnerReport report) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StudentDetailScreen(
          report: report,
          syncedAt: _sync.snapshot!.syncedAt,
          exportDirectory: _sync.cache.directory,
        ),
      ),
    );
  }

  Future<void> _openContent(String title, Widget Function() content) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: Text(title),
            backgroundColor: const Color(0xFF7658D9),
            foregroundColor: Colors.white,
          ),
          backgroundColor: const Color(0xFFE8F3FF),
          body: AnimatedBuilder(
            animation: Listenable.merge([_sync, _detailChanges]),
            builder: (_, _) => SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: content(),
            ),
          ),
        ),
      ),
    );
  }

  void _openRoster({bool practice = false}) {
    setState(() {
      _filter = practice ? 'Needs practice' : 'All learners';
      _search.clear();
      _visibleStudents = 50;
    });
    _openContent('Students', _roster);
  }

  void _openNotifications() {
    _openContent(
      'Student updates',
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Updates appear after each successful sync.'),
              ),
              TextButton(
                onPressed: _sync.markNotificationsRead,
                child: const Text('Mark all read'),
              ),
            ],
          ),
          if (_sync.notifications.isEmpty)
            const MenuPanel(child: Text('No new student updates yet.')),
          for (final notice in _sync.notifications)
            Card(
              child: ListTile(
                leading: Icon(
                  notice['read'] == true
                      ? Icons.notifications_none
                      : Icons.notifications_active,
                  color: const Color(0xFF7658D9),
                ),
                title: Text(
                  '${notice['name']}',
                  style: TextStyle(
                    fontWeight: notice['read'] == true
                        ? FontWeight.normal
                        : FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  '${notice['message']} • ${teacherDate(DateTime.tryParse('${notice['at']}'))}',
                ),
                onTap: () {
                  final reports =
                      _sync.snapshot?.reports ?? <TeacherLearnerReport>[];
                  final matching = reports.where(
                    (r) =>
                        r.userId == notice['userId'] &&
                        r.learner == notice['learner'],
                  );
                  if (matching.isNotEmpty) {
                    _sync.markNotificationRead(notice);
                    _openStudent(matching.first);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'This student is no longer in your roster.',
                        ),
                      ),
                    );
                  }
                },
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _signOut() async {
    try {
      await widget.client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'Sign-out failed. Please try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _sync,
    builder: (context, _) => Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/backgrounds/back.png',
              fit: BoxFit.cover,
            ),
          ),
          const Positioned.fill(child: ColoredBox(color: Color(0xCFEAF7FF))),
          SafeArea(
            child: Column(
              children: [
                if (_notice != null)
                  MaterialBanner(
                    content: Text(
                      _notice!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => setState(() => _notice = null),
                        child: const Text('DISMISS'),
                      ),
                    ],
                  ),
                Expanded(
                  child: TeacherOverview(
                    sync: _sync,
                    onStudents: () => _openRoster(),
                    onPractice: () => _openRoster(practice: true),
                    onSessions: () => _openContent(
                      'Class learning by session',
                      _classSessionPerformance,
                    ),
                    onHistory: () => _openContent(
                      'Sync details',
                      () => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_sync.error != null)
                            MenuPanel(child: Text(_sync.error!)),
                          Text(
                            'Last successful sync: ${teacherDate(_sync.snapshot?.syncedAt)}',
                          ),
                          const Text('Automatic sync every minute.'),
                          SelectableText(
                            'Local data: ${_sync.cache.directory.path}',
                          ),
                          _history(),
                        ],
                      ),
                    ),
                    onNotifications: _openNotifications,
                    onExport: _export,
                    onSignOut: _signOut,
                    onStudent: _openStudent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _classSessionPerformance() {
    final students =
        _sync.snapshot?.reports
            .where((student) => student.hasDetails)
            .toList() ??
        <TeacherLearnerReport>[];
    return MenuPanel(
      color: const Color(0xFF7658D9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Class learning by session',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
          Text(
            students.isEmpty
                ? 'Session graphs appear after students upload full learning data.'
                : 'Combined accuracy and average completion for ${students.length} synced learners.',
          ),
          const SizedBox(height: 16),
          for (final session in SessionCurriculum.order)
            Builder(
              builder: (context) {
                final rows = [
                  for (final student in students) student.sessionStats(session),
                ];
                final answers = rows.fold<int>(
                  0,
                  (sum, row) => sum + row.answers,
                );
                final correct = rows.fold<int>(
                  0,
                  (sum, row) => sum + row.correct,
                );
                final completion = rows.isEmpty
                    ? 0.0
                    : rows.fold<int>(0, (sum, row) => sum + row.completed) /
                          (rows.length * 5);
                final accuracy = answers == 0 ? null : correct / answers;
                final color = accuracy == null
                    ? const Color(0xFF9AA8B5)
                    : accuracy >= .8
                    ? const Color(0xFF22B774)
                    : accuracy >= .6
                    ? const Color(0xFFFF9633)
                    : const Color(0xFFEE6262);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .8),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: color,
                        foregroundColor: Colors.white,
                        child: Text(
                          '$session',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              SessionCurriculum.topic(session).en,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 5),
                            LinearProgressIndicator(
                              value: accuracy ?? 0,
                              minHeight: 9,
                              borderRadius: BorderRadius.circular(9),
                              color: color,
                              backgroundColor: const Color(0xFFDCE7F0),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${accuracy == null ? 'No answers' : '${(accuracy * 100).round()}% accuracy'} • ${(completion * 100).round()}% average completion',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _roster() {
    final query = _search.text.trim().toLowerCase();
    final reports =
        (_sync.snapshot?.reports ?? [])
            .where(
              (student) =>
                  (query.isEmpty ||
                      '${student.name} ${student.learner}'
                          .toLowerCase()
                          .contains(query)) &&
                  (_filter == 'All learners' ||
                      _filter == 'Needs practice' &&
                          student.total > 0 &&
                          student.accuracy < .8 ||
                      _filter == 'Ready' &&
                          student.total > 0 &&
                          student.accuracy >= .8),
            )
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    return MenuPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Your students',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F3FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${reports.length} shown',
                  style: const TextStyle(
                    color: Color(0xFF2367B3),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _search,
            onChanged: (_) => _updateDetails(() => _visibleStudents = 50),
            decoration: const InputDecoration(
              labelText: 'Search name or learner ID',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final option in ['All learners', 'Needs practice', 'Ready'])
                ChoiceChip(
                  label: Text(option),
                  selected: _filter == option,
                  onSelected: (_) => _updateDetails(() {
                    _filter = option;
                    _visibleStudents = 50;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (reports.isEmpty)
            Padding(
              padding: const EdgeInsets.all(28),
              child: Text(
                _sync.snapshot == null
                    ? 'Students appear automatically after their game uploads progress. Press Sync now to download the class roster.'
                    : query.isNotEmpty || _filter != 'All learners'
                    ? 'No students match this search or filter.'
                    : 'No students have synced yet. Open the student game online and let automatic sync finish.',
              ),
            ),
          for (final report in reports.take(_visibleStudents))
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Color(0xFFD9E8F5), width: 1.5),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.all(14),
                leading: CircleAvatar(
                  radius: 25,
                  backgroundColor: report.total == 0
                      ? const Color(0xFFE8EDF2)
                      : report.accuracy >= .8
                      ? const Color(0xFFC9F4DF)
                      : const Color(0xFFFFE0BE),
                  child: Text(
                    report.name.isEmpty
                        ? '?'
                        : report.name.substring(0, 1).toUpperCase(),
                  ),
                ),
                title: Text(
                  report.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${report.learner} • ${report.total} answers • ${report.total == 0 ? 'No answers yet' : '${(report.accuracy * 100).round()}% correct'}\nStudent saved: ${teacherDate(report.studentUpdatedAt)}${report.hasDetails ? '' : ' • Full detail not yet uploaded'}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _StatusBadge(report: report),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Remove student',
                      onPressed: _removingStudent == null && !_sync.syncing
                          ? () => _removeStudent(report)
                          : null,
                      color: const Color(0xFFD94B4B),
                      icon: _removingStudent == report.userId
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.person_remove_outlined),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => StudentDetailScreen(
                      report: report,
                      syncedAt: _sync.snapshot!.syncedAt,
                      exportDirectory: _sync.cache.directory,
                    ),
                  ),
                ),
              ),
            ),
          if (reports.length > _visibleStudents)
            MenuAction(
              title: 'SHOW MORE STUDENTS',
              icon: Icons.expand_more_rounded,
              onPressed: () => _updateDetails(() => _visibleStudents += 50),
            ),
        ],
      ),
    );
  }

  Widget _history() => MenuPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Sync history',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        if (_sync.history.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('No sync attempts recorded yet.'),
          ),
        for (final entry in _sync.history)
          ListTile(
            leading: Icon(
              entry['success'] == true
                  ? Icons.check_circle_rounded
                  : Icons.cloud_off_rounded,
              color: entry['success'] == true
                  ? Colors.green
                  : Colors.deepOrange,
            ),
            title: Text(teacherDate(DateTime.tryParse('${entry['at']}'))),
            subtitle: Text(
              entry['success'] == true
                  ? '${entry['students']} students downloaded and saved'
                  : '${entry['message']}',
            ),
          ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.report});

  final TeacherLearnerReport report;

  @override
  Widget build(BuildContext context) {
    final (label, color) = report.total == 0
        ? ('NEW', const Color(0xFF687889))
        : report.accuracy >= .8
        ? ('READY', const Color(0xFF168B58))
        : ('PRACTICE', const Color(0xFFCF6816));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
