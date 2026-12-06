import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/content_models.dart';
import '../../core/providers.dart';
import '../../core/repositories/progress_repository.dart';
import '../../core/services/learning_recorder.dart';
import '../../core/services/tts_service.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/quiz_runner.dart';

final _grammarDone = FutureProvider<Set<String>>((ref) {
  ref.watch(progressTickProvider);
  return ref.watch(progressRepoProvider).completedItems(Modules.grammar);
});

class GrammarHomeScreen extends ConsumerWidget {
  const GrammarHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessons = ref.watch(contentProvider).grammar;
    final done = ref.watch(_grammarDone).value ?? const {};
    final mr = ref.watch(settingsProvider).marathiEnabled;
    return ModuleScaffold(
      title: 'Grammar',
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 220, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.05),
        itemCount: lessons.length,
        itemBuilder: (_, i) {
          final l = lessons[i];
          final ok = done.contains('lesson:${l.id}');
          return PastelCard(
            color: AppColors.pastel(i),
            onTap: () => context.push('/learn/grammar/${l.id}'),
            semanticLabel: '${l.title}${ok ? ', completed' : ''}',
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 170),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(l.examples.first.emoji, style: const TextStyle(fontSize: 36)),
                  Text(l.title, style: AppText.heading.copyWith(fontSize: 17), textAlign: TextAlign.center),
                  if (mr) MarathiText(l.marathiTitle, size: 14),
                  if (ok) const Text('✅'),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class GrammarLessonScreen extends ConsumerStatefulWidget {
  final String id;
  const GrammarLessonScreen({super.key, required this.id});
  @override
  ConsumerState<GrammarLessonScreen> createState() => _GrammarLessonScreenState();
}

class _GrammarLessonScreenState extends ConsumerState<GrammarLessonScreen> {
  late final GrammarLesson l = ref.read(contentProvider).grammar.firstWhere((g) => g.id == widget.id);

  @override
  void initState() {
    super.initState();
    ref.read(recorderProvider).rememberLesson('/learn/grammar/${l.id}', 'Grammar: ${l.title}');
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(ttsProvider).speak(l.explanation));
  }

  void _startQuiz() {
    final items = [
      for (var i = 0; i < l.exercise.length; i++)
        QuizItem(
          id: '${l.id}:$i',
          prompt: l.exercise[i].prompt,
          speak: l.exercise[i].prompt.replaceAll('___', 'blank'),
          options: l.exercise[i].options.map((o) => QuizOption(o)).toList(),
          answer: l.exercise[i].options.indexOf(l.exercise[i].answer),
          marathiHint: l.marathiExplanation,
        ),
    ]..shuffle();
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ModuleScaffold(
            title: '${l.title} quiz',
            body: QuizRunner(module: Modules.grammar, lessonId: 'lesson:${l.id}', title: l.title, items: items))));
  }

  @override
  Widget build(BuildContext context) {
    final mr = ref.watch(settingsProvider).marathiEnabled;
    return ModuleScaffold(
      title: l.title,
      body: ListView(padding: const EdgeInsets.all(16), children: [
        PastelCard(
          color: AppColors.lavender,
          child: Column(children: [
            const Text('🦉 Buddy explains', style: AppText.small),
            const SizedBox(height: 6),
            Text(l.explanation, style: AppText.heading, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            SpeakButton(text: l.explanation, label: 'Listen'),
          ]),
        ),
        if (mr) ...[
          const SizedBox(height: 12),
          PastelCard(
            color: AppColors.peach,
            child: Column(children: [
              MarathiText(l.marathiTitle, size: 20),
              const SizedBox(height: 4),
              MarathiText(l.marathiExplanation),
              const SizedBox(height: 6),
              SpeakButton(text: l.marathiExplanation, lang: VoiceLang.marathi, label: 'मराठीत ऐका'),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        const Text('Examples', style: AppText.heading),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.3,
          children: [
            for (final e in l.examples)
              PastelCard(
                color: Colors.white,
                onTap: () => ref.read(ttsProvider).speak(e.text),
                semanticLabel: e.text,
                padding: const EdgeInsets.all(8),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(e.emoji, style: const TextStyle(fontSize: 34)),
                  Text(e.text, style: AppText.body, textAlign: TextAlign.center),
                ]),
              ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: _startQuiz, icon: const Icon(Icons.play_arrow_rounded), label: const Text('Practise & quiz')),
        const SizedBox(height: 16),
        PastelCard(
          color: AppColors.mint,
          child: Row(children: [
            const Text('📝', style: TextStyle(fontSize: 30)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Remember', style: AppText.small), Text(l.summary, style: AppText.body)])),
          ]),
        ),
      ]),
    );
  }
}
