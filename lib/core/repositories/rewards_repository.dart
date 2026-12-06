import 'package:sqflite/sqflite.dart';

import '../services/local_database.dart';
import 'progress_repository.dart';

class Achievement {
  final String id, title, emoji, description;
  const Achievement(this.id, this.title, this.emoji, this.description);
}

class Achievements {
  static const all = [
    Achievement('first_steps', 'First Steps', '👣', 'Finished your first activity'),
    Achievement('vocab_champion', 'Vocabulary Champion', '🏆', 'Got 50 different words right'),
    Achievement('phonics_superstar', 'Phonics Superstar', '🌟', 'Got 20 phonics activities right'),
    Achievement('reading_hero', 'Reading Hero', '📚', 'Read 5 stories'),
    Achievement('speaking_star', 'Speaking Star', '🎤', 'Answered 15 speaking questions'),
    Achievement('writing_wizard', 'Writing Wizard', '🪄', 'Finished 15 writing activities'),
    Achievement('grammar_genius', 'Grammar Genius', '🧠', 'Finished 5 grammar lessons'),
    Achievement('game_master', 'Game Master', '🎮', 'Finished 10 games'),
    Achievement('ai_explorer', 'Buddy\'s Friend', '🦉', 'Talked with Buddy 10 times'),
    Achievement('streak_3', 'Three-Day Learner', '🔥', 'Learned on 3 days in a row'),
  ];
  static Achievement byId(String id) => all.firstWhere((b) => b.id == id);
}

/// Stickers unlocked every 10 stars. Earned rewards are never removed.
const stickerSet = [
  '🦉', '🌈', '🚀', '🦚', '🐘', '🪁', '🌻', '🦋', '🐯', '🍉', '🎨', '🏏',
  '🐢', '🌟', '🪔', '🐬', '🦜', '🎈', '🍦', '🐼', '🏰', '🧸', '🌙', '🚂',
];

class RewardsRepository {
  final LocalDatabase local;
  final ProgressRepository progress;
  final DateTime Function() now;
  RewardsRepository(this.local, this.progress, {DateTime Function()? clock}) : now = clock ?? DateTime.now;
  Database get db => local.db;

  /// Awards stars once per [awardKey]. Returns true if newly awarded (prevents duplicate rewards).
  Future<bool> awardStars(String awardKey, int amount, String reason) async {
    final id = await db.insert(
      'stars',
      {'award_key': awardKey, 'amount': amount, 'reason': reason, 'ts': now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    if (id == 0) return false;
    await _syncStickers();
    return true;
  }

  Future<int> totalStars() async {
    final r = await db.rawQuery('SELECT COALESCE(SUM(amount),0) s FROM stars');
    return (r.first['s'] as num).toInt();
  }

  Future<int> starsSince(DateTime since) async {
    final r = await db.rawQuery('SELECT COALESCE(SUM(amount),0) s FROM stars WHERE ts >= ?', [since.millisecondsSinceEpoch]);
    return (r.first['s'] as num).toInt();
  }

  Future<void> _syncStickers() async {
    final n = (await totalStars()) ~/ 10;
    for (var i = 0; i < n && i < stickerSet.length; i++) {
      await db.insert('stickers', {'id': stickerSet[i], 'ts': now().millisecondsSinceEpoch},
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<List<String>> stickers() async =>
      (await db.query('stickers', orderBy: 'ts ASC')).map((e) => e['id'] as String).toList();

  Future<Map<String, DateTime>> badges() async => {
        for (final e in await db.query('badges'))
          e['id'] as String: DateTime.fromMillisecondsSinceEpoch(e['ts'] as int)
      };

  /// Evaluates badge rules against local progress; returns newly earned badges.
  Future<List<Achievement>> evaluateBadges() async {
    final have = await badges();
    final p = progress;
    final rules = <String, Future<bool> Function()>{
      'first_steps': () async => (await p.summary()).attempts > 0,
      'vocab_champion': () async => await p.distinctCorrect(Modules.vocabulary) >= 50,
      'phonics_superstar': () async => await p.countActivities(Modules.phonics, onlyCorrect: true) >= 20,
      'reading_hero': () async => (await p.completedItems(Modules.reading)).where((e) => e.startsWith('story:')).length >= 5,
      'speaking_star': () async => await p.countActivities(Modules.speaking) >= 15,
      'writing_wizard': () async => await p.countActivities(Modules.writing, onlyCorrect: true) >= 15,
      'grammar_genius': () async => (await p.completedItems(Modules.grammar)).where((e) => e.startsWith('lesson:')).length >= 5,
      'game_master': () async => await p.countActivities(Modules.games, itemPrefix: 'game:') >= 10,
      'ai_explorer': () async => await p.countActivities(Modules.aiTeacher) >= 10,
      'streak_3': () async => await p.streak() >= 3,
    };
    final earned = <Achievement>[];
    for (final e in rules.entries) {
      if (have.containsKey(e.key)) continue;
      if (await e.value()) {
        await db.insert('badges', {'id': e.key, 'ts': now().millisecondsSinceEpoch},
            conflictAlgorithm: ConflictAlgorithm.ignore);
        earned.add(Achievements.byId(e.key));
      }
    }
    return earned;
  }
}
