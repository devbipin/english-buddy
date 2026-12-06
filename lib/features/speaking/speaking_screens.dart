import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/repositories/progress_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/arrange_runner.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/speak_runner.dart';

class SpeakingHomeScreen extends ConsumerWidget {
  const SpeakingHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(contentProvider);
    final mr = ref.watch(settingsProvider).marathiEnabled;
    final today = DateTime.now();
    final daily = c.scenarios[(today.year * 400 + today.month * 31 + today.day) % c.scenarios.length];
    return ModuleScaffold(
      title: 'Speaking',
      body: ListView(padding: const EdgeInsets.all(16), children: [
        PastelCard(
          color: AppColors.yellow,
          onTap: () => context.push('/learn/speaking/scenario/${daily.id}'),
          semanticLabel: 'Today\'s speaking challenge: ${daily.title}',
          child: Row(children: [
            Text(daily.emoji, style: const TextStyle(fontSize: 40)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Today\'s speaking challenge', style: AppText.small), Text(daily.title, style: AppText.heading)])),
            const Icon(Icons.chevron_right_rounded),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _Tile('🔁', 'Listen & repeat', () => context.push('/learn/speaking/repeat'))),
          const SizedBox(width: 10),
          Expanded(child: _Tile('🧱', 'Build sentences', () => context.push('/learn/speaking/build'))),
          const SizedBox(width: 10),
          Expanded(child: _Tile('🇮🇳', 'Marathi → English', () => context.push('/learn/speaking/mr2en'))),
        ]),
        const SizedBox(height: 16),
        const Text('Talk with Buddy', style: AppText.heading),
        const SizedBox(height: 8),
        for (var i = 0; i < c.scenarios.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PastelCard(
              color: AppColors.pastel(i),
              onTap: () => context.push('/learn/speaking/scenario/${c.scenarios[i].id}'),
              semanticLabel: c.scenarios[i].title,
              child: Row(children: [
                Text(c.scenarios[i].emoji, style: const TextStyle(fontSize: 34)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.scenarios[i].title, style: AppText.heading),
                  if (mr) MarathiText(c.scenarios[i].marathiTitle, align: TextAlign.start, size: 15),
                ])),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  final String emoji, title;
  final VoidCallback onTap;
  const _Tile(this.emoji, this.title, this.onTap);
  @override
  Widget build(BuildContext context) => PastelCard(
        color: AppColors.sky,
        padding: const EdgeInsets.all(10),
        onTap: onTap,
        semanticLabel: title,
        child: Column(children: [Text(emoji, style: const TextStyle(fontSize: 30)), Text(title, style: AppText.small.copyWith(color: AppColors.text), textAlign: TextAlign.center)]),
      );
}

class ScenarioScreen extends ConsumerWidget {
  final String id;
  const ScenarioScreen({super.key, required this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(contentProvider);
    final name = ref.watch(settingsProvider).childName;
    final sc = c.scenarios.firstWhere((s) => s.id == id);
    return ModuleScaffold(
      title: sc.title,
      body: SpeakRunner(
        module: Modules.speaking,
        lessonId: 'scenario:${sc.id}',
        title: sc.title,
        items: [
          for (var i = 0; i < sc.turns.length; i++)
            SpeakItem(
              id: 'scenario:${sc.id}:$i',
              prompt: sc.turns[i].prompt,
              target: sc.turns[i].model.replaceAll('{name}', name),
              groups: sc.turns[i].expected,
              marathi: sc.turns[i].marathiHint,
              emoji: sc.emoji,
              repeatAfterMe: false,
            ),
        ],
      ),
    );
  }
}

class RepeatSentencesScreen extends ConsumerWidget {
  const RepeatSentencesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(contentProvider);
    final name = ref.watch(settingsProvider).childName;
    final r = Random();
    final models = c.scenarios.expand((s) => s.turns.map((t) => (s.emoji, t.model.replaceAll('{name}', name), t.marathiHint))).toList()..shuffle(r);
    return ModuleScaffold(
      title: 'Listen & repeat',
      body: SpeakRunner(
        module: Modules.speaking,
        lessonId: 'repeat',
        title: 'Repeat',
        items: [for (final m in models.take(6)) SpeakItem(id: 'repeat:${m.$2}', prompt: 'Listen and repeat:', target: m.$2, emoji: m.$1, marathi: m.$3)],
      ),
    );
  }
}

class MarathiToEnglishScreen extends ConsumerWidget {
  const MarathiToEnglishScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(contentProvider);
    final name = ref.watch(settingsProvider).childName;
    final items = (List.of(c.marathiToEnglish)..shuffle()).take(6).map((p) {
      final en = p.english.replaceAll('Ayan', name);
      return SpeakItem(id: 'mr2en:${p.english}', prompt: 'Say this in English:', target: en, marathi: p.marathi.replaceAll('अयान', name), repeatAfterMe: false);
    }).toList();
    return ModuleScaffold(title: 'Marathi → English', body: SpeakRunner(module: Modules.speaking, lessonId: 'mr2en', title: 'Translate', items: items));
  }
}

class BuildSentenceScreen extends ConsumerWidget {
  const BuildSentenceScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(contentProvider);
    final words = (c.words.where((w) => w.sentence.split(' ').length.clamp(0, 99) <= 6 && w.emoji.isNotEmpty).toList()..shuffle()).take(6);
    return ModuleScaffold(
      title: 'Build a sentence',
      body: ArrangeRunner(
        module: Modules.speaking,
        lessonId: 'build_sentence',
        instruction: 'Tap the words to make the sentence',
        items: [
          for (final w in words)
            ArrangeItem(id: 'build:${w.id}', tokens: w.sentence.split(' '), joiner: ' ', emoji: w.emoji, speak: w.sentence, marathi: w.marathiSentence),
        ],
      ),
    );
  }
}
