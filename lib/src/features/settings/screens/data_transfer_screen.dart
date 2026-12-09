import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/services/backup_file_service.dart';
import '../../../core/services/export_service.dart';
import '../../../core/services/learner_backup.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/menu_page.dart';

class DataTransferScreen extends StatefulWidget {
  const DataTransferScreen({super.key});
  @override
  State<DataTransferScreen> createState() => _DataTransferScreenState();
}

class _DataTransferScreenState extends State<DataTransferScreen> {
  final input = TextEditingController();
  final store = LearningStore.instance;
  LearnerBackup? preview;
  bool busy = false;
  String? message;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String> Function() operation) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final result = await operation();
      if (mounted) setState(() => message = result);
    } on FormatException catch (error) {
      if (mounted) setState(() => message = error.message);
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => message =
              'File selection is available on Android. Use Copy backup or paste JSON below on this platform.',
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => message =
              error.message ??
              'Could not open the selected file. Please try again.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'Could not complete the transfer. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _validate() {
    setState(() {
      preview = null;
      try {
        preview = LearnerBackup.parse(input.text);
        message = null;
      } on FormatException catch (error) {
        message = error.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) => MenuPage(
    title: 'IMPORT / EXPORT DATA',
    children: [
      MenuPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Active learner: ${store.learner}',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            const Text(
              'JSON includes all answers, session records, unlocks and adventure stars for this learner. Scores, achievements and mistakes are calculated from those records.',
            ),
            const SizedBox(height: 10),
            const Text(
              'Import merges by learner ID and keeps the highest progress. Existing in-progress activities stay on this device; imported drafts and device settings are not restored.',
            ),
          ],
        ),
      ),
      MenuAction(
        title: 'SAVE JSON BACKUP',
        icon: Icons.save_alt_rounded,
        onPressed: busy
            ? null
            : () => _run(() async {
                final content = await store.exportBackup();
                final saved = await BackupFileService.save(
                  store.learner,
                  content,
                );
                return saved ? 'JSON backup saved.' : 'Export cancelled.';
              }),
      ),
      MenuAction(
        title: 'COPY JSON BACKUP',
        icon: Icons.copy_rounded,
        onPressed: busy
            ? null
            : () => _run(() async {
                await Clipboard.setData(
                  ClipboardData(text: await store.exportBackup()),
                );
                return 'Backup copied. Save it as a .json file or paste it into the dashboard importer.';
              }),
      ),
      MenuAction(
        title: 'COPY ANSWERS CSV',
        icon: Icons.table_chart_rounded,
        onPressed: busy
            ? null
            : () => _run(() async {
                await Clipboard.setData(
                  ClipboardData(text: ExportService.csv(store)),
                );
                return 'Practice answers CSV copied. Use JSON for the complete eight-session records.';
              }),
      ),
      MenuAction(
        title: 'CHOOSE JSON FILE',
        icon: Icons.file_open_rounded,
        color: const Color(0xFF22B774),
        onPressed: busy
            ? null
            : () => _run(() async {
                final source = await BackupFileService.pick();
                preview = null;
                if (source == null) return 'Import cancelled.';
                input.text = source;
                preview = LearnerBackup.parse(source);
                return 'Backup validated. Review the learner below, then merge.';
              }),
      ),
      MenuPanel(
        child: Column(
          children: [
            TextField(
              controller: input,
              minLines: 4,
              maxLines: 8,
              enabled: !busy,
              decoration: const InputDecoration(
                labelText: 'Paste Times UP JSON backup',
                alignLabelWithHint: true,
                filled: true,
              ),
              onChanged: (_) => setState(() => preview = null),
            ),
            const SizedBox(height: 18),
            MenuAction(
              title: 'VALIDATE DATA',
              icon: Icons.fact_check_rounded,
              onPressed: busy ? null : _validate,
            ),
            if (preview case final backup?) ...[
              Text(
                'Learner: ${backup.learner}\n${backup.answerCount} practice answers\n${backup.recordCount} session records',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 14),
              MenuAction(
                title: 'MERGE IMPORTED DATA',
                icon: Icons.download_done_rounded,
                color: const Color(0xFF22B774),
                onPressed: busy
                    ? null
                    : () => _run(() async {
                        await store.importBackup(backup);
                        preview = null;
                        input.clear();
                        return backup.learner == store.learner
                            ? 'Progress merged for ${backup.learner}.'
                            : 'Progress merged for ${backup.learner}. Your active learner is still ${store.learner}.';
                      }),
              ),
              if (backup.learner != store.learner)
                MenuAction(
                  title: 'OPEN IMPORTED LEARNER',
                  icon: Icons.person_rounded,
                  onPressed: busy
                      ? null
                      : () => _run(() async {
                          await store.importBackup(backup);
                          await store.switchLearner(backup.learner);
                          preview = null;
                          input.clear();
                          return 'Progress merged. Active learner: ${store.learner}.';
                        }),
                ),
            ],
          ],
        ),
      ),
      if (busy) const Center(child: CircularProgressIndicator()),
      if (message != null)
        MenuPanel(child: Text(message!, textAlign: TextAlign.center)),
    ],
  );
}
