import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../repositories/rewards_repository.dart';
import 'audio_service.dart';

/// One place to record learning events: activity log, mistakes, spaced repetition, stars and badges.
class LearningRecorder {
  final Ref ref;
  LearningRecorder(this.ref);

  Future<List<Achievement>> record({
    required String module,
    required String itemId,
    required bool correct,
    double? score,
    int seconds = 0,
    String? wordId,
    String? prompt,
    String? given,
    String? expected,
    String? starKey,
    int stars = 1,
    bool sound = true,
  }) async {
    final p = ref.read(progressRepoProvider);
    await p.logActivity(module: module, itemId: itemId, correct: correct, score: score, seconds: seconds);
    if (wordId != null) await p.reviewWord(wordId, correct);
    if (!correct && prompt != null && expected != null) {
      await p.logMistake(module: module, itemId: itemId, prompt: prompt, given: given ?? '', expected: expected);
    }
    if (correct && starKey != null) {
      await ref.read(rewardsRepoProvider).awardStars(starKey, stars, '$module: $itemId');
    }
    if (sound) await ref.read(audioProvider).play(correct ? Sfx.correct : Sfx.tryAgain);
    final badges = await ref.read(rewardsRepoProvider).evaluateBadges();
    ref.read(progressTickProvider.notifier).bump();
    return badges;
  }

  /// Marks a whole lesson complete and awards its stars once.
  Future<List<Achievement>> completeLesson({
    required String module,
    required String itemId,
    required double score,
    required int seconds,
    int stars = 3,
  }) async {
    await ref.read(progressRepoProvider).logActivity(
        module: module, itemId: itemId, correct: score >= 0.6, score: score, seconds: seconds);
    if (score >= 0.6) {
      await ref.read(rewardsRepoProvider).awardStars('$module:$itemId:${_day()}', stars, 'Completed $itemId');
    }
    await ref.read(audioProvider).play(Sfx.celebrate);
    final badges = await ref.read(rewardsRepoProvider).evaluateBadges();
    ref.read(progressTickProvider.notifier).bump();
    return badges;
  }

  String _day() {
    final n = ref.read(clockProvider)();
    return '${n.year}-${n.month}-${n.day}';
  }

  /// Star key that can be earned once per item per day (keeps rewards fair, prevents duplicates).
  String dailyKey(String module, String itemId) => '$module:$itemId:${_day()}';

  /// Saves the "Continue last lesson" target. Deferred so it is safe to call from build/initState.
  Future<void> rememberLesson(String route, String title) async {
    await Future<void>.microtask(() {});
    final s = ref.read(settingsProvider);
    if (s.lastLessonRoute == route) return;
    await ref.read(settingsProvider.notifier).update((s) => s.copyWith(lastLessonRoute: route, lastLessonTitle: title));
  }
}

final recorderProvider = Provider<LearningRecorder>((ref) => LearningRecorder(ref));
