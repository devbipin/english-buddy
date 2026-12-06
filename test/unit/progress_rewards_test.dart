import 'package:english_buddy/core/models/settings.dart';
import 'package:english_buddy/core/repositories/progress_repository.dart';
import 'package:english_buddy/core/repositories/rewards_repository.dart';
import 'package:english_buddy/core/services/adaptive_learning_service.dart';
import 'package:english_buddy/core/services/local_database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late LocalDatabase db;
  late DateTime now;
  late ProgressRepository progress;
  late RewardsRepository rewards;

  setUp(() async {
    db = await memoryDb();
    now = DateTime(2026, 12, 6, 10);
    progress = ProgressRepository(db, clock: () => now);
    rewards = RewardsRepository(db, progress, clock: () => now);
  });
  tearDown(() => db.db.close());

  group('spaced repetition (Leitner)', () {
    test('box moves up on correct, back to 1 on wrong', () {
      expect(Srs.nextBox(0, true), 1);
      expect(Srs.nextBox(4, true), 5);
      expect(Srs.nextBox(5, true), 5);
      expect(Srs.nextBox(4, false), 1);
      expect(Srs.nextDue(now, 3), now.add(const Duration(days: 4)));
    });
    test('wrong words come back for review; known words wait', () async {
      await progress.reviewWord('fruits_apple', false);
      await progress.reviewWord('animals_cat', true);
      await progress.reviewWord('animals_cat', true);
      now = now.add(const Duration(days: 1, hours: 1));
      final due = await progress.dueWords();
      expect(due, contains('fruits_apple'));
      expect(due, isNot(contains('animals_cat')));
    });
  });

  group('rewards', () {
    test('stars are awarded once per key and never removed', () async {
      expect(await rewards.awardStars('vocab:apple:day1', 2, 'quiz'), isTrue);
      expect(await rewards.awardStars('vocab:apple:day1', 2, 'quiz'), isFalse);
      expect(await rewards.totalStars(), 2);
      await progress.logActivity(module: Modules.vocabulary, itemId: 'x', correct: false);
      expect(await rewards.totalStars(), 2);
    });
    test('First Steps badge after the first activity, and it is not given twice', () async {
      await progress.logActivity(module: Modules.vocabulary, itemId: 'word:fruits_apple', correct: true);
      final first = await rewards.evaluateBadges();
      expect(first.map((b) => b.id), contains('first_steps'));
      final again = await rewards.evaluateBadges();
      expect(again.map((b) => b.id), isNot(contains('first_steps')));
      expect((await rewards.badges()).keys, contains('first_steps'));
    });
    test('ten badges are defined', () => expect(Achievements.all.length, 10));
  });

  group('progress', () {
    test('summary reflects real activity only (no fake data)', () async {
      final empty = await progress.summary();
      expect(empty.correct, 0);
      expect(empty.level, 1);
      await progress.logActivity(module: Modules.phonics, itemId: 'p1', correct: true, seconds: 30);
      await progress.logActivity(module: Modules.phonics, itemId: 'p2', correct: false, seconds: 30);
      final s = await progress.summary();
      expect(s.module(Modules.phonics).attempts, 2);
      expect(s.module(Modules.phonics).accuracy, 0.5);
    });
    test('streak counts consecutive learning days', () async {
      for (var d = 2; d >= 0; d--) {
        final at = now.subtract(Duration(days: d));
        await ProgressRepository(db, clock: () => at).logActivity(module: Modules.games, itemId: 'g$d', correct: true);
      }
      expect(await progress.streak(), 3);
    });
    test('mistakes are recorded for the parent report', () async {
      await progress.logMistake(module: Modules.vocabulary, itemId: 'w', prompt: 'apple?', given: 'aple', expected: 'apple');
      await progress.logMistake(module: Modules.vocabulary, itemId: 'w', prompt: 'apple?', given: 'appel', expected: 'apple');
      final m = await progress.frequentMistakes();
      expect(m, isNotEmpty);
    });
    test('export contains progress but no recordings', () async {
      await progress.logActivity(module: Modules.reading, itemId: 's1', correct: true);
      final json = await progress.exportJson({'childName': 'Ayan'});
      expect(json, contains('reading'));
      expect(json.toLowerCase(), isNot(contains('audio')));
    });
    test('wipe deletes all progress', () async {
      await progress.logActivity(module: Modules.reading, itemId: 's1', correct: true);
      await rewards.awardStars('k', 1, 'r');
      await db.wipe();
      expect((await progress.summary()).correct, 0);
      expect(await rewards.totalStars(), 0);
    });
  });

  group('adaptive daily plan', () {
    test('weak module (accuracy < 60% over 5+ tries) is prioritised', () async {
      final content = await loadContent();
      for (var i = 0; i < 6; i++) {
        await progress.logActivity(module: Modules.phonics, itemId: 'p$i', correct: i == 0);
      }
      final svc = AdaptiveLearningService(progress, content);
      expect(await svc.weakModules(), [Modules.phonics]);
      final plan = await svc.buildPlan(const AppSettings(onboarded: true, dailyMinutes: 25));
      expect(plan.items, isNotEmpty);
      expect(plan.minutes, inInclusiveRange(20, 30));
    });
    test('due revision words appear first in the plan', () async {
      final content = await loadContent();
      await progress.reviewWord(content.words.first.id, false);
      now = now.add(const Duration(days: 2));
      final plan = await AdaptiveLearningService(progress, content).buildPlan(const AppSettings(onboarded: true));
      expect(plan.items.first.revision, isTrue);
    });
  });
}
