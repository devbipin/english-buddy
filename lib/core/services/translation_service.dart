import 'dart:async';
import 'dart:convert';

import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:http/http.dart' as http;

import '../models/content_models.dart';
import 'ai/response_validator.dart';

/// Where an English translation came from. Shown to the child/parent so nothing is
/// presented as more reliable than it is.
enum TranslationSource {
  /// Checked sentence from the app's built-in Marathi→English list.
  phrasebook,
  /// Buddy's live AI (the parent's backend), simplified for a young child.
  ai,
  /// Google ML Kit translation running on the phone (no internet after the one-time download).
  device,
}

class TranslationResult {
  final String english;
  final TranslationSource source;
  const TranslationResult(this.english, this.source);
}

class TranslationException implements Exception {
  /// needs_download, download_failed, unsafe, empty, failed
  final String kind;
  const TranslationException(this.kind);
  @override
  String toString() => 'TranslationException($kind)';
}

/// On-device machine translation engine (Marathi → English).
abstract class DeviceTranslationEngine {
  Future<bool> isReady();
  /// One-time model download (about 30 MB). Needs internet.
  Future<bool> download();
  Future<String> translate(String marathi);
}

class MlKitTranslationEngine implements DeviceTranslationEngine {
  final _manager = OnDeviceTranslatorModelManager();
  OnDeviceTranslator? _translator;

  @override
  Future<bool> isReady() async =>
      await _manager.isModelDownloaded(TranslateLanguage.marathi.bcpCode) &&
      await _manager.isModelDownloaded(TranslateLanguage.english.bcpCode);

  @override
  Future<bool> download() async {
    // Wi-Fi is not required: families often use mobile data. The size is shown before downloading.
    final mr = await _manager.downloadModel(TranslateLanguage.marathi.bcpCode, isWifiRequired: false);
    final en = await _manager.downloadModel(TranslateLanguage.english.bcpCode, isWifiRequired: false);
    return mr && en;
  }

  @override
  Future<String> translate(String marathi) {
    _translator ??= OnDeviceTranslator(sourceLanguage: TranslateLanguage.marathi, targetLanguage: TranslateLanguage.english);
    return _translator!.translateText(marathi);
  }
}

/// Calls the parent's English Buddy backend (`POST /v1/translate`). The AI key stays on the backend.
class BackendTranslationClient {
  final http.Client client;
  final Duration timeout;
  BackendTranslationClient(this.client, {this.timeout = const Duration(seconds: 15)});

  /// Returns null when the AI is unavailable (the caller then uses on-device translation).
  /// Throws `unsafe` when the AI judged the sentence unsuitable for a child.
  Future<String?> translate({required String baseUrl, required String token, required String marathi}) async {
    http.Response res;
    try {
      res = await client
          .post(
            Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}/v1/translate'),
            headers: {'content-type': 'application/json', 'authorization': 'Bearer $token'},
            body: jsonEncode({'marathi': marathi}),
          )
          .timeout(timeout);
    } catch (_) {
      return null;
    }
    if (res.statusCode == 422) throw const TranslationException('unsafe');
    if (res.statusCode != 200) return null;
    try {
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      final e = j is Map ? j['english'] : null;
      return e is String && e.trim().isNotEmpty ? e.trim() : null;
    } catch (_) {
      return null;
    }
  }
}

/// Settings the translator needs for the optional AI step.
class TranslatorConfig {
  final bool useAi;
  final String backendUrl, backendToken;
  const TranslatorConfig({this.useAi = false, this.backendUrl = '', this.backendToken = ''});
}

/// Marathi → English: phrasebook first, then Buddy's AI (if a parent turned it on and the phone is online),
/// then on-device ML Kit translation.
class MarathiTranslator {
  final LearningContent content;
  final DeviceTranslationEngine device;
  final BackendTranslationClient backend;
  late final Map<String, String> _phrasebook = {
    for (final p in content.marathiToEnglish) normalize(p.marathi): p.english,
  };

  MarathiTranslator({required this.content, required this.device, required this.backend});

  static String normalize(String s) =>
      s.replaceAll(RegExp('[।॥.,!?‘’"“”\':;-]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _tidy(String english) {
    var e = english.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (e.isEmpty) return e;
    e = e[0].toUpperCase() + e.substring(1);
    if (!RegExp(r'[.!?]$').hasMatch(e)) e = '$e.';
    return e;
  }

  Future<TranslationResult> translate(String marathi, {TranslatorConfig config = const TranslatorConfig(), bool online = false}) async {
    final key = normalize(marathi);
    if (key.isEmpty) throw const TranslationException('empty');
    if (TeacherResponseValidator.isUnsafe(marathi)) throw const TranslationException('unsafe');

    final known = _phrasebook[key];
    if (known != null) return TranslationResult(known, TranslationSource.phrasebook);

    TranslationResult? result;
    if (config.useAi && online && config.backendUrl.isNotEmpty) {
      final ai = await backend.translate(baseUrl: config.backendUrl, token: config.backendToken, marathi: marathi.trim());
      if (ai != null) result = TranslationResult(_tidy(ai), TranslationSource.ai);
    }
    if (result == null) {
      if (!await device.isReady()) throw const TranslationException('needs_download');
      try {
        result = TranslationResult(_tidy(await device.translate(marathi.trim())), TranslationSource.device);
      } catch (_) {
        throw const TranslationException('failed');
      }
    }
    if (result.english.length < 2) throw const TranslationException('failed');
    if (TeacherResponseValidator.isUnsafe(result.english)) throw const TranslationException('unsafe');
    return result;
  }
}
