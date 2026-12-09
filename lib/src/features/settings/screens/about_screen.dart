import 'package:flutter/material.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/menu_page.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) => MenuPage(
    title: 'ABOUT THE GAME',
    children: [
      const MenuPanel(
        color: Color(0xFF7658D9),
        child: Column(
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              size: 72,
              color: Color(0xFF7658D9),
            ),
            Text(
              'Times UP Multiplication',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
            ),
            SizedBox(height: 12),
            Text(
              'Build multiplication skills through guided lessons, visual models, practice and games.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      const MenuPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'YOUR LEARNING ADVENTURE',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            SizedBox(height: 12),
            Text(
              'Eight sessions cover times tables, multiplication with and without regrouping, square models, larger numbers, partial products and group challenges.',
            ),
            SizedBox(height: 12),
            Text(
              'Each session follows Diagnostic, Learn, Explore, Simulate and Play. Finish activities to unlock the next step. Lessons support English, Filipino and bilingual text.',
            ),
            SizedBox(height: 12),
            Text(
              'Use Profile to view your status, achievements and mistakes. Review feedback and retry questions to keep improving.',
            ),
          ],
        ),
      ),
      const MenuPanel(
        color: Color(0xFF22B774),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'YOUR PROGRESS',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            SizedBox(height: 12),
            Text(
              'Progress is saved on this device. Export a JSON backup in Settings to keep a portable copy. Import merges saved progress without lowering unlocked levels.',
            ),
            SizedBox(height: 12),
            Text(
              'When cloud sync is configured, saved progress uploads when a connection is available. A teacher dashboard can read students assigned to an approved teacher account.',
            ),
            SizedBox(height: 12),
            Text(
              'Device audio and graphics preferences stay on this device. Keep backup files private because session records may include group member names.',
            ),
          ],
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: SizedBox.square(
          dimension: 48,
          child: OutlinedButton(
            key: const ValueKey('review-mode-button'),
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              foregroundColor: const Color(0xFF7658D9),
              backgroundColor: Colors.white.withValues(alpha: .85),
              side: const BorderSide(color: Color(0xFF7658D9), width: 2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            onPressed: AudioService.tap(
              () => showDialog<void>(
                context: context,
                builder: (_) => const _ReviewModeDialog(),
              ),
            ),
            child: const Text(
              '?',
              semanticsLabel: 'Open game review controls',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ),
    ],
  );
}

class _ReviewModeDialog extends StatefulWidget {
  const _ReviewModeDialog();

  @override
  State<_ReviewModeDialog> createState() => _ReviewModeDialogState();
}

class _ReviewModeDialogState extends State<_ReviewModeDialog> {
  bool _saving = false;
  String? _error;

  Future<void> _setEnabled(bool enabled) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await LearningStore.instance.setReviewModeEnabled(enabled);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LearningStore.instance,
    builder: (context, _) {
      final enabled = LearningStore.instance.reviewModeEnabled;
      return PopScope(
        canPop: !_saving,
        child: AlertDialog(
          title: const Text('Game review'),
          scrollable: true,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Unlock all 8 sessions, every activity, all 4 practice levels '
                'and all 40 adventure levels. Review lesson pages without '
                'completing their practice first.',
              ),
              const SizedBox(height: 16),
              Text(
                enabled ? 'Review mode is ON' : 'Review mode is OFF',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: enabled ? const Color(0xFF178554) : null,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'This setting stays on this device for all learners, even after '
                'restarting. Turning it off restores normal progress locks.',
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saving
                      ? null
                      : AudioService.tap(() => _setEnabled(!enabled)),
                  icon: Icon(
                    enabled
                        ? Icons.lock_reset_rounded
                        : Icons.lock_open_rounded,
                  ),
                  label: Text(
                    _saving
                        ? 'SAVING...'
                        : enabled
                        ? 'RESTORE NORMAL LOCKS'
                        : 'UNLOCK EVERYTHING',
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: _saving
                  ? null
                  : AudioService.tap(() => Navigator.pop(context)),
              child: const Text('CLOSE'),
            ),
          ],
        ),
      );
    },
  );
}
