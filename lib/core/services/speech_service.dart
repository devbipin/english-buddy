import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class SpeechResult {
  final String text;
  final double confidence; // 0..1, or -1 when the recogniser gives none
  const SpeechResult(this.text, this.confidence);
  bool get isEmpty => text.trim().isEmpty;
  /// Low confidence => ask the child to repeat instead of marking wrong.
  bool get lowConfidence => isEmpty || (confidence >= 0 && confidence < 0.45);
}

enum MicState { unavailable, denied, disabledByParent, ready }

/// Speech-to-text. Push-to-talk: listening starts only when the child taps the mic,
/// and the caller stops teacher audio first, so the app never records its own voice.
/// Audio is processed by the device's speech service; the app never stores recordings.
abstract class SpeechService {
  ValueListenable<bool> get listening;
  ValueListenable<double> get level; // 0..1 sound level for the waveform
  Future<MicState> prepare();
  Future<SpeechResult?> listenOnce({String locale = 'en_IN', Duration max = const Duration(seconds: 8)});
  /// True if the phone's recogniser offers [locale] (e.g. `mr_IN` for Marathi).
  Future<bool> supportsLocale(String locale);
  Future<void> cancel();
}

class DeviceSpeechService implements SpeechService {
  final SpeechToText _stt = SpeechToText();
  final _listening = ValueNotifier(false);
  final _level = ValueNotifier(0.0);
  bool? _available;

  @override
  ValueListenable<bool> get listening => _listening;
  @override
  ValueListenable<double> get level => _level;

  @override
  Future<MicState> prepare() async {
    final status = await Permission.microphone.request();
    if (!status.isGranted) return MicState.denied;
    _available ??= await _stt.initialize(onError: (_) => _listening.value = false, onStatus: (s) {
      if (s == 'done' || s == 'notListening') _listening.value = false;
    });
    return _available! ? MicState.ready : MicState.unavailable;
  }

  @override
  Future<SpeechResult?> listenOnce({String locale = 'en_IN', Duration max = const Duration(seconds: 8)}) async {
    if (await prepare() != MicState.ready) return null;
    final done = Completer<SpeechResult?>();
    SpeechRecognitionResult? last;
    final locales = await _stt.locales();
    final ids = locales.map((l) => l.localeId).toSet();
    // English falls back to another English voice; other languages never fall back to English.
    final useLocale = ids.contains(locale) ? locale : (locale.startsWith('en') && ids.contains('en_US') ? 'en_US' : null);
    if (useLocale == null && !locale.startsWith('en')) return null;
    _listening.value = true;
    await _stt.listen(
      listenOptions: SpeechListenOptions(
        localeId: useLocale,
        listenFor: max,
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
      onSoundLevelChange: (l) => _level.value = ((l + 2) / 12).clamp(0.0, 1.0),
      onResult: (r) {
        last = r;
        if (r.finalResult && !done.isCompleted) {
          done.complete(SpeechResult(r.recognizedWords, r.hasConfidenceRating ? r.confidence : -1));
        }
      },
    );
    // Safety net: complete when the recogniser stops without a final result.
    Future<void>(() async {
      final end = DateTime.now().add(max + const Duration(seconds: 2));
      while (!done.isCompleted && DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!_stt.isListening && !done.isCompleted) {
          await Future<void>.delayed(const Duration(milliseconds: 400));
          if (!done.isCompleted) {
            done.complete(last == null ? const SpeechResult('', 0) : SpeechResult(last!.recognizedWords, -1));
          }
        }
      }
      if (!done.isCompleted) {
        await _stt.stop();
        done.complete(last == null ? const SpeechResult('', 0) : SpeechResult(last!.recognizedWords, -1));
      }
    });
    final r = await done.future;
    _listening.value = false;
    _level.value = 0;
    return r;
  }

  @override
  Future<bool> supportsLocale(String locale) async {
    if (await prepare() != MicState.ready) return false;
    final ids = (await _stt.locales()).map((l) => l.localeId.replaceAll('-', '_')).toSet();
    return ids.contains(locale);
  }

  @override
  Future<void> cancel() async {
    await _stt.cancel();
    _listening.value = false;
  }
}

/// Test double / text-only mode.
class FakeSpeechService implements SpeechService {
  final List<SpeechResult?> queue;
  MicState state;
  Set<String> locales;
  final List<String> requestedLocales = [];
  FakeSpeechService({List<SpeechResult?>? queue, this.state = MicState.ready, Set<String>? locales})
      : queue = queue ?? [],
        locales = locales ?? {'en_IN', 'mr_IN'};
  final _l = ValueNotifier(false);
  final _v = ValueNotifier(0.0);
  @override
  ValueListenable<bool> get listening => _l;
  @override
  ValueListenable<double> get level => _v;
  @override
  Future<MicState> prepare() async => state;
  @override
  Future<SpeechResult?> listenOnce({String locale = 'en_IN', Duration max = const Duration(seconds: 8)}) async {
    requestedLocales.add(locale);
    return state != MicState.ready ? null : (queue.isEmpty ? const SpeechResult('', 0) : queue.removeAt(0));
  }
  @override
  Future<bool> supportsLocale(String locale) async => state == MicState.ready && locales.contains(locale);
  @override
  Future<void> cancel() async {}
}
