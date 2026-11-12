import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 캐릭터 목소리. 기기·브라우저에 설치된 한국어 음성을 쓴다(API 키 불필요).
class Voice {
  static const _key = 'voice_enabled_v1';
  static final FlutterTts _tts = FlutterTts();
  static bool _ready = false;
  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);

  static Future<void> init() async {
    try {
      final p = await SharedPreferences.getInstance();
      enabled.value = p.getBool(_key) ?? true;
    } catch (_) {}
  }

  static Future<void> setEnabled(bool v) async {
    enabled.value = v;
    if (!v) await stop();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_key, v);
    } catch (_) {}
  }

  static Future<void> _prepare() async {
    if (_ready) return;
    try {
      await _tts.setLanguage('ko-KR');
      await _tts.setSpeechRate(kIsWeb ? 1.0 : 0.5);
      await _tts.setVolume(1.0);
    } catch (_) {}
    _ready = true;
  }

  /// [force]가 true면 음소거 상태여도 읽는다(스피커 버튼을 직접 눌렀을 때).
  static Future<void> speak(
    String text, {
    double pitch = 1.1,
    bool force = false,
  }) async {
    if (!enabled.value && !force) return;
    final clean = text
        .replaceAll(RegExp(r'[①-⑳㉠-㉯\[\]<>*_#•"]'), ' ')
        .replaceAll('→', ', ')
        .replaceAll('=', ', ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.isEmpty) return;
    try {
      await _prepare();
      await _tts.stop();
      await _tts.setPitch(pitch);
      await _tts.speak(clean);
    } catch (_) {}
  }

  static Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
