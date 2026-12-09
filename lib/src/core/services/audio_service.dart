import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum MusicScene { menu, general, day, fall, night, snow }

class AudioService {
  static bool get _isFlutterTest =>
      WidgetsBinding.instance.runtimeType.toString().contains(
        'TestWidgetsFlutterBinding',
      );
  static Future<AudioPool>? _clickPool;
  static AudioPlayer? _backgroundPlayer;
  static AudioPlayer? _effectPlayer;
  static StreamSubscription<void>? _completionSubscription;
  static Future<void> _musicOperation = Future<void>.value();
  static MusicScene _scene = MusicScene.menu;
  static int _trackIndex = 0;

  static const Map<MusicScene, List<String>> _playlists = {
    MusicScene.menu: [
      'sounds/bg_sound_menu.mp3',
      'sounds/menu_bg.mp3',
    ],
    MusicScene.general: [
      'sounds/Ingame.mp3',
      'sounds/ingame1.mp3',
      'sounds/Ingame2.mp3',
      'sounds/Ingame4.mp3',
    ],
    MusicScene.day: [
      'sounds/day_bg.mp3',
      'sounds/day_bg2.mp3',
    ],
    MusicScene.fall: [
      'sounds/fall_bg.mp3',
      'sounds/fall_bg2.mp3',
    ],
    MusicScene.night: [
      'sounds/night_bg.mp3',
      'sounds/night_bg3.mp3',
      'sounds/night_bg4.mp3',
    ],
    MusicScene.snow: [
      'sounds/snow_bg.mp3',
      'sounds/snow_bg2.mp3',
    ],
  };

  static MusicScene get currentScene => _scene;

  // A null callback stays disabled. Sound never delays the button action.
  static VoidCallback? tap(VoidCallback? action) {
    if (action == null) return null;
    return () {
      unawaited(playClick());
      action();
    };
  }

  static ValueChanged<T>? change<T>(ValueChanged<T>? action) {
    if (action == null) return null;
    return (value) {
      unawaited(playClick());
      action(value);
    };
  }

  static Future<void> playClick() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool('soundEffects') ?? true)) return;
      final volume = (prefs.getDouble('volume') ?? 0.7).clamp(0.0, 1.0);
      if (volume == 0) return;
      final pool = await (_clickPool ??= AudioPool.create(
        source: AssetSource('sounds/click_sound.mp3'),
        minPlayers: 2,
        maxPlayers: 4,
        audioContext: AudioContextConfig(
          focus: AudioContextConfigFocus.mixWithOthers,
        ).build(),
      ));
      if (!(prefs.getBool('soundEffects') ?? true)) return;
      if (pool.currentPlayers.length < 4) await pool.start(volume: volume);
    } catch (error) {
      _clickPool = null;
      debugPrint('Click sound unavailable: $error');
    }
  }

  static Future<void> playMusic(MusicScene scene, {bool restart = false}) {
    final changed = scene != _scene;
    _scene = scene;
    if (changed || restart) _trackIndex = 0;
    if (_isFlutterTest) return Future<void>.value();
    _musicOperation = _musicOperation.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final enabled = prefs.getBool('backgroundMusicEnabled') ?? true;
        final player = await _getBackgroundPlayer();
        if (!enabled) {
          await player.pause();
          return;
        }
        if (changed || restart || player.state == PlayerState.stopped) {
          await _playCurrentTrack(player, prefs);
        } else if (player.state != PlayerState.playing) {
          await player.setVolume(
            (prefs.getDouble('volume') ?? 0.7).clamp(0.0, 1.0),
          );
          await player.resume();
        }
      } catch (error) {
        debugPrint('Background music unavailable: $error');
      }
    });
    return _musicOperation;
  }

  static Future<AudioPlayer> _getBackgroundPlayer() async {
    final existing = _backgroundPlayer;
    if (existing != null) return existing;
    final player = AudioPlayer();
    await player.setReleaseMode(ReleaseMode.stop);
    _completionSubscription = player.onPlayerComplete.listen((_) {
      _musicOperation = _musicOperation.then((_) async {
        try {
          final prefs = await SharedPreferences.getInstance();
          if (!(prefs.getBool('backgroundMusicEnabled') ?? true)) return;
          final tracks = _playlists[_scene]!;
          _trackIndex = (_trackIndex + 1) % tracks.length;
          await _playCurrentTrack(player, prefs);
        } catch (error) {
          debugPrint('Could not advance background music: $error');
        }
      });
    });
    _backgroundPlayer = player;
    return player;
  }

  static Future<void> _playCurrentTrack(
    AudioPlayer player,
    SharedPreferences prefs,
  ) async {
    final tracks = _playlists[_scene]!;
    _trackIndex %= tracks.length;
    await player.stop();
    await player.play(
      AssetSource(tracks[_trackIndex]),
      volume: (prefs.getDouble('volume') ?? 0.7).clamp(0.0, 1.0),
    );
  }

  static Future<void> setMusicEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('backgroundMusicEnabled', enabled);
    if (_isFlutterTest) return;
    if (!enabled) {
      await _backgroundPlayer?.pause();
      return;
    }
    await playMusic(_scene);
  }

  static Future<void> setMusicVolume(double volume) async {
    final value = volume.clamp(0.0, 1.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('volume', value);
    if (_isFlutterTest) return;
    await _backgroundPlayer?.setVolume(value);
  }

  static Future<void> previewMusicVolume(double volume) async {
    if (_isFlutterTest) return;
    await _backgroundPlayer?.setVolume(volume.clamp(0.0, 1.0));
  }

  static Future<void> pauseMusic() async {
    if (_isFlutterTest) return;
    try {
      await _backgroundPlayer?.pause();
    } catch (error) {
      debugPrint('Could not pause background music: $error');
    }
  }

  static Future<void> resumeMusic() => playMusic(_scene);

  static Future<void> playVictory() async {
    if (_isFlutterTest) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool('soundEffects') ?? true)) return;
      final volume = (prefs.getDouble('volume') ?? 0.7).clamp(0.0, 1.0);
      if (volume == 0) return;
      final player = _effectPlayer ??= AudioPlayer();
      await player.stop();
      await player.play(AssetSource('sounds/victory.mp3'), volume: volume);
    } catch (error) {
      debugPrint('Victory sound unavailable: $error');
    }
  }

  static Future<void> dispose() async {
    final pendingPool = _clickPool;
    _clickPool = null;
    await _completionSubscription?.cancel();
    _completionSubscription = null;
    try {
      if (pendingPool != null) await (await pendingPool).dispose();
      await _backgroundPlayer?.dispose();
      await _effectPlayer?.dispose();
    } catch (error) {
      debugPrint('Audio cleanup: $error');
    }
    _backgroundPlayer = null;
    _effectPlayer = null;
  }
}
