import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'models/content_models.dart';
import 'models/settings.dart';
import 'repositories/progress_repository.dart';
import 'repositories/rewards_repository.dart';
import 'services/adaptive_learning_service.dart';
import 'services/audio_service.dart';
import 'services/connectivity_service.dart';
import 'services/local_database.dart';
import 'services/speech_service.dart';
import 'services/translation_service.dart';
import 'services/tts_service.dart';

// Overridden in main() / tests.
final databaseProvider = Provider<LocalDatabase>((ref) => throw UnimplementedError('databaseProvider'));
final contentProvider = Provider<LearningContent>((ref) => throw UnimplementedError('contentProvider'));
final initialSettingsProvider = Provider<AppSettings>((ref) => const AppSettings());

final ttsProvider = Provider<TtsService>((ref) => FlutterTtsService());
final speechProvider = Provider<SpeechService>((ref) => DeviceSpeechService());
final audioProvider = Provider<AudioService>((ref) => DeviceAudioService());
final connectivityProvider = Provider<ConnectivityService>((ref) => DeviceConnectivityService());

/// HTTP client for the AI teacher backend (overridable in tests).
final httpClientProvider = Provider<http.Client>((ref) {
  final c = http.Client();
  ref.onDispose(c.close);
  return c;
});
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final progressRepoProvider = Provider<ProgressRepository>(
    (ref) => ProgressRepository(ref.watch(databaseProvider), clock: ref.watch(clockProvider)));
final rewardsRepoProvider = Provider<RewardsRepository>((ref) =>
    RewardsRepository(ref.watch(databaseProvider), ref.watch(progressRepoProvider), clock: ref.watch(clockProvider)));
final adaptiveProvider =
    Provider<AdaptiveLearningService>((ref) => AdaptiveLearningService(ref.watch(progressRepoProvider), ref.watch(contentProvider)));

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final s = ref.read(initialSettingsProvider);
    ref.read(ttsProvider).rate = s.speechRate;
    ref.read(audioProvider).enabled = s.soundEffects;
    return s;
  }

  Future<void> update(AppSettings Function(AppSettings) f) async {
    state = f(state);
    ref.read(ttsProvider).rate = state.speechRate;
    ref.read(audioProvider).enabled = state.soundEffects;
    await ref.read(databaseProvider).setKv('settings', state.encode());
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

/// Bumped whenever progress or rewards change so dashboards refresh.
class ProgressTick extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final progressTickProvider = NotifierProvider<ProgressTick, int>(ProgressTick.new);

final summaryProvider = FutureProvider<ProgressSummary>((ref) {
  ref.watch(progressTickProvider);
  return ref.watch(progressRepoProvider).summary();
});

final starsProvider = FutureProvider<int>((ref) {
  ref.watch(progressTickProvider);
  return ref.watch(rewardsRepoProvider).totalStars();
});

final dailyPlanProvider = FutureProvider<DailyPlan>((ref) {
  ref.watch(progressTickProvider);
  final s = ref.watch(settingsProvider);
  return ref.watch(adaptiveProvider).buildPlan(s);
});

/// On-device Marathi→English engine (Google ML Kit). Overridden in tests.
final deviceTranslationProvider = Provider<DeviceTranslationEngine>((ref) => MlKitTranslationEngine());

final translatorProvider = Provider<MarathiTranslator>((ref) => MarathiTranslator(
      content: ref.watch(contentProvider),
      device: ref.watch(deviceTranslationProvider),
      backend: BackendTranslationClient(ref.watch(httpClientProvider)),
    ));
