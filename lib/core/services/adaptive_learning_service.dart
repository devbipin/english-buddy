import '../models/content_models.dart';
import '../models/settings.dart';
import '../repositories/progress_repository.dart';

class PlanItem {
  final String module, title, subtitle, emoji, route;
  final int minutes;
  final bool done;
  final bool revision;
  const PlanItem({
    required this.module,
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.route,
    required this.minutes,
    this.done = false,
    this.revision = false,
  });
}

class DailyPlan {
  final List<PlanItem> items;
  final List<String> weakModules;
  const DailyPlan(this.items, this.weakModules);
  int get minutes => items.fold(0, (a, b) => a + b.minutes);
  int get completed => items.where((i) => i.done).length;
}

/// Builds the ~25 minute daily plan and adapts it to weak areas and due revision.
class AdaptiveLearningService {
  final ProgressRepository progress;
  final LearningContent content;
  AdaptiveLearningService(this.progress, this.content);

  static const weakThreshold = 0.6;

  Future<List<String>> weakModules() async {
    final since = progress.now().subtract(const Duration(days: 14));
    final stats = await progress.moduleStats(since: since);
    final weak = stats.values.where((s) => s.attempts >= 5 && s.accuracy < weakThreshold).toList()
      ..sort((a, b) => a.accuracy.compareTo(b.accuracy));
    return weak.map((s) => s.module).toList();
  }

  Future<Story> recommendedStory(int difficulty) async {
    final done = await progress.completedItems(Modules.reading);
    final maxLevel = (difficulty + 2).clamp(1, 5);
    return content.stories.firstWhere(
      (s) => s.level <= maxLevel && !done.contains('story:${s.id}'),
      orElse: () => content.stories.first,
    );
  }

  Future<int> recommendedPhonicsLevel() async {
    final done = await progress.completedItems(Modules.phonics, minScore: 0.8);
    for (final l in content.phonics) {
      if (!done.contains('level:${l.level}')) return l.level;
    }
    return content.phonics.last.level;
  }

  Future<DailyPlan> buildPlan(AppSettings s) async {
    final weak = await weakModules();
    final due = await progress.dueWords(limit: 50);
    final today = DateTime(progress.now().year, progress.now().month, progress.now().day);
    final todayStats = await progress.moduleStats(since: today);
    bool doneToday(String m) => (todayStats[m]?.attempts ?? 0) >= 3;

    final total = s.dailyMinutes.clamp(10, 60);
    final story = await recommendedStory(s.difficulty);
    final phonicsLevel = await recommendedPhonicsLevel();
    final writingDay = progress.now().weekday.isOdd;
    final slots = <PlanItem>[
      if (due.isNotEmpty)
        PlanItem(
          module: Modules.vocabulary,
          title: 'Revise tricky words',
          subtitle: '${due.length} word${due.length == 1 ? '' : 's'} to revise',
          emoji: '🔁',
          route: '/learn/vocabulary/review',
          minutes: 0,
          revision: true,
          done: doneToday(Modules.vocabulary),
        )
      else
        PlanItem(
          module: Modules.vocabulary,
          title: 'New words',
          subtitle: 'Learn and practise words',
          emoji: '🍎',
          route: '/learn/vocabulary',
          minutes: 0,
          done: doneToday(Modules.vocabulary),
        ),
      PlanItem(
        module: Modules.phonics,
        title: 'Phonics level $phonicsLevel',
        subtitle: content.phonics.firstWhere((p) => p.level == phonicsLevel).title,
        emoji: '🔤',
        route: '/learn/phonics/$phonicsLevel',
        minutes: 0,
        done: doneToday(Modules.phonics),
      ),
      PlanItem(
        module: Modules.reading,
        title: 'Read: ${story.title}',
        subtitle: 'Level ${story.level} story',
        emoji: '📖',
        route: '/learn/reading/${story.id}',
        minutes: 0,
        done: doneToday(Modules.reading),
      ),
      PlanItem(
        module: Modules.speaking,
        title: 'Speaking practice',
        subtitle: 'Talk with Buddy',
        emoji: '🎤',
        route: '/learn/speaking',
        minutes: 0,
        done: doneToday(Modules.speaking),
      ),
      writingDay
          ? PlanItem(
              module: Modules.writing,
              title: 'Writing practice',
              subtitle: 'Trace and write',
              emoji: '✍️',
              route: '/learn/writing',
              minutes: 0,
              done: doneToday(Modules.writing))
          : PlanItem(
              module: Modules.grammar,
              title: 'Grammar lesson',
              subtitle: 'Learn a rule with pictures',
              emoji: '✏️',
              route: '/learn/grammar',
              minutes: 0,
              done: doneToday(Modules.grammar)),
    ];
    // Weak areas first and get extra time.
    slots.sort((a, b) {
      final wa = weak.indexOf(a.module), wb = weak.indexOf(b.module);
      return (wa < 0 ? 99 : wa).compareTo(wb < 0 ? 99 : wb);
    });
    final weakCount = slots.where((p) => weak.contains(p.module)).length;
    final base = total ~/ slots.length;
    var extra = total - base * slots.length;
    final items = <PlanItem>[];
    for (final p in slots) {
      var m = base;
      if (weak.contains(p.module) && extra > 0) {
        m += 1;
        extra--;
      }
      items.add(PlanItem(
          module: p.module, title: p.title, subtitle: p.subtitle, emoji: p.emoji, route: p.route, minutes: m, done: p.done, revision: p.revision));
    }
    if (extra > 0 && items.isNotEmpty) {
      final f = items.first;
      items[0] = PlanItem(module: f.module, title: f.title, subtitle: f.subtitle, emoji: f.emoji, route: f.route, minutes: f.minutes + extra, done: f.done, revision: f.revision);
    }
    assert(weakCount >= 0);
    return DailyPlan(items, weak);
  }
}
