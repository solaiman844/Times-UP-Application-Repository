import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GraphicsSettings {
  static const options = ['Low', 'Medium', 'High'];
  static final quality = ValueNotifier<String>('Medium');

  static Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('graphicsQuality');
    quality.value = options.contains(saved) ? saved! : 'Medium';
  }

  static Future<void> setQuality(String value) async {
    if (!options.contains(value)) throw ArgumentError.value(value);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString('graphicsQuality', value)) {
      throw StateError('Could not save graphics quality.');
    }
    quality.value = value;
  }
}
