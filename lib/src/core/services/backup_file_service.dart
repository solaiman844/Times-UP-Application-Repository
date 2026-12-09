import 'package:flutter/services.dart';

class BackupFileService {
  static const _channel = MethodChannel('mathlab/device');
  static Future<String?> pick() => _channel.invokeMethod<String>('importJson');
  static Future<bool> save(String learner, String content) async =>
      await _channel.invokeMethod<bool>('exportJson', {
        'filename': 'mathlab-$learner.json',
        'content': content,
      }) ??
      false;
}
