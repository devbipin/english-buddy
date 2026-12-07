import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/buddy_owl.dart';
import '../../shared/widgets/common.dart';

class LearningModule {
  final String emoji, title, route;
  final Color color;
  const LearningModule(this.emoji, this.title, this.route, this.color);
}

const learningModules = [
  LearningModule('🦉', 'Live AI Teacher', '/teacher', AppColors.lavender),
  LearningModule('🍎', 'Vocabulary', '/learn/vocabulary', AppColors.peach),
  LearningModule('🔤', 'Phonics', '/learn/phonics', AppColors.sky),
  LearningModule('📖', 'Reading', '/learn/reading', AppColors.mint),
  LearningModule('🎤', 'Speaking', '/learn/speaking', AppColors.yellow),
  LearningModule('🗣️', 'Say it in English', '/learn/translate', AppColors.mint),
  LearningModule('✍️', 'Writing', '/learn/writing', AppColors.lavender),
  LearningModule('✏️', 'Grammar', '/learn/grammar', AppColors.peach),
  LearningModule('🎮', 'Fun Games', '/games', AppColors.sky),
  LearningModule('📅', 'Daily Challenge', '/daily', AppColors.mint),
  LearningModule('📈', 'My Progress', '/progress', AppColors.yellow),
];

bool _greeted = false;

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    if (!_greeted) {
      _greeted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final name = ref.read(settingsProvider).childName;
        ref.read(ttsProvider).speak('Hello, $name! Ready to learn English today?');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final summary = ref.watch(summaryProvider);
    final plan = ref.watch(dailyPlanProvider);
    final stars = ref.watch(starsProvider).value ?? 0;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.read(progressTickProvider.notifier).bump(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              PastelCard(
                color: AppColors.lavender,
                child: Row(children: [
                  const BuddyOwl(mood: BuddyMood.idle, size: 110),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Hello, ${s.childName}!', style: AppText.title),
                      const Text('Ready to learn English today?', style: AppText.body),
                      const SizedBox(height: 6),
                      Text('English Buddy · Learn, Speak, Read & Shine!', style: AppText.small.copyWith(color: AppColors.purple)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              summary.when(
                loading: () => const SizedBox(height: 90, child: Center(child: CircularProgressIndicator())),
                error: (e, _) => ErrorState(text: 'Could not load your progress.', onRetry: () => ref.invalidate(summaryProvider)),
                data: (sum) {
                  final goal = s.dailyMinutes * 60;
                  final frac = (sum.todaySeconds / goal).clamp(0.0, 1.0);
                  return Row(children: [
                    Expanded(child: _Stat(emoji: '⭐', value: '$stars', label: 'Stars')),
                    const SizedBox(width: 8),
                    Expanded(child: _Stat(emoji: '🎯', value: 'Level ${sum.level}', label: 'My level')),
                    const SizedBox(width: 8),
                    Expanded(child: _Stat(emoji: '🔥', value: '${sum.streak}', label: sum.streak == 1 ? 'Day streak' : 'Days streak')),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Semantics(
                        label: 'Daily goal ${(frac * 100).round()} percent',
                        child: PastelCard(
                          color: AppColors.mint,
                          padding: const EdgeInsets.all(10),
                          child: Column(children: [
                            SizedBox(
                              width: 40,
                              height: 40,
                              child: CircularProgressIndicator(value: frac, strokeWidth: 6, backgroundColor: Colors.white, color: AppColors.green),
                            ),
                            const SizedBox(height: 4),
                            Text('${(sum.todaySeconds / 60).floor()}/${s.dailyMinutes} min', style: AppText.small.copyWith(color: AppColors.text)),
                          ]),
                        ),
                      ),
                    ),
                  ]);
                },
              ),
              const SizedBox(height: 12),
              if (s.lastLessonRoute.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FilledButton.icon(
                    onPressed: () => context.push(s.lastLessonRoute),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text('Continue: ${s.lastLessonTitle}', overflow: TextOverflow.ellipsis),
                  ),
                ),
              plan.when(
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
                data: (p) {
                  final next = p.items.where((i) => !i.done).firstOrNull;
                  if (next == null) {
                    return const FeedbackBanner(FeedbackKind.correct, 'You finished today\'s plan! Play a game or read a story for fun.');
                  }
                  return PastelCard(
                    color: AppColors.yellow,
                    onTap: () => context.push(next.route),
                    semanticLabel: 'Today\'s recommended lesson: ${next.title}',
                    child: Row(children: [
                      Text(next.emoji, style: const TextStyle(fontSize: 40)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Today\'s recommended lesson', style: AppText.small),
                          Text(next.title, style: AppText.heading),
                          Text('${next.subtitle} · ${next.minutes} min', style: AppText.small),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 32),
                    ]),
                  );
                },
              ),
              const SizedBox(height: 16),
              const Text('Let\'s learn!', style: AppText.heading),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, c) => GridView.count(
                  crossAxisCount: c.maxWidth > 600 ? 3 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.15,
                  children: [
                    for (final m in learningModules)
                      ModuleCard(emoji: m.emoji, title: m.title, color: m.color, onTap: () => m.route == '/teacher' ? context.go(m.route) : context.push(m.route)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String emoji, value, label;
  const _Stat({required this.emoji, required this.value, required this.label});
  @override
  Widget build(BuildContext context) => Semantics(
        label: '$label: $value',
        child: PastelCard(
          padding: const EdgeInsets.all(10),
          child: ExcludeSemantics(
            child: Column(children: [
              Text(emoji, style: const TextStyle(fontSize: 26)),
              FittedBox(child: Text(value, style: AppText.heading.copyWith(fontSize: 17))),
              FittedBox(child: Text(label, style: AppText.small)),
            ]),
          ),
        ),
      );
}

class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Learn'), actions: const [Padding(padding: EdgeInsets.only(right: 12), child: Center(child: StarCount()))]),
        body: LayoutBuilder(
          builder: (context, c) => GridView.count(
            padding: const EdgeInsets.all(16),
            crossAxisCount: c.maxWidth > 600 ? 3 : 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.1,
            children: [
              for (final m in learningModules.where((m) => m.route != '/teacher'))
                ModuleCard(emoji: m.emoji, title: m.title, color: m.color, onTap: () => m.route == '/teacher' ? context.go(m.route) : context.push(m.route)),
            ],
          ),
        ),
      );
}
