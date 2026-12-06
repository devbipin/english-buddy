import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

enum Sfx { correct, tryAgain, tap, pop, celebrate }

/// Sound effects and recorded phonics audio.
abstract class AudioService {
  bool enabled = true;
  Future<void> play(Sfx s);
  /// Plays a recorded phoneme clip (`assets/audio/phonics/ID.mp3`). Returns false if no recording is bundled.
  Future<bool> playPhoneme(String soundId);
  Future<bool> hasPhoneme(String soundId);
}

class DeviceAudioService extends AudioService {
  final AudioPlayer _sfx = AudioPlayer();
  final AudioPlayer _voice = AudioPlayer();
  Set<String>? _phonemes;

  Future<Set<String>> _available() async {
    if (_phonemes != null) return _phonemes!;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      _phonemes = manifest
          .listAssets()
          .where((a) => a.startsWith('assets/audio/phonics/') && a.endsWith('.mp3'))
          .map((a) => a.split('/').last.replaceAll('.mp3', ''))
          .toSet();
    } catch (_) {
      _phonemes = {};
    }
    return _phonemes!;
  }

  @override
  Future<void> play(Sfx s) async {
    if (!enabled) return;
    const files = {
      Sfx.correct: 'correct.mp3',
      Sfx.tryAgain: 'try_again.mp3',
      Sfx.tap: 'tap.mp3',
      Sfx.pop: 'pop.mp3',
      Sfx.celebrate: 'celebrate.mp3',
    };
    try {
      await _sfx.stop();
      await _sfx.play(AssetSource('audio/sfx/${files[s]}'), volume: 0.6);
    } catch (_) {/* sound effects are optional */}
  }

  @override
  Future<bool> hasPhoneme(String soundId) async => (await _available()).contains(soundId);

  @override
  Future<bool> playPhoneme(String soundId) async {
    if (!await hasPhoneme(soundId)) return false;
    await _voice.stop();
    await _voice.play(AssetSource('audio/phonics/$soundId.mp3'));
    return true;
  }
}

class SilentAudioService extends AudioService {
  final played = <Sfx>[];
  @override
  Future<void> play(Sfx s) async => played.add(s);
  @override
  Future<bool> playPhoneme(String soundId) async => false;
  @override
  Future<bool> hasPhoneme(String soundId) async => false;
}
