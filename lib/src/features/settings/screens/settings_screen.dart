import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/graphics_settings.dart';
import '../../../core/services/voice_prompt_service.dart';
import '../../../shared/widgets/menu_page.dart';
import '../../profile/screens/mistake_review_screen.dart';
import '../../profile/screens/sync_data_screen.dart';
import '../../tutorial/screens/tutorial_screen.dart';
import '../../teacher/screens/teacher_dashboard_screen.dart';
import 'about_screen.dart';
import 'data_transfer_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.onBackgroundMusicChanged,
    this.onVolumeChanged,
  });
  final ValueChanged<bool>? onBackgroundMusicChanged;
  final ValueChanged<double>? onVolumeChanged;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double volume = .7;
  bool music = true,
      effects = true,
      voice = false,
      loaded = false,
      saving = false;
  String language = 'en', quality = 'Medium';
  String? message;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      volume = (prefs.getDouble('volume') ?? .7).clamp(0, 1);
      music = prefs.getBool('backgroundMusicEnabled') ?? true;
      effects = prefs.getBool('soundEffects') ?? true;
      voice = prefs.getBool('voiceEnabled') ?? false;
      language = prefs.getString('voiceLanguage') == 'fil' ? 'fil' : 'en';
      final saved = prefs.getString('graphicsQuality');
      quality = GraphicsSettings.options.contains(saved) ? saved! : 'Medium';
      loaded = true;
    });
  }

  Future<void> _save(Future<void> Function() action) async {
    setState(() {
      saving = true;
      message = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Could not save settings. Please try again.');
      }
    } finally {
      if (mounted) {
        await _load();
        if (mounted) setState(() => saving = false);
      }
    }
  }

  Future<void> _preference(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = value is bool
        ? await prefs.setBool(key, value)
        : await prefs.setString(key, value as String);
    if (!ok) throw StateError('Save failed');
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  bool get enabled => loaded && !saving;

  Widget _toggle(
    String title,
    bool value,
    IconData icon,
    Future<void> Function() action,
  ) => Semantics(
    toggled: value,
    child: MenuAction(
      title: '$title: ${value ? 'ON' : 'OFF'}',
      icon: icon,
      color: value ? const Color(0xFF22B774) : const Color(0xFF7658D9),
      onPressed: enabled ? () => _save(action) : null,
    ),
  );

  @override
  Widget build(BuildContext context) => MenuPage(
    title: 'SETTINGS',
    children: [
      if (!loaded) const Center(child: CircularProgressIndicator()),
      MenuPanel(
        child: Column(
          children: [
            Text(
              'VOLUME  ${(volume * 100).round()}%',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
            ),
            Slider(
              value: volume,
              label: '${(volume * 100).round()}%',
              divisions: 20,
              onChanged: enabled
                  ? (value) {
                      setState(() => volume = value);
                      AudioService.previewMusicVolume(value);
                    }
                  : null,
              onChangeEnd: enabled
                  ? (value) => _save(() async {
                      await AudioService.setMusicVolume(value);
                      widget.onVolumeChanged?.call(value);
                    })
                  : null,
            ),
            _toggle(
              'BACKGROUND MUSIC',
              music,
              Icons.library_music_rounded,
              () async {
                await AudioService.setMusicEnabled(!music);
                widget.onBackgroundMusicChanged?.call(!music);
              },
            ),
            _toggle(
              'SOUND EFFECTS',
              effects,
              Icons.music_note_rounded,
              () => _preference('soundEffects', !effects),
            ),
            _toggle(
              'VOICE PROMPTS',
              voice,
              Icons.record_voice_over_rounded,
              () async {
                await _preference('voiceEnabled', !voice);
                if (voice) await VoicePromptService.stop();
              },
            ),
            const Text(
              'Voice uses an installed offline voice.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            MenuAction(
              title: 'LANGUAGE: ${language == 'en' ? 'ENGLISH' : 'FILIPINO'}',
              icon: Icons.translate_rounded,
              onPressed: enabled
                  ? () => _save(
                      () => _preference(
                        'voiceLanguage',
                        language == 'en' ? 'fil' : 'en',
                      ),
                    )
                  : null,
            ),
            const Text(
              'This changes voice prompts. Lessons have their own language selector.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            MenuAction(
              title: 'TRY VOICE',
              icon: Icons.volume_up_rounded,
              onPressed: enabled && voice
                  ? () async {
                      final available = await VoicePromptService.speak(
                        'Let us learn multiplication!',
                        'Aralin natin ang multiplikasyon!',
                      );
                      if (mounted) {
                        setState(
                          () => message = available
                              ? 'Voice preview played.'
                              : 'No offline voice available. Install an English or Filipino voice in device settings.',
                        );
                      }
                    }
                  : null,
            ),
            const Text(
              'GRAPHICS QUALITY',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
            ),
            const SizedBox(height: 16),
            for (final option in GraphicsSettings.options)
              Semantics(
                selected: quality == option,
                child: MenuAction(
                  title:
                      '${option.toUpperCase()}${quality == option ? '  ✓' : ''}',
                  icon: quality == option
                      ? Icons.check_circle_rounded
                      : Icons.palette_rounded,
                  color: quality == option
                      ? const Color(0xFF22B774)
                      : const Color(0xFF3989EC),
                  onPressed: enabled
                      ? () => _save(() => GraphicsSettings.setQuality(option))
                      : null,
                ),
              ),
          ],
        ),
      ),
      if (message != null)
        MenuPanel(child: Text(message!, textAlign: TextAlign.center)),
      MenuAction(
        title: 'REVIEW MISTAKES',
        icon: Icons.replay_rounded,
        color: const Color(0xFFEE6262),
        onPressed: () => _open(const MistakeReviewScreen()),
      ),
      MenuAction(
        title: 'IMPORT / EXPORT DATA',
        icon: Icons.import_export_rounded,
        onPressed: () => _open(const DataTransferScreen()),
      ),
      MenuAction(
        title: 'SYNC DATA',
        icon: Icons.sync_rounded,
        color: const Color(0xFF22B774),
        onPressed: () => _open(const SyncDataScreen()),
      ),
      MenuAction(
        title: 'START TUTORIAL',
        icon: Icons.school_rounded,
        color: const Color(0xFF22B774),
        onPressed: () => _open(const TutorialScreen()),
      ),
      MenuAction(
        title: 'TEACHER REPORT',
        icon: Icons.assignment_rounded,
        color: const Color(0xFF7658D9),
        onPressed: () => _open(const TeacherDashboardScreen()),
      ),
      MenuAction(
        title: 'ABOUT THE GAME',
        icon: Icons.info_rounded,
        color: const Color(0xFF7658D9),
        onPressed: () => _open(const AboutScreen()),
      ),
    ],
  );
}
