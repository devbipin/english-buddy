import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/repositories/progress_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/buddy_owl.dart';
import '../../shared/widgets/common.dart';

class DailyChallengeScreen extends ConsumerWidget {
  const DailyChallengeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(dailyPlanProvider);
    final name = ref.watch(settingsProvider).childName;
    return ModuleScaffold(
      title: 'Daily Challenge',
      body: plan.when(
        loading: () => const LoadingState(text: 'Making today\'s plan…'),
        error: (e, _) => ErrorState(text: 'Could not make today\'s plan.', onRetry: () => ref.invalidate(dailyPlanProvider)),
        data: (p) => ListView(padding: const EdgeInsets.all(16), children: [
          PastelCard(
            color: AppColors.mint,
            child: Row(children: [
              BuddyOwl(mood: p.completed == p.items.length ? BuddyMood.celebrating : BuddyMood.encouraging, size: 90),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$name\'s plan for today', style: AppText.heading),
                  Text('About ${p.minutes} minutes · ${p.completed} of ${p.items.length} done', style: AppText.small),
                  if (p.weakModules.isNotEmpty)
                    Text('Extra practice today: ${p.weakModules.map(Modules.label).join(', ')}', style: AppText.small.copyWith(color: AppColors.purple)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          for (final it in p.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PastelCard(
                color: it.done ? AppColors.mint : Colors.white,
                onTap: () => context.push(it.route),
                semanticLabel: '${it.title}, ${it.minutes} minutes${it.done ? ', done' : ''}',
                child: Row(children: [
                  Text(it.emoji, style: const TextStyle(fontSize: 34)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(it.title, style: AppText.heading), Text('${it.subtitle} · ${it.minutes} min', style: AppText.small)])),
                  Text(it.done ? '✅' : '▶️', style: const TextStyle(fontSize: 24)),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          const Text('Missed a day? No problem! Every day is a new chance to learn. 🌈', style: AppText.small, textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

/// Child-friendly progress view (no percentages that could discourage).
class MyProgressScreen extends ConsumerWidget {
  const MyProgressScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sum = ref.watch(summaryProvider);
    return ModuleScaffold(
      title: 'My Progress',
      body: sum.when(
        loading: () => const LoadingState(),
        error: (e, _) => ErrorState(text: 'Could not load progress.', onRetry: () => ref.invalidate(summaryProvider)),
        data: (s) {
          if (s.attempts == 0) return const EmptyState(text: 'Start a lesson and your progress will grow here like a plant! 🌱');
          final mods = [Modules.vocabulary, Modules.phonics, Modules.reading, Modules.speaking, Modules.writing, Modules.grammar, Modules.games, Modules.aiTeacher];
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(child: _Big('🎯', 'Level ${s.level}', 'My level')),
              const SizedBox(width: 10),
              Expanded(child: _Big('📚', '${s.wordsLearned}', 'Words learned')),
              const SizedBox(width: 10),
              Expanded(child: _Big('📖', '${s.storiesRead}', 'Stories read')),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _Big('⏱️', '${(s.totalSeconds / 60).round()}', 'Minutes learning')),
              const SizedBox(width: 10),
              Expanded(child: _Big('✅', '${s.correct}', 'Right answers')),
              const SizedBox(width: 10),
              Expanded(child: _Big('🔥', '${s.streak}', 'Day streak')),
            ]),
            const SizedBox(height: 16),
            const Text('What I practised', style: AppText.heading),
            const SizedBox(height: 8),
            for (final m in mods)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  SizedBox(width: 110, child: Text(Modules.label(m), style: AppText.body)),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: (s.module(m).attempts / 50).clamp(0.02, 1.0),
                        minHeight: 18,
                        backgroundColor: AppColors.lavender,
                        color: AppColors.green,
                        semanticsLabel: '${Modules.label(m)}: ${s.module(m).attempts} activities',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${s.module(m).attempts}', style: AppText.small),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

class _Big extends StatelessWidget {
  final String emoji, value, label;
  const _Big(this.emoji, this.value, this.label);
  @override
  Widget build(BuildContext context) => Semantics(
        label: '$label: $value',
        child: PastelCard(
          color: AppColors.sky,
          padding: const EdgeInsets.all(10),
          child: ExcludeSemantics(
            child: Column(children: [
              Text(emoji, style: const TextStyle(fontSize: 28)),
              FittedBox(child: Text(value, style: AppText.title)),
              FittedBox(child: Text(label, style: AppText.small)),
            ]),
          ),
        ),
      );
}
