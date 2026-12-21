import 'package:flutter/services.dart';

class SpeechService {
  SpeechService._();

  static const MethodChannel _channel =
      MethodChannel('cn.ciji.word_checkin/speech');

  static Future<bool> speak(String text, {double rate = 0.92}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    try {
      final result = await _channel.invokeMethod<bool>('speak', {
        'text': trimmed,
        'rate': rate,
      });
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {
      // Ignore on unsupported platforms
    }
  }
}
