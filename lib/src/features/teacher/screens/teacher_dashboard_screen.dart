import '../../../core/services/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/export_service.dart';
import '../../../shared/widgets/game_card.dart';
import '../../settings/screens/data_transfer_screen.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});
  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final store = LearningStore.instance;
  final id = TextEditingController();
  String message = '';
  bool busy = false;
  @override
  void initState() {
    super.initState();
    id.text = store.learner;
  }

  @override
  void dispose() {
    id.dispose();
    super.dispose();
  }

  Future<void> export() async {
    setState(() => busy = true);
    try {
      final saved = await ExportService.save(store);
      if (mounted) {
        setState(() => message = saved ? 'CSV saved.' : 'Export cancelled.');
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => message =
              'File export is available on Android. Use Copy CSV on this platform.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'Could not save the file. Try again or use Copy CSV.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final misses = <String, int>{};
    for (final response in store.responses.where(
      (response) => !response.correct,
    )) {
      misses.update(response.prompt, (v) => v + 1, ifAbsent: () => 1);
    }
    final ranked = misses.keys.toList()
      ..sort((a, b) => misses[b]!.compareTo(misses[a]!));
    return LearningPage(
      title: 'Teacher dashboard',
      children: [
        const Text(
          'This device only · use an ID or nickname, never a full name.',
          style: TextStyle(fontSize: 18),
        ),
        TextField(
          controller: id,
          maxLength: 20,
          decoration: const InputDecoration(labelText: 'Learner ID / nickname'),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9_-]')),
          ],
        ),
        FilledButton(
          onPressed: AudioService.tap(
            busy
                ? null
                : () async {
                    setState(() => busy = true);
                    try {
                      await store.switchLearner(id.text.trim());
                      if (mounted) {
                        setState(() => message = 'Loaded ${store.learner}.');
                      }
                    } catch (_) {
                      if (mounted) {
                        setState(
                          () => message =
                              'Use an ID with 1–20 letters or numbers.',
                        );
                      }
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
          ),
          child: const Text('Load / create learner'),
        ),
        Text(message, style: const TextStyle(fontSize: 18)),
        const SizedBox(height: 16),
        Text(
          'Progress for ${store.learner}',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        for (final mode in ['pretest', 'posttest'])
          Card(
            child: ListTile(
              title: Text(
                mode == 'pretest'
                    ? 'Latest completed pre-test'
                    : 'Latest completed post-test',
              ),
              subtitle: Text(
                store.assessment(mode).isEmpty
                    ? 'Not completed yet'
                    : '${store.assessment(mode).where((a) => a.correct).length} / ${store.assessment(mode).length} correct',
              ),
            ),
          ),
        Text('Diagnostic starting level: ${store.startingLevel}'),
        const Text(
          'Levels unlock through practice mastery. Assessments suggest a starting point; they do not bypass the practice sets.',
        ),
        const SizedBox(height: 16),
        const Text(
          'Accuracy and time · all recorded first answers',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        for (int level = 1; level <= 4; level++) _levelCard(level),
        const SizedBox(height: 12),
        const Text(
          'Most-missed facts / problems',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        if (ranked.isEmpty) const Text('No missed answers recorded.'),
        for (final fact in ranked.take(8))
          ListTile(title: Text(fact), trailing: Text('${misses[fact]} misses')),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => openActivity(context, const DataTransferScreen()),
          icon: const Icon(Icons.import_export_rounded),
          label: const Text('Import / export complete JSON'),
        ),
        FilledButton.icon(
          onPressed: AudioService.tap(busy ? null : export),
          icon: const Icon(Icons.download),
          label: const Text('Save CSV'),
        ),
        OutlinedButton(
          onPressed: AudioService.tap(() async {
            await Clipboard.setData(
              ClipboardData(text: ExportService.csv(store)),
            );
            if (mounted) setState(() => message = 'CSV copied.');
          }),
          child: const Text('Copy CSV'),
        ),
        const Text(
          'CSV contains practice-mode answers. Use complete JSON for all eight-session answers, group records and unlocks. Cloud sync uploads when configured.',
        ),
      ],
    );
  }

  Widget _levelCard(int level) {
    final attempts = store.attempts
        .where((a) => a.question.level == level)
        .toList();
    final correct = attempts.where((a) => a.correct).length;
    final average = attempts.isEmpty
        ? 0.0
        : attempts.fold<double>(0, (sum, a) => sum + a.seconds) /
              attempts.length;
    return Card(
      child: ListTile(
        title: Text('Level $level'),
        subtitle: Text(
          attempts.isEmpty
              ? 'No attempts yet'
              : '${(100 * correct / attempts.length).round()}% · $correct/${attempts.length} correct · ${average.toStringAsFixed(1)} seconds/problem',
        ),
      ),
    );
  }
}
