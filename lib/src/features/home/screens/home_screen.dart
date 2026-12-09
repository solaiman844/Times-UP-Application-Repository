import '../../../core/services/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../shared/widgets/game_button.dart';
import '../../../shared/widgets/moving_background.dart';
import '../../settings/screens/settings_screen.dart';
import '../../game_selection/screens/game_selection_screen.dart';
import '../../profile/screens/profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  bool _musicEnabled = true;
  double _musicVolume = 0.7;
  bool _musicSettingsLoaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadMusicSettings();
  }

  Future<void> _loadMusicSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    _musicEnabled = prefs.getBool('backgroundMusicEnabled') ?? true;
    _musicVolume = (prefs.getDouble('volume') ?? 0.7).clamp(0.0, 1.0);
    _musicSettingsLoaded = true;
    await AudioService.setMusicVolume(_musicVolume);
    if (_musicEnabled) await AudioService.playMusic(MusicScene.menu);
  }

  Future<void> _setBackgroundMusicEnabled(bool enabled) async {
    if (!mounted) return;
    setState(() => _musicEnabled = enabled);
    await AudioService.setMusicEnabled(enabled);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_musicSettingsLoaded) return;
    if (state == AppLifecycleState.resumed) {
      AudioService.resumeMusic();
    } else {
      AudioService.pauseMusic();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Widget menuButton({required String title, required VoidCallback onPressed}) {
    IconData icon;
    Color topColor;
    Color bottomColor;
    switch (title) {
      case 'PLAY':
        icon = Icons.sports_esports_rounded;
        topColor = const Color(0xFFFFCC55);
        bottomColor = const Color(0xFFFF9633);
        break;
      case 'SETTINGS':
        icon = Icons.settings_rounded;
        topColor = const Color(0xFF7CCBFF);
        bottomColor = const Color(0xFF3989EC);
        break;
      case 'PROFILE':
        icon = Icons.account_circle_rounded;
        topColor = const Color(0xFFC3A8FF);
        bottomColor = const Color(0xFF7658D9);
        break;
      case 'EXIT':
        icon = Icons.logout_rounded;
        topColor = const Color(0xFFFFA1A1);
        bottomColor = const Color(0xFFEE6262);
        break;
      default:
        icon = Icons.star_rounded;
        topColor = Colors.blue;
        bottomColor = Colors.indigo;
    }
    return GameMenuButton(
      title: title,
      icon: icon,
      topColor: topColor,
      bottomColor: bottomColor,
      onPressed: onPressed,
    );
  }

  Future<void> confirmExit(BuildContext context) async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Exit Times UP?'),
        content: const Text('Are you sure you want to exit?'),
        actions: [
          TextButton(
            onPressed: AudioService.tap(
              () => Navigator.pop(dialogContext, false),
            ),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: AudioService.tap(
              () => Navigator.pop(dialogContext, true),
            ),
            child: const Text('EXIT'),
          ),
        ],
      ),
    );
    if (shouldExit == true && context.mounted) {
      await AudioService.pauseMusic();
      if (!context.mounted) return;
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: MovingBackground()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Semantics(
                      image: true,
                      label: 'Times UP Multiplication',
                      child: Image.asset(
                        'assets/images/header_title_text.png',
                        width: 320,
                        height: 225,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 35),
                    menuButton(
                      title: 'PLAY',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => GameSelectionScreen(
                            onMusicChanged: _setBackgroundMusicEnabled,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 25),
                    menuButton(
                      title: 'SETTINGS',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => SettingsScreen(
                              onBackgroundMusicChanged:
                                  _setBackgroundMusicEnabled,
                              onVolumeChanged: (value) {
                                _musicVolume = value;
                                AudioService.setMusicVolume(value);
                              },
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 25),
                    menuButton(
                      title: 'PROFILE',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const ProfileScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 35),
                    menuButton(
                      title: 'EXIT',
                      onPressed: () => confirmExit(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
