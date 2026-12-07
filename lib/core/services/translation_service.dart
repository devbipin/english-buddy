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
  /// needs_download, download_failed, unsafe, empty, failed, timeout
  final String kind;
  /// Short technical detail shown in small print, so a parent's screenshot shows what went wrong.
  final String? detail;
  const TranslationException(this.kind, [this.detail]);
  @override
  String toString() => 'TranslationException($kind${detail == null ? '' : ': $detail'})';
}

String _short(Object e) {
  final t = e.toString().replaceAll(RegExp(r'\s+'), ' ');
  return t.length > 140 ? '${t.substring(0, 140)}…' : t;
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

  // English is built into ML Kit; only the Marathi model is downloaded.
  @override
  Future<bool> isReady() => _manager.isModelDownloaded(TranslateLanguage.marathi.bcpCode);

  @override
  Future<bool> download() =>
      // Wi-Fi is not required: families often use mobile data. The size is shown before downloading.
      _manager.downloadModel(TranslateLanguage.marathi.bcpCode, isWifiRequired: false);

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
  final Duration checkTimeout, translateTimeout, downloadTimeout;
  final LearningContent content;
  final DeviceTranslationEngine device;
  final BackendTranslationClient backend;
  late final Map<String, String> _phrasebook = {
    for (final p in content.marathiToEnglish) normalize(p.marathi): p.english,
  };

  MarathiTranslator({
    required this.content,
    required this.device,
    required this.backend,
    this.checkTimeout = const Duration(seconds: 10),
    this.translateTimeout = const Duration(seconds: 20),
    this.downloadTimeout = const Duration(minutes: 5),
  });

  static String normalize(String s) =>
      s.replaceAll(RegExp('[।॥.,!?‘’"“”\':;-]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _tidy(String english) {
    var e = english.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (e.isEmpty) return e;
    e = e[0].toUpperCase() + e.substring(1);
    if (!RegExp(r'[.!?]$').hasMatch(e)) e = '$e.';
    return e;
  }

  /// Whether the on-device Marathi model is present. Never hangs or throws: errors count as "not ready".
  Future<bool> isDeviceReady() async {
    try {
      return await device.isReady().timeout(checkTimeout);
    } catch (_) {
      return false;
    }
  }

  /// One-time model download. Throws [TranslationException] (download_failed / timeout) instead of hanging.
  Future<void> downloadDeviceModel() async {
    bool ok;
    try {
      ok = await device.download().timeout(downloadTimeout);
    } on TimeoutException {
      throw const TranslationException('timeout', 'download');
    } catch (e) {
      throw TranslationException('download_failed', _short(e));
    }
    if (!ok) throw const TranslationException('download_failed');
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
      if (!await isDeviceReady()) throw const TranslationException('needs_download');
      try {
        result = TranslationResult(_tidy(await device.translate(marathi.trim()).timeout(translateTimeout)), TranslationSource.device);
      } on TimeoutException {
        throw const TranslationException('timeout', 'translate');
      } catch (e) {
        throw TranslationException('failed', _short(e));
      }
    }
    if (result.english.length < 2) throw const TranslationException('failed');
    if (TeacherResponseValidator.isUnsafe(result.english)) throw const TranslationException('unsafe');
    return result;
  }
}
