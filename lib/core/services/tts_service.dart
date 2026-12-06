import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

enum VoiceLang { english, marathi }

class VoiceStatus {
  final bool englishIndia, englishAny, marathi;
  const VoiceStatus({this.englishIndia = false, this.englishAny = false, this.marathi = false});
}

/// Text-to-speech. Only one utterance plays at a time (no overlapping teacher audio).
abstract class TtsService {
  /// Word-level progress (start/end character offsets) for read-along highlighting, where supported.
  ValueListenable<(int, int)?> get progress;
  ValueListenable<bool> get speaking;
  Future<void> speak(String text, {VoiceLang lang = VoiceLang.english, bool slow = false});
  Future<void> stop();
  Future<VoiceStatus> checkVoices();
  set rate(double r);
}

class FlutterTtsService implements TtsService {
  final FlutterTts _tts = FlutterTts();
  final _progress = ValueNotifier<(int, int)?>(null);
  final _speaking = ValueNotifier<bool>(false);
  double _rate = 0.42;
  VoiceStatus? _status;
  bool _init = false;

  @override
  ValueListenable<(int, int)?> get progress => _progress;
  @override
  ValueListenable<bool> get speaking => _speaking;
  @override
  set rate(double r) => _rate = r;

  Future<void> _ensureInit() async {
    if (_init) return;
    _init = true;
    await _tts.awaitSpeakCompletion(true);
    _tts.setStartHandler(() => _speaking.value = true);
    _tts.setCompletionHandler(() {
      _speaking.value = false;
      _progress.value = null;
    });
    _tts.setCancelHandler(() => _speaking.value = false);
    _tts.setErrorHandler((_) => _speaking.value = false);
    _tts.setProgressHandler((text, start, end, word) => _progress.value = (start, end));
  }

  @override
  Future<VoiceStatus> checkVoices() async {
    if (_status != null) return _status!;
    await _ensureInit();
    bool avail(String l) => false;
    try {
      final enIn = await _tts.isLanguageAvailable('en-IN') == true;
      final en = enIn || await _tts.isLanguageAvailable('en-US') == true || await _tts.isLanguageAvailable('en-GB') == true;
      final mr = await _tts.isLanguageAvailable('mr-IN') == true;
      _status = VoiceStatus(englishIndia: enIn, englishAny: en, marathi: mr);
    } catch (_) {
      _status = VoiceStatus(englishAny: avail('en'));
    }
    return _status!;
  }

  @override
  Future<void> speak(String text, {VoiceLang lang = VoiceLang.english, bool slow = false}) async {
    if (text.trim().isEmpty) return;
    await _ensureInit();
    final st = await checkVoices();
    await _tts.stop();
    if (lang == VoiceLang.marathi) {
      if (!st.marathi) return; // caller shows Marathi text instead
      await _tts.setLanguage('mr-IN');
    } else {
      await _tts.setLanguage(st.englishIndia ? 'en-IN' : 'en-US');
    }
    await _tts.setSpeechRate(slow ? _rate * 0.7 : _rate);
    await _tts.setPitch(1.1);
    _speaking.value = true;
    try {
      await _tts.speak(text);
    } finally {
      _speaking.value = false;
      _progress.value = null;
    }
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
    _speaking.value = false;
    _progress.value = null;
  }
}

/// Silent implementation used in tests and when audio is unavailable.
class SilentTtsService implements TtsService {
  final spoken = <String>[];
  final _p = ValueNotifier<(int, int)?>(null);
  final _s = ValueNotifier<bool>(false);
  @override
  ValueListenable<(int, int)?> get progress => _p;
  @override
  ValueListenable<bool> get speaking => _s;
  @override
  set rate(double r) {}
  @override
  Future<void> speak(String text, {VoiceLang lang = VoiceLang.english, bool slow = false}) async => spoken.add(text);
  @override
  Future<void> stop() async {}
  @override
  Future<VoiceStatus> checkVoices() async => const VoiceStatus(englishIndia: true, englishAny: true, marathi: true);
}
