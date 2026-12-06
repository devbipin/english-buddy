import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/content_models.dart';
import '../../core/providers.dart';
import '../../core/repositories/progress_repository.dart';
import '../../core/services/learning_recorder.dart';
import '../../core/services/tts_service.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/arrange_runner.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/quiz_runner.dart';
import '../../shared/widgets/speak_runner.dart';
import 'quiz_builders.dart';

final _boxesProvider = FutureProvider<Map<String, int>>((ref) {
  ref.watch(progressTickProvider);
  return ref.watch(progressRepoProvider).wordBoxes();
});

const vocabActivities = [
  ('picture', '🖼️', 'Match word with picture'),
  ('marathi', '🔁', 'Match English with Marathi'),
  ('listen', '👂', 'Listen and identify'),
  ('missing', '🔡', 'Fill in missing letters'),
  ('rearrange', '🔀', 'Rearrange letters'),
  ('guess', '🤔', 'Guess the word'),
  ('speak', '🗣️', 'Speak the word'),
  ('quiz', '❓', 'Picture quiz'),
];

class VocabularyHomeScreen extends ConsumerWidget {
  const VocabularyHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref.watch(contentProvider);
    final s = ref.watch(settingsProvider);
    final cats = content.categories.where((c) => !s.disabledTopics.contains(c.id)).toList();
    return ModuleScaffold(
      title: 'Vocabulary',
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(
            child: PastelCard(
              color: AppColors.yellow,
              onTap: () => context.push('/learn/vocabulary/review'),
              semanticLabel: 'Revise tricky words',
              child: const Column(children: [Text('🔁', style: TextStyle(fontSize: 30)), Text('Revise tricky words', style: AppText.body, textAlign: TextAlign.center)]),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PastelCard(
              color: AppColors.peach,
              onTap: () => context.push('/learn/vocabulary/favorites'),
              semanticLabel: 'My favourite words',
              child: const Column(children: [Text('💖', style: TextStyle(fontSize: 30)), Text('My favourites', style: AppText.body, textAlign: TextAlign.center)]),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        const Text('Word games', style: AppText.heading),
        const SizedBox(height: 8),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: vocabActivities.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final a = vocabActivities[i];
              return SizedBox(
                width: 120,
                child: PastelCard(
                  color: AppColors.pastel(i),
                  padding: const EdgeInsets.all(8),
                  onTap: () => context.push('/learn/vocabulary/activity/${a.$1}'),
                  semanticLabel: a.$3,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(a.$2, style: const TextStyle(fontSize: 30)),
                    Text(a.$3, style: AppText.small.copyWith(color: AppColors.text), textAlign: TextAlign.center, maxLines: 2),
                  ]),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Text('Word topics (${content.words.length} words)', style: AppText.heading),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, c) => GridView.count(
            crossAxisCount: c.maxWidth > 600 ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.2,
            children: [
              for (var i = 0; i < cats.length; i++)
                ModuleCard(
                  emoji: cats[i].emoji,
                  title: cats[i].name,
                  subtitle: s.marathiEnabled ? cats[i].marathiName : '${content.wordsIn(cats[i].id).length} words',
                  color: AppColors.pastel(i),
                  onTap: () => context.push('/learn/vocabulary/topic/${cats[i].id}'),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

class CategoryWordsScreen extends ConsumerWidget {
  final String categoryId;
  const CategoryWordsScreen({super.key, required this.categoryId});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref.watch(contentProvider);
    final cat = content.category(categoryId);
    final words = content.wordsIn(categoryId);
    final boxes = ref.watch(_boxesProvider).value ?? const {};
    return ModuleScaffold(
      title: cat.name,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(children: [
            Expanded(child: FilledButton.icon(onPressed: () => context.push('/learn/vocabulary/topic/$categoryId/card/0'), icon: const Icon(Icons.style_rounded), label: const Text('Flashcards'))),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton.icon(onPressed: () => context.push('/learn/vocabulary/activity/quiz?topic=$categoryId'), icon: const Icon(Icons.quiz_rounded), label: const Text('Quiz'))),
          ]),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 170, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.9),
            itemCount: words.length,
            itemBuilder: (_, i) {
              final w = words[i];
              final box = boxes[w.id] ?? 0;
              return PastelCard(
                onTap: () {
                  ref.read(recorderProvider).rememberLesson('/learn/vocabulary/topic/$categoryId/card/$i', '${cat.name} words');
                  context.push('/learn/vocabulary/topic/$categoryId/card/$i');
                },
                semanticLabel: '${w.word}${box >= 3 ? ', learned' : ''}',
                padding: const EdgeInsets.all(8),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  WordPicture.word(w, size: 72),
                  const SizedBox(height: 6),
                  FittedBox(child: Text(w.word, style: AppText.heading.copyWith(fontSize: 18))),
                  Text(box == 0 ? ' ' : List.filled(box.clamp(1, 5), '★').join(), style: const TextStyle(color: AppColors.gold, fontSize: 14)),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// Flashcards for a list of words (category, review list or favourites).
class WordCardsScreen extends ConsumerStatefulWidget {
  final List<VocabWord> words;
  final int initial;
  final String title;
  const WordCardsScreen({super.key, required this.words, this.initial = 0, required this.title});
  @override
  ConsumerState<WordCardsScreen> createState() => _WordCardsScreenState();
}

class _WordCardsScreenState extends ConsumerState<WordCardsScreen> {
  late final _pc = PageController(initialPage: widget.initial.clamp(0, widget.words.isEmpty ? 0 : widget.words.length - 1));
  late int _page = widget.initial;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakCurrent());
  }

  void _speakCurrent() {
    if (widget.words.isEmpty) return;
    ref.read(ttsProvider).speak(widget.words[_page.clamp(0, widget.words.length - 1)].word);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.words.isEmpty) return ModuleScaffold(title: widget.title, body: const EmptyState(text: 'No words here yet.'));
    return ModuleScaffold(
      title: '${widget.title} ${_page + 1}/${widget.words.length}',
      body: Column(children: [
        Expanded(
          child: PageView.builder(
            controller: _pc,
            itemCount: widget.words.length,
            onPageChanged: (p) {
              setState(() => _page = p);
              _speakCurrent();
            },
            itemBuilder: (_, i) => WordCard(word: widget.words[i]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            IconButton.filledTonal(
                tooltip: 'Previous word',
                onPressed: _page == 0 ? null : () => _pc.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                icon: const Icon(Icons.arrow_back_rounded)),
            const Spacer(),
            IconButton.filled(
                tooltip: 'Next word',
                iconSize: 32,
                onPressed: _page >= widget.words.length - 1 ? null : () => _pc.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                icon: const Icon(Icons.arrow_forward_rounded)),
          ]),
        ),
      ]),
    );
  }
}

class WordCard extends ConsumerStatefulWidget {
  final VocabWord word;
  const WordCard({super.key, required this.word});
  @override
  ConsumerState<WordCard> createState() => _WordCardState();
}

class _WordCardState extends ConsumerState<WordCard> {
  bool? _fav;

  @override
  void initState() {
    super.initState();
    ref.read(progressRepoProvider).isFavorite(widget.word.id).then((v) {
      if (mounted) setState(() => _fav = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.word;
    final s = ref.watch(settingsProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: PastelCard(
        color: AppColors.pastel(w.id.hashCode.abs()),
        child: Column(children: [
          Align(
            alignment: Alignment.topRight,
            child: IconButton(
              tooltip: _fav == true ? 'Remove from favourites' : 'Add to favourites',
              iconSize: 34,
              onPressed: () async {
                final v = await ref.read(progressRepoProvider).toggleFavorite(w.id);
                setState(() => _fav = v);
              },
              icon: Icon(_fav == true ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: AppColors.pink),
            ),
          ),
          WordPicture.word(w, size: 150, color: Colors.white),
          const SizedBox(height: 12),
          Text(w.word, style: AppText.title.copyWith(fontSize: 38)),
          if (w.syllables.length > 1)
            Wrap(spacing: 6, children: [
              for (final sy in w.syllables)
                Chip(label: Text(sy, style: AppText.body), backgroundColor: Colors.white, side: BorderSide.none),
            ]),
          if (s.marathiEnabled) ...[const SizedBox(height: 4), MarathiText(w.marathi, size: 26)],
          const SizedBox(height: 10),
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
            SpeakButton(text: w.word, label: 'Listen'),
            SpeakButton(text: w.word, slow: true, label: 'Slowly'),
            if (s.marathiEnabled) SpeakButton(text: w.marathi, lang: VoiceLang.marathi, label: 'मराठी'),
          ]),
          const Divider(height: 28),
          Text(w.sentence, style: AppText.heading, textAlign: TextAlign.center),
          if (s.marathiEnabled) Padding(padding: const EdgeInsets.only(top: 4), child: MarathiText(w.marathiSentence)),
          const SizedBox(height: 6),
          SpeakButton(text: w.sentence, label: 'Hear sentence'),
          const SizedBox(height: 14),
          Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ModuleScaffold(
                      title: 'Listen and repeat',
                      body: SpeakRunner(module: Modules.vocabulary, lessonId: 'repeat:${w.id}', title: 'Repeat', items: [
                        SpeakItem(id: 'repeat:${w.id}', prompt: 'Listen and repeat after me:', target: w.word, emoji: w.emoji, wordId: w.id, marathi: w.marathi),
                        SpeakItem(id: 'repeat_sentence:${w.id}', prompt: 'Now say the sentence:', target: w.sentence, emoji: w.emoji, marathi: w.marathiSentence),
                      ])))),
              icon: const Icon(Icons.record_voice_over_rounded),
              label: const Text('Listen & repeat'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ModuleScaffold(
                      title: 'Speaking practice',
                      body: SpeakRunner(module: Modules.vocabulary, lessonId: 'speak:${w.id}', title: 'Speak', items: [
                        SpeakItem(id: 'speak:${w.id}', prompt: 'What is this? Say the word.', target: w.word, emoji: w.emoji, wordId: w.id, repeatAfterMe: false),
                      ])))),
              icon: const Icon(Icons.mic_rounded),
              label: const Text('Speaking practice'),
            ),
          ]),
        ]),
      ),
    );
  }
}

class CategoryCardsRoute extends ConsumerWidget {
  final String categoryId;
  final int index;
  const CategoryCardsRoute({super.key, required this.categoryId, required this.index});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(contentProvider);
    return WordCardsScreen(words: c.wordsIn(categoryId), initial: index, title: c.category(categoryId).name);
  }
}

final _reviewProvider = FutureProvider<List<VocabWord>>((ref) async {
  final c = ref.watch(contentProvider);
  final due = await ref.watch(progressRepoProvider).dueWords(limit: 12);
  return due.map((id) => c.wordById[id]).whereType<VocabWord>().toList();
});

final _favoritesProvider = FutureProvider<List<VocabWord>>((ref) async {
  ref.watch(progressTickProvider);
  final c = ref.watch(contentProvider);
  final f = await ref.watch(progressRepoProvider).favorites();
  return f.map((id) => c.wordById[id]).whereType<VocabWord>().toList();
});

/// Spaced repetition review: due words first, in a picture quiz.
class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(_reviewProvider);
    final c = ref.watch(contentProvider);
    return ModuleScaffold(
      title: 'Revise tricky words',
      body: due.when(
        loading: () => const LoadingState(),
        error: (e, _) => ErrorState(text: 'Could not load your words.', onRetry: () => ref.invalidate(_reviewProvider)),
        data: (words) {
          if (words.isEmpty) {
            return EmptyState(
              text: 'No words to revise right now. Great work! Learn some new words and they will come back here for practice.',
              action: FilledButton(onPressed: () => context.pop(), child: const Text('OK')),
            );
          }
          final qb = QuizBuilders(c);
          final withPic = words.where((w) => w.emoji.isNotEmpty).toList();
          final items = [...qb.pictureToWord(withPic), ...qb.englishToMarathi(words.where((w) => w.emoji.isEmpty).toList())];
          return QuizRunner(module: Modules.vocabulary, lessonId: 'review', title: 'Review', items: items);
        },
      ),
    );
  }
}

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(_favoritesProvider);
    return f.when(
      loading: () => const ModuleScaffold(title: 'My favourites', body: LoadingState()),
      error: (e, _) => ModuleScaffold(title: 'My favourites', body: ErrorState(text: 'Could not load favourites.', onRetry: () => ref.invalidate(_favoritesProvider))),
      data: (words) => words.isEmpty
          ? const ModuleScaffold(title: 'My favourites', body: EmptyState(text: 'Tap the heart on a word card to save your favourite words here.'))
          : WordCardsScreen(words: words, title: 'My favourites'),
    );
  }
}

/// The eight vocabulary activities.
class VocabActivityScreen extends ConsumerStatefulWidget {
  final String type;
  final String? topic;
  const VocabActivityScreen({super.key, required this.type, this.topic});
  @override
  ConsumerState<VocabActivityScreen> createState() => _VocabActivityScreenState();
}

class _VocabActivityScreenState extends ConsumerState<VocabActivityScreen> {
  late final Widget _body = _build();

  Widget _build() {
    final c = ref.read(contentProvider);
    final s = ref.read(settingsProvider);
    final qb = QuizBuilders(c, disabledTopics: s.disabledTopics);
    final n = 6 + s.difficulty * 2;
    final pic = qb.pick(qb.pool(category: widget.topic), n);
    final simple = qb.pick(qb.pool(category: widget.topic, singleWord: true).where((w) => w.word.length <= 4 + s.difficulty * 2).toList(), n);
    final id = 'activity:${widget.type}${widget.topic == null ? '' : ':${widget.topic}'}';
    return switch (widget.type) {
      'picture' => QuizRunner(module: Modules.vocabulary, lessonId: id, title: 'Match', items: qb.wordToPicture(pic)),
      'marathi' => QuizRunner(module: Modules.vocabulary, lessonId: id, title: 'Match', items: qb.englishToMarathi(pic), showMarathiHints: false),
      'listen' => QuizRunner(module: Modules.vocabulary, lessonId: id, title: 'Listen', items: qb.listenAndIdentify(pic)),
      'missing' => QuizRunner(module: Modules.vocabulary, lessonId: id, title: 'Missing', items: qb.missingLetter(simple)),
      'guess' => QuizRunner(module: Modules.vocabulary, lessonId: id, title: 'Guess', items: qb.guessTheWord(qb.pick(qb.pool(category: widget.topic, needEmoji: false, singleWord: true), n))),
      'rearrange' => ArrangeRunner(
          module: Modules.vocabulary,
          lessonId: id,
          instruction: 'Tap the letters to make the word',
          items: simple.map((w) => ArrangeItem(id: 'arrange:${w.id}', tokens: w.word.split(''), emoji: w.emoji, speak: w.word, marathi: w.marathi, wordId: w.id)).toList(),
        ),
      'speak' => SpeakRunner(
          module: Modules.vocabulary,
          lessonId: id,
          title: 'Speak',
          items: pic.map((w) => SpeakItem(id: 'speak:${w.id}', prompt: 'What is this? Say the word.', target: w.word, emoji: w.emoji, wordId: w.id, repeatAfterMe: false, marathi: w.marathi)).toList(),
        ),
      _ => QuizRunner(module: Modules.vocabulary, lessonId: id, title: 'Quiz', items: qb.pictureToWord(pic)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final title = vocabActivities.firstWhere((a) => a.$1 == widget.type, orElse: () => vocabActivities.last).$3;
    return ModuleScaffold(title: title, body: _body);
  }
}
