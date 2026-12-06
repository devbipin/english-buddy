import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../services/local_database.dart';

/// Learning modules tracked by the app.
class Modules {
  static const vocabulary = 'vocabulary';
  static const phonics = 'phonics';
  static const reading = 'reading';
  static const speaking = 'speaking';
  static const writing = 'writing';
  static const grammar = 'grammar';
  static const games = 'games';
  static const aiTeacher = 'ai_teacher';
  static const all = [vocabulary, phonics, reading, speaking, writing, grammar, games, aiTeacher];
  static String label(String m) => const {
        vocabulary: 'Vocabulary',
        phonics: 'Phonics',
        reading: 'Reading',
        speaking: 'Speaking',
        writing: 'Writing',
        grammar: 'Grammar',
        games: 'Games',
        aiTeacher: 'AI Teacher',
      }[m] ??
      m;
}

class ModuleStat {
  final String module;
  final int attempts, correct, seconds;
  const ModuleStat(this.module, this.attempts, this.correct, this.seconds);
  double get accuracy => attempts == 0 ? 0 : correct / attempts;
}

class MistakeSummary {
  final String module, prompt, expected;
  final int count;
  const MistakeSummary(this.module, this.prompt, this.expected, this.count);
}

class DayStat {
  final DateTime day;
  final int seconds, attempts, correct;
  const DayStat(this.day, this.seconds, this.attempts, this.correct);
}

class ProgressSummary {
  final int totalSeconds, todaySeconds, attempts, correct, wordsLearned, wordsPractised, storiesRead, streak;
  final Map<String, ModuleStat> modules;
  final double readingAccuracy, retention;
  const ProgressSummary({
    required this.totalSeconds,
    required this.todaySeconds,
    required this.attempts,
    required this.correct,
    required this.wordsLearned,
    required this.wordsPractised,
    required this.storiesRead,
    required this.streak,
    required this.modules,
    required this.readingAccuracy,
    required this.retention,
  });
  ModuleStat module(String m) => modules[m] ?? ModuleStat(m, 0, 0, 0);
  int get level => 1 + (correct ~/ 60).clamp(0, 9);
}

/// Spaced repetition (Leitner boxes). Box 1 = review today, box 5 = review in 16 days.
class Srs {
  static const intervalsDays = [0, 1, 2, 4, 8, 16];
  static int nextBox(int box, bool correct) => correct ? min(box + 1, 5) : 1;
  static DateTime nextDue(DateTime now, int box) => now.add(Duration(days: intervalsDays[box]));
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class ProgressRepository {
  final LocalDatabase local;
  final DateTime Function() now;
  ProgressRepository(this.local, {DateTime Function()? clock}) : now = clock ?? DateTime.now;
  Database get db => local.db;

  Future<void> logActivity({
    required String module,
    required String itemId,
    required bool correct,
    double? score,
    int seconds = 0,
  }) async {
    await db.insert('activity', {
      'module': module,
      'item_id': itemId,
      'correct': correct ? 1 : 0,
      'score': score ?? (correct ? 1.0 : 0.0),
      'seconds': max(0, seconds),
      'ts': now().millisecondsSinceEpoch,
    });
  }

  Future<void> logMistake({
    required String module,
    required String itemId,
    required String prompt,
    required String given,
    required String expected,
  }) =>
      db.insert('mistakes', {
        'module': module,
        'item_id': itemId,
        'prompt': prompt,
        'given': given,
        'expected': expected,
        'ts': now().millisecondsSinceEpoch,
      });

  /// Records a vocabulary review in the spaced-repetition schedule.
  Future<void> reviewWord(String wordId, bool correct) async {
    final r = await db.query('word_srs', where: 'word_id = ?', whereArgs: [wordId]);
    final t = now();
    final box = r.isEmpty ? 0 : r.first['box'] as int;
    final nb = Srs.nextBox(box, correct);
    await db.insert(
      'word_srs',
      {
        'word_id': wordId,
        'box': nb,
        'due': Srs.nextDue(t, nb).millisecondsSinceEpoch,
        'correct': (r.isEmpty ? 0 : r.first['correct'] as int) + (correct ? 1 : 0),
        'wrong': (r.isEmpty ? 0 : r.first['wrong'] as int) + (correct ? 0 : 1),
        'last': t.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Word ids due for review, hardest (lowest box, most mistakes) first.
  Future<List<String>> dueWords({int limit = 20}) async {
    final r = await db.query('word_srs',
        where: 'due <= ?',
        whereArgs: [now().millisecondsSinceEpoch],
        orderBy: 'box ASC, wrong DESC, due ASC',
        limit: limit);
    return r.map((e) => e['word_id'] as String).toList();
  }

  Future<Map<String, int>> wordBoxes() async {
    final r = await db.query('word_srs', columns: ['word_id', 'box']);
    return {for (final e in r) e['word_id'] as String: e['box'] as int};
  }

  Future<bool> isFavorite(String wordId) async =>
      (await db.query('favorites', where: 'word_id = ?', whereArgs: [wordId])).isNotEmpty;

  Future<bool> toggleFavorite(String wordId) async {
    if (await isFavorite(wordId)) {
      await db.delete('favorites', where: 'word_id = ?', whereArgs: [wordId]);
      return false;
    }
    await db.insert('favorites', {'word_id': wordId, 'ts': now().millisecondsSinceEpoch});
    return true;
  }

  Future<List<String>> favorites() async =>
      (await db.query('favorites', orderBy: 'ts DESC')).map((e) => e['word_id'] as String).toList();

  Future<int> distinctCorrect(String module) async {
    final r = await db.rawQuery(
        'SELECT COUNT(DISTINCT item_id) c FROM activity WHERE module = ? AND correct = 1', [module]);
    return (r.first['c'] as int?) ?? 0;
  }

  Future<int> countActivities(String module, {bool onlyCorrect = false, String? itemPrefix}) async {
    final where = StringBuffer('module = ?');
    final args = <Object>[module];
    if (onlyCorrect) where.write(' AND correct = 1');
    if (itemPrefix != null) {
      where.write(' AND item_id LIKE ?');
      args.add('$itemPrefix%');
    }
    final r = await db.rawQuery('SELECT COUNT(*) c FROM activity WHERE $where', args);
    return (r.first['c'] as int?) ?? 0;
  }

  Future<Set<String>> completedItems(String module, {double minScore = 0.6}) async {
    final r = await db.rawQuery(
        'SELECT DISTINCT item_id FROM activity WHERE module = ? AND score >= ?', [module, minScore]);
    return r.map((e) => e['item_id'] as String).toSet();
  }

  /// Consecutive learning days ending today (or yesterday, so a streak is not "lost" before the day ends).
  Future<int> streak() async {
    final r = await db.rawQuery('SELECT ts FROM activity ORDER BY ts DESC LIMIT 5000');
    final days = r.map((e) => dayKey(DateTime.fromMillisecondsSinceEpoch(e['ts'] as int))).toSet();
    var d = DateTime(now().year, now().month, now().day);
    if (!days.contains(dayKey(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (days.contains(dayKey(d))) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  Future<int> secondsSince(DateTime since) async {
    final r = await db.rawQuery(
        'SELECT COALESCE(SUM(seconds),0) s FROM activity WHERE ts >= ?', [since.millisecondsSinceEpoch]);
    return (r.first['s'] as num).toInt();
  }

  Future<List<DayStat>> daily(int days) async {
    final start = DateTime(now().year, now().month, now().day).subtract(Duration(days: days - 1));
    final r = await db.query('activity', where: 'ts >= ?', whereArgs: [start.millisecondsSinceEpoch]);
    final map = <String, List<int>>{};
    for (final e in r) {
      final k = dayKey(DateTime.fromMillisecondsSinceEpoch(e['ts'] as int));
      final v = map.putIfAbsent(k, () => [0, 0, 0]);
      v[0] += e['seconds'] as int;
      v[1] += 1;
      v[2] += e['correct'] as int;
    }
    return List.generate(days, (i) {
      final d = start.add(Duration(days: i));
      final v = map[dayKey(d)] ?? [0, 0, 0];
      return DayStat(d, v[0], v[1], v[2]);
    });
  }

  Future<Map<String, ModuleStat>> moduleStats({DateTime? since}) async {
    final r = await db.rawQuery(
      'SELECT module, COUNT(*) a, SUM(correct) c, SUM(seconds) s FROM activity WHERE ts >= ? GROUP BY module',
      [since?.millisecondsSinceEpoch ?? 0],
    );
    return {
      for (final e in r)
        e['module'] as String: ModuleStat(
          e['module'] as String,
          (e['a'] as int?) ?? 0,
          (e['c'] as num?)?.toInt() ?? 0,
          (e['s'] as num?)?.toInt() ?? 0,
        )
    };
  }

  Future<List<MistakeSummary>> frequentMistakes({int limit = 10}) async {
    final r = await db.rawQuery(
      'SELECT module, prompt, expected, COUNT(*) n FROM mistakes GROUP BY module, prompt, expected ORDER BY n DESC, MAX(ts) DESC LIMIT ?',
      [limit],
    );
    return r
        .map((e) => MistakeSummary(e['module'] as String, e['prompt'] as String, e['expected'] as String, e['n'] as int))
        .toList();
  }

  Future<double> averageScore(String module, {String? itemPrefix}) async {
    final r = await db.rawQuery(
      'SELECT AVG(score) a FROM activity WHERE module = ?${itemPrefix != null ? ' AND item_id LIKE ?' : ''}',
      [module, if (itemPrefix != null) '$itemPrefix%'],
    );
    return (r.first['a'] as num?)?.toDouble() ?? 0;
  }

  Future<ProgressSummary> summary() async {
    final t = now();
    final today = DateTime(t.year, t.month, t.day);
    final modules = await moduleStats();
    final srs = await db.rawQuery(
        'SELECT COUNT(*) n, SUM(CASE WHEN box >= 3 THEN 1 ELSE 0 END) learned, SUM(correct) c, SUM(wrong) w FROM word_srs');
    final s = srs.first;
    final c = (s['c'] as num?)?.toInt() ?? 0;
    final w = (s['w'] as num?)?.toInt() ?? 0;
    var attempts = 0, correct = 0, total = 0;
    for (final m in modules.values) {
      attempts += m.attempts;
      correct += m.correct;
      total += m.seconds;
    }
    return ProgressSummary(
      totalSeconds: total,
      todaySeconds: await secondsSince(today),
      attempts: attempts,
      correct: correct,
      wordsLearned: (s['learned'] as num?)?.toInt() ?? 0,
      wordsPractised: (s['n'] as int?) ?? 0,
      storiesRead: (await completedItems(Modules.reading)).where((e) => e.startsWith('story:')).length,
      streak: await streak(),
      modules: modules,
      readingAccuracy: await averageScore(Modules.reading, itemPrefix: 'aloud:'),
      retention: (c + w) == 0 ? 0 : c / (c + w),
    );
  }

  Future<int> aiUsageToday() async {
    final r = await db.query('ai_usage', where: 'day = ?', whereArgs: [dayKey(now())]);
    return r.isEmpty ? 0 : r.first['count'] as int;
  }

  Future<void> incrementAiUsage() async {
    await db.rawInsert(
      'INSERT INTO ai_usage(day, count) VALUES(?, 1) ON CONFLICT(day) DO UPDATE SET count = count + 1',
      [dayKey(now())],
    );
  }

  Future<void> saveLessonState(String key, Map<String, dynamic> state) => db.insert(
        'lesson_state',
        {'key': key, 'json': jsonEncode(state), 'ts': now().millisecondsSinceEpoch},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<Map<String, dynamic>?> lessonState(String key) async {
    final r = await db.query('lesson_state', where: 'key = ?', whereArgs: [key]);
    return r.isEmpty ? null : jsonDecode(r.first['json'] as String) as Map<String, dynamic>;
  }

  Future<void> clearLessonState(String key) => db.delete('lesson_state', where: 'key = ?', whereArgs: [key]);

  /// Exports all local learning records as JSON (for the parent).
  Future<String> exportJson(Map<String, dynamic> profile) async {
    final data = <String, dynamic>{'exportedAt': now().toIso8601String(), 'profile': profile};
    for (final t in ['activity', 'word_srs', 'stars', 'badges', 'stickers', 'favorites', 'mistakes', 'ai_usage']) {
      data[t] = await db.query(t);
    }
    return const JsonEncoder.withIndent('  ').convert(data);
  }
}
