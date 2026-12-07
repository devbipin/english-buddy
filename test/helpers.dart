import 'dart:async';

import 'package:english_buddy/app.dart';
import 'package:english_buddy/core/models/content_models.dart';
import 'package:english_buddy/core/models/settings.dart';
import 'package:english_buddy/core/providers.dart';
import 'package:english_buddy/core/repositories/content_repository.dart';
import 'package:english_buddy/core/services/audio_service.dart';
import 'package:english_buddy/core/services/connectivity_service.dart';
import 'package:english_buddy/core/services/local_database.dart';
import 'package:english_buddy/core/services/pin_service.dart';
import 'package:english_buddy/core/services/speech_service.dart';
import 'package:english_buddy/core/services/translation_service.dart';
import 'package:english_buddy/core/services/tts_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

LearningContent? _content;

Future<LearningContent> loadContent() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  return _content ??= await ContentRepository().load();
}

Future<LocalDatabase> memoryDb() async {
  sqfliteFfiInit();
  return LocalDatabase.open(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
}

AppSettings onboardedSettings({String pin = '1234'}) {
  const salt = 'test-salt';
  return AppSettings(onboarded: true, childName: 'Ayan', pinSalt: salt, pinHash: PinService.hash(pin, salt));
}

class TestEnv {
  final LocalDatabase db;
  final LearningContent content;
  final SilentTtsService tts = SilentTtsService();
  final FakeSpeechService speech;
  final SilentAudioService audio = SilentAudioService();
  final DateTime Function() clock;
  http.Client? httpClient;
  FakeDeviceTranslation deviceTranslation = FakeDeviceTranslation();
  TestEnv(this.db, this.content, {FakeSpeechService? speech, DateTime Function()? clock})
      : speech = speech ?? FakeSpeechService(),
        clock = clock ?? DateTime.now;

  bool online = false;

  List<Override> overrides({AppSettings? settings}) => [
        databaseProvider.overrideWithValue(db),
        contentProvider.overrideWithValue(content),
        initialSettingsProvider.overrideWithValue(settings ?? onboardedSettings()),
        ttsProvider.overrideWithValue(tts),
        speechProvider.overrideWithValue(speech),
        audioProvider.overrideWithValue(audio),
        connectivityProvider.overrideWithValue(FixedConnectivityService(online)),
        clockProvider.overrideWithValue(clock),
        if (httpClient != null) httpClientProvider.overrideWithValue(httpClient!),
        deviceTranslationProvider.overrideWithValue(deviceTranslation),
      ];

  ProviderContainer container({AppSettings? settings}) => ProviderContainer(overrides: overrides(settings: settings));
}

Future<TestEnv> makeEnv({FakeSpeechService? speech}) async {
  final c = await loadContent();
  final db = await memoryDb();
  return TestEnv(db, c, speech: speech);
}

/// Pumps the whole app on a phone-sized screen.
Future<ProviderContainer> pumpApp(WidgetTester tester, TestEnv env, {AppSettings? settings}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  final container = env.container(settings: settings);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const EnglishBuddyApp()));
  await tester.pump(const Duration(milliseconds: 100));
  return container;
}

/// Stand-in for Google ML Kit on-device translation.
class FakeDeviceTranslation implements DeviceTranslationEngine {
  bool ready;
  bool downloadSucceeds;
  /// Simulate ML Kit misbehaving: throw from the model check, or never answer.
  bool checkThrows = false, translateHangs = false, downloadThrows = false;
  Map<String, String> answers;
  int calls = 0;
  FakeDeviceTranslation({this.ready = true, this.downloadSucceeds = true, Map<String, String>? answers}) : answers = answers ?? {};
  @override
  Future<bool> isReady() async {
    if (checkThrows) throw Exception('model check failed');
    return ready;
  }
  @override
  Future<bool> download() async {
    if (downloadThrows) throw Exception('download error');
    return ready = downloadSucceeds;
  }
  @override
  Future<String> translate(String marathi) async {
    calls++;
    if (translateHangs) await Completer<void>().future;
    return answers[marathi] ?? 'i went to the market with my father';
  }
}
