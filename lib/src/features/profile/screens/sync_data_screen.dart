import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/storage_service.dart';
import '../../../core/services/sync_service.dart';
import '../../../shared/widgets/menu_page.dart';

class SyncDataScreen extends StatefulWidget {
  const SyncDataScreen({super.key});

  @override
  State<SyncDataScreen> createState() => _SyncDataScreenState();
}

class _SyncDataScreenState extends State<SyncDataScreen> {
  bool busy = false;
  String? message;

  Future<void> _sync() async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final result = await LearningStore.instance.syncAllLearners();
      if (!mounted) return;
      setState(() => message = _resultMessage(result));
    } catch (_) {
      if (mounted) setState(() => message = 'Progress could not be saved.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: SyncService.instance,
    builder: (context, _) {
      final sync = SyncService.instance;
      final details = _stateDetails(sync.state);
      return MenuPage(
        title: 'Sync data',
        children: [
          MenuAction(
            onPressed: busy ? null : _sync,
            icon: Icons.sync_rounded,
            title: busy ? 'Syncing…' : 'Sync now',
          ),
          if (busy) const Center(child: CircularProgressIndicator()),
          Icon(details.$1, size: 84, color: details.$2),
          Text(
            details.$3,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Text(
            sync.isConfigured
                ? 'Tap Sync now to save your name, answers and game progress online. You can keep playing offline.'
                : 'Cloud sync is not configured yet. Progress is safe on this device and will be queued until Supabase is connected.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
          if (message != null) ...[
            const SizedBox(height: 12),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
          if (sync.state == SyncState.error && sync.lastError != null) ...[
            const SizedBox(height: 12),
            MenuPanel(
              color: const Color(0xFFFF7043),
              child: Text(sync.lastError!),
            ),
          ],
          if (sync.lastSyncedAt case final lastSynced?) ...[
            const SizedBox(height: 10),
            Text(
              'Last synced: ${_timeLabel(lastSynced)}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF537084)),
            ),
          ],
          const SizedBox(height: 20),
          if (sync.lastSyncedLearners.isNotEmpty)
            Text(
              'Students uploaded: ${sync.lastSyncedLearners.join(', ')}',
              textAlign: TextAlign.center,
            ),
          MenuPanel(
            color: const Color(0xFF22B774),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                children: [
                  _DataRow(
                    icon: Icons.person_rounded,
                    label: 'Student name and profile',
                  ),
                  _DataRow(
                    icon: Icons.insights_rounded,
                    label: 'Every answer, student status and scores',
                  ),
                  _DataRow(
                    icon: Icons.workspace_premium_rounded,
                    label: 'Achievements',
                  ),
                  _DataRow(
                    icon: Icons.layers_rounded,
                    label: 'Levels and sessions',
                  ),
                  _DataRow(
                    icon: Icons.replay_rounded,
                    label: 'Mistakes from each session',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (sync.studentUserId case final userId?) ...[
            MenuPanel(
              child: SelectableText(
                'Teacher roster identity\nDevice user ID: $userId\nLearner ID: ${LearningStore.instance.learner}',
              ),
            ),
            MenuAction(
              title: 'COPY ROSTER IDENTITY',
              icon: Icons.copy_rounded,
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(
                    text:
                        'student_user_id=$userId\nlearner_id=${LearningStore.instance.learner}',
                  ),
                );
                if (mounted) {
                  setState(
                    () => message =
                        'Roster identity copied. Share it with your teacher.',
                  );
                }
              },
            ),
          ],
        ],
      );
    },
  );

  static (IconData, Color, String) _stateDetails(SyncState state) =>
      switch (state) {
        SyncState.syncing => (
          Icons.sync_rounded,
          const Color(0xFF397FC9),
          'Syncing progress',
        ),
        SyncState.synced => (
          Icons.cloud_done_rounded,
          const Color(0xFF39B87C),
          'Progress is synced',
        ),
        SyncState.pending => (
          Icons.cloud_upload_rounded,
          const Color(0xFFFFB52E),
          'Waiting to upload',
        ),
        SyncState.offline => (
          Icons.cloud_off_rounded,
          const Color(0xFFFF7043),
          'Saved offline',
        ),
        SyncState.error => (
          Icons.sync_problem_rounded,
          const Color(0xFFFF7043),
          'Sync needs attention',
        ),
        SyncState.disabled => (
          Icons.save_rounded,
          const Color(0xFF7658D9),
          'Saved on this device',
        ),
        SyncState.idle => (
          Icons.cloud_queue_rounded,
          const Color(0xFF46BA8B),
          'Ready to sync',
        ),
      };

  static String _resultMessage(SyncResult result) => switch (result) {
    SyncResult.synced ||
    SyncResult.nothingPending => 'Your student data is saved in Supabase.',
    SyncResult.notConfigured =>
      'Saved locally. Cloud sync will activate after Supabase is configured.',
    SyncResult.offline =>
      'You are offline. Your data is safe here. Try again when connected.',
    SyncResult.failed =>
      'Upload did not finish. Your data is safe on this device.',
  };

  static String _timeLabel(DateTime value) {
    final local = value.toLocal();
    final hour = local.hour == 0
        ? 12
        : local.hour > 12
        ? local.hour - 12
        : local.hour;
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.month}/${local.day}/${local.year} $hour:$minute ${local.hour >= 12 ? 'PM' : 'AM'}';
  }
}

class _DataRow extends StatelessWidget {
  const _DataRow({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Icon(icon, color: const Color(0xFF27835D)),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
      ],
    ),
  );
}
