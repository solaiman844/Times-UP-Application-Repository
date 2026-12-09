import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class VoicePromptService {
  static const channel = MethodChannel('mathlab/device');
  static Future<bool> speak(String english, String filipino) async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('voiceEnabled') ?? false)) return true;
    final isFilipino = prefs.getString('voiceLanguage') == 'fil';
    try {
      return await channel.invokeMethod<bool>('speak', {
            'text': isFilipino ? filipino : english,
            'language': isFilipino ? 'fil-PH' : 'en-US',
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await channel.invokeMethod<void>('stopVoice');
    } on PlatformException {
      /* Text prompts remain available. */
    } on MissingPluginException {
      /* Non-Android platform. */
    }
  }

  static Future<void> feedback() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('soundEffects') ?? true) {
      await SystemSound.play(SystemSoundType.click);
    }
  }
}
