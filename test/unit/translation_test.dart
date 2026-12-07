import 'dart:convert';

import 'package:english_buddy/core/models/content_models.dart';
import 'package:english_buddy/core/services/translation_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers.dart';

void main() {
  late LearningContent content;
  setUpAll(() async => content = await loadContent());

  MarathiTranslator make(FakeDeviceTranslation device, {http.Client? client}) => MarathiTranslator(
        content: content,
        device: device,
        backend: BackendTranslationClient(client ?? MockClient((_) async => http.Response('', 500))),
      );
  const ai = TranslatorConfig(useAi: true, backendUrl: 'https://b.example', backendToken: 'tok');

  test('a checked phrasebook sentence is used first, ignoring punctuation', () async {
    final device = FakeDeviceTranslation();
    final p = content.marathiToEnglish.first;
    final r = await make(device).translate('${p.marathi.replaceAll('.', '')} ');
    expect(r.english, p.english);
    expect(r.source, TranslationSource.phrasebook);
    expect(device.calls, 0);
  });

  test('on-device translation is tidied (capital letter, full stop)', () async {
    final r = await make(FakeDeviceTranslation()).translate('मी बाबांबरोबर बाजारात गेलो');
    expect(r.english, 'I went to the market with my father.');
    expect(r.source, TranslationSource.device);
  });

  test('uses the AI backend when enabled and online, and sends only the sentence', () async {
    late http.Request sent;
    final client = MockClient((req) async {
      sent = req;
      return http.Response.bytes(utf8.encode(jsonEncode({'english': 'I went to the market with Baba.'})), 200);
    });
    final device = FakeDeviceTranslation();
    final r = await make(device, client: client).translate('मी बाबांबरोबर बाजारात गेलो', config: ai, online: true);
    expect(r.source, TranslationSource.ai);
    expect(r.english, 'I went to the market with Baba.');
    expect(sent.url.path, '/v1/translate');
    expect(sent.headers['authorization'], 'Bearer tok');
    expect((jsonDecode(sent.body) as Map).keys, ['marathi']);
    expect(device.calls, 0);
  });

  test('falls back to on-device translation when the AI is offline or failing', () async {
    final device = FakeDeviceTranslation();
    final failing = MockClient((_) async => http.Response('{}', 503));
    expect((await make(device, client: failing).translate('काहीतरी', config: ai, online: true)).source, TranslationSource.device);
    expect((await make(device).translate('काहीतरी', config: ai, online: false)).source, TranslationSource.device);
  });

  test('AI judging a sentence unsuitable stops translation', () async {
    final client = MockClient((_) async => http.Response('{"error":"unsuitable"}', 422));
    expect(
      () => make(FakeDeviceTranslation(), client: client).translate('काहीतरी', config: ai, online: true),
      throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', 'unsafe')),
    );
  });

  test('asks for the one-time download when the on-device model is missing', () async {
    expect(
      () => make(FakeDeviceTranslation(ready: false)).translate('काहीतरी'),
      throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', 'needs_download')),
    );
  });

  test('empty input and unsafe output are rejected', () async {
    expect(() => make(FakeDeviceTranslation()).translate(' । '), throwsA(isA<TranslationException>()));
    final bad = FakeDeviceTranslation(answers: {'काहीतरी': 'you are stupid'});
    expect(
      () => make(bad).translate('काहीतरी'),
      throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', 'unsafe')),
    );
  });

  test('ML Kit errors or hangs never leave the app stuck', () async {
    MarathiTranslator quick(FakeDeviceTranslation d) => MarathiTranslator(
          content: content,
          device: d,
          backend: BackendTranslationClient(MockClient((_) async => http.Response('', 500))),
          checkTimeout: const Duration(milliseconds: 50),
          translateTimeout: const Duration(milliseconds: 50),
        );
    expect(
      () => quick(FakeDeviceTranslation()..checkThrows = true).translate('काहीतरी'),
      throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', 'needs_download')),
    );
    expect(
      () => quick(FakeDeviceTranslation()..translateHangs = true).translate('काहीतरी'),
      throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', 'timeout')),
    );
    expect(
      () => quick(FakeDeviceTranslation(ready: false)..downloadThrows = true).downloadDeviceModel(),
      throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', 'download_failed')),
    );
  });
}
