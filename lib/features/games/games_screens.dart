import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/content_models.dart';
import '../../core/providers.dart';
import '../../core/repositories/progress_repository.dart';
import '../../core/services/audio_service.dart';
import '../../core/services/learning_recorder.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/arrange_runner.dart';
import '../../shared/widgets/buddy_owl.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/quiz_runner.dart';
import '../vocabulary/quiz_builders.dart';

class GameInfo {
  final String id, emoji, title, skill;
  const GameInfo(this.id, this.emoji, this.title, this.skill);
}

const games = [
  GameInfo('word_match', '🧩', 'Word Match', 'Words and pictures'),
  GameInfo('memory', '🃏', 'Memory Cards', 'Remember word pairs'),
  GameInfo('spelling_bee', '🐝', 'Spelling Bee', 'Spell what you hear'),
  GameInfo('word_puzzle', '🔤', 'Word Puzzle', 'Unscramble letters'),
  GameInfo('listen_tap', '👂', 'Listen and Tap', 'Listening'),
  GameInfo('picture_quiz', '🖼️', 'Picture Quiz', 'Name the picture'),
  GameInfo('build_sentence', '🧱', 'Build a Sentence', 'Word order'),
  GameInfo('phonics_train', '🚂', 'Phonics Train', 'First sounds'),
  GameInfo('balloon_pop', '🎈', 'Balloon Word Pop', 'Find the word'),
  GameInfo('guess_animal', '🦁', 'Guess the Animal', 'Read the clues'),
  GameInfo('missing_letter', '🔡', 'Missing Letter', 'Spelling'),
  GameInfo('treasure_hunt', '🗺️', 'Treasure Hunt', 'Mixed challenges'),
];

class GamesHomeScreen extends StatelessWidget {
  const GamesHomeScreen({super.key});
  @override
  Widget build(BuildContext context) => ModuleScaffold(
        title: 'Fun Games',
        body: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 200, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1),
          itemCount: games.length,
          itemBuilder: (_, i) => ModuleCard(emoji: games[i].emoji, title: games[i].title, subtitle: games[i].skill, color: AppColors.pastel(i), onTap: () => context.push('/games/${games[i].id}')),
        ),
      );
}

const _animalClues = {
  'elephant': ['I am very big.', 'I am grey.', 'I have a long trunk.'],
  'giraffe': ['I am very tall.', 'I have a long neck.', 'I eat leaves from tall trees.'],
  'lion': ['I am the king of the forest.', 'I have a big mane.', 'I roar loudly.'],
  'monkey': ['I love bananas.', 'I climb trees.', 'I have a long tail.'],
  'cow': ['I give milk.', 'I eat grass.', 'I say moo.'],
  'rabbit': ['I have long ears.', 'I hop fast.', 'I like carrots.'],
  'frog': ['I am green.', 'I jump.', 'I live near water.'],
  'tortoise': ['I walk very slowly.', 'I have a hard shell.', 'I can live for many years.'],
  'camel': ['I live in the desert.', 'I have a hump.', 'I can walk without water for days.'],
  'zebra': ['I look like a horse.', 'I have black and white stripes.', 'I live in grasslands.'],
  'dog': ['I bark.', 'I guard the house.', 'I wag my tail.'],
  'tiger': ['I have orange fur.', 'I have black stripes.', 'I am India\'s national animal.'],
};

class GameScreen extends ConsumerWidget {
  final String id;
  const GameScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = games.firstWhere((g) => g.id == id, orElse: () => games.first);
    final c = ref.read(contentProvider);
    final s = ref.read(settingsProvider);
    final qb = QuizBuilders(c, disabledTopics: s.disabledTopics);
    final lesson = 'game:$id';
    const m = Modules.games;
    final n = 6 + s.difficulty * 2;
    final simple = qb.pick(qb.pool(singleWord: true).where((w) => w.word.length <= 3 + s.difficulty * 2).toList(), n);
    Widget body;
    switch (id) {
      case 'word_match':
        body = QuizRunner(module: m, lessonId: lesson, title: info.title, items: qb.wordToPicture(qb.pick(qb.pool(), n)));
      case 'memory':
        body = MemoryGame(words: qb.pick(qb.pool(singleWord: true), 3 + s.difficulty));
      case 'spelling_bee':
        body = ArrangeRunner(module: m, lessonId: lesson, instruction: 'Listen and spell the word',
            items: simple.map((w) => ArrangeItem(id: 'bee:${w.id}', tokens: w.word.split(''), speak: w.word, wordId: w.id)).toList());
      case 'word_puzzle':
        body = ArrangeRunner(module: m, lessonId: lesson, instruction: 'Unscramble the letters',
            items: simple.map((w) => ArrangeItem(id: 'puzzle:${w.id}', tokens: w.word.split(''), emoji: w.emoji, wordId: w.id, marathi: w.marathi)).toList());
      case 'listen_tap':
        body = QuizRunner(module: m, lessonId: lesson, title: info.title, items: qb.listenAndTapPicture(qb.pick(qb.pool(), n)));
      case 'picture_quiz':
        body = QuizRunner(module: m, lessonId: lesson, title: info.title, items: qb.pictureToWord(qb.pick(qb.pool(), n)));
      case 'build_sentence':
        final ws = qb.pick(c.words.where((w) => w.sentence.split(' ').length <= 4 + s.difficulty && w.emoji.isNotEmpty).toList(), 6);
        body = ArrangeRunner(module: m, lessonId: lesson, instruction: 'Build the sentence', items: [
          for (final w in ws) ArrangeItem(id: 'sentence:${w.id}', tokens: w.sentence.split(' '), joiner: ' ', emoji: w.emoji, speak: w.sentence),
        ]);
      case 'phonics_train':
        body = QuizRunner(module: m, lessonId: lesson, title: info.title, items: _trainItems(c));
      case 'balloon_pop':
        body = BalloonPopGame(words: qb.pick(qb.pool(singleWord: true), 6));
      case 'guess_animal':
        body = QuizRunner(module: m, lessonId: lesson, title: info.title, items: _animalItems(c));
      case 'missing_letter':
        body = QuizRunner(module: m, lessonId: lesson, title: info.title, items: qb.missingLetter(simple));
      default:
        body = TreasureHunt(builders: qb);
    }
    return ModuleScaffold(title: info.title, body: body);
  }

  List<QuizItem> _trainItems(LearningContent c) {
    final r = Random();
    final words = c.phonics.where((p) => p.level == 3 || p.level == 5).expand((p) => p.words).toList()..shuffle(r);
    return words.take(8).map((w) {
      final first = w.segments.first;
      final opts = <String>{first};
      for (final o in (['s', 'm', 't', 'b', 'p', 'h', 'd', 'f', 'sh', 'ch', 'r', 'l']..shuffle(r))) {
        if (opts.length >= 3) break;
        opts.add(o);
      }
      final list = opts.toList()..shuffle(r);
      return QuizItem(
        id: 'train:${w.word}',
        prompt: '🚂 [ ? ] ${w.segments.skip(1).map((e) => '[ $e ]').join(' ')}',
        promptEmoji: w.emoji,
        promptWord: w.word,
        speak: w.word,
        options: list.map((o) => QuizOption(o)).toList(),
        answer: list.indexOf(first),
      );
    }).toList();
  }

  List<QuizItem> _animalItems(LearningContent c) {
    final r = Random();
    final names = _animalClues.keys.toList()..shuffle(r);
    return names.take(6).map((a) {
      final w = c.wordByText[a]!;
      final others = (names.where((x) => x != a).toList()..shuffle(r)).take(2).map((x) => c.wordByText[x]!).toList();
      final opts = [w, ...others]..shuffle(r);
      final clues = _animalClues[a]!.join(' ');
      return QuizItem(id: 'animal:$a', prompt: clues, speak: '$clues Who am I?', options: opts.map((o) => QuizOption(o.word, emoji: o.emoji)).toList(), answer: opts.indexOf(w), wordId: w.id, marathiHint: w.marathi);
    }).toList();
  }
}

/// Flip cards to find picture–word pairs. No timer, no penalty.
class MemoryGame extends ConsumerStatefulWidget {
  final List<VocabWord> words;
  const MemoryGame({super.key, required this.words});
  @override
  ConsumerState<MemoryGame> createState() => _MemoryGameState();
}

class _MemoryGameState extends ConsumerState<MemoryGame> {
  late final List<(String, bool)> _cards = [
    for (final w in widget.words) ...[(w.id, true), (w.id, false)]
  ]..shuffle();
  final Set<int> _open = {}, _matched = {};
  int _flips = 0;
  bool _lock = false;
  final _start = DateTime.now();

  Future<void> _tap(int i) async {
    if (_lock || _open.contains(i) || _matched.contains(i)) return;
    ref.read(audioProvider).play(Sfx.tap);
    setState(() => _open.add(i));
    final w = ref.read(contentProvider).wordById[_cards[i].$1]!;
    ref.read(ttsProvider).speak(w.word);
    if (_open.length == 2) {
      _flips++;
      _lock = true;
      final a = _open.first, b = _open.last;
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      if (_cards[a].$1 == _cards[b].$1) {
        _matched.addAll([a, b]);
        final rec = ref.read(recorderProvider);
        await rec.record(module: Modules.games, itemId: 'memory:${_cards[a].$1}', correct: true, wordId: _cards[a].$1, starKey: rec.dailyKey(Modules.games, 'memory:${_cards[a].$1}'));
      }
      setState(() {
        _open.clear();
        _lock = false;
      });
      if (_matched.length == _cards.length) {
        final badges = await ref.read(recorderProvider).completeLesson(module: Modules.games, itemId: 'game:memory', score: 1, seconds: DateTime.now().difference(_start).inSeconds);
        if (mounted) await showCelebration(context, title: 'You found them all!', message: 'You used $_flips turns.', stars: 3, badges: badges);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.read(contentProvider);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        const Text('Find the matching picture and word!', style: AppText.heading, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 130, mainAxisSpacing: 10, crossAxisSpacing: 10),
            itemCount: _cards.length,
            itemBuilder: (_, i) {
              final w = c.wordById[_cards[i].$1]!;
              final up = _open.contains(i) || _matched.contains(i);
              return Semantics(
                button: true,
                label: up ? (_cards[i].$2 ? 'Picture of ${w.word}' : 'Word ${w.word}') : 'Hidden card ${i + 1}',
                child: GestureDetector(
                  onTap: () => _tap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    decoration: BoxDecoration(
                      color: _matched.contains(i) ? AppColors.mint : (up ? Colors.white : AppColors.purple),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [BoxShadow(color: AppColors.text.withValues(alpha: .1), blurRadius: 6)],
                    ),
                    alignment: Alignment.center,
                    child: ExcludeSemantics(
                      child: up
                          ? (_cards[i].$2 ? Text(w.emoji, style: const TextStyle(fontSize: 40)) : FittedBox(child: Padding(padding: const EdgeInsets.all(6), child: Text(w.word, style: AppText.heading))))
                          : const Text('🦉', style: TextStyle(fontSize: 34)),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// Balloons float gently; Buddy says a word and the child pops the matching balloon.
class BalloonPopGame extends ConsumerStatefulWidget {
  final List<VocabWord> words;
  const BalloonPopGame({super.key, required this.words});
  @override
  ConsumerState<BalloonPopGame> createState() => _BalloonPopGameState();
}

class _BalloonPopGameState extends ConsumerState<BalloonPopGame> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat(reverse: true);
  int _round = 0, _score = 0;
  final Set<String> _popped = {};
  String? _msg;
  final _r = Random();
  late List<VocabWord> _choices;
  final _start = DateTime.now();

  VocabWord get _target => widget.words[_round];

  @override
  void initState() {
    super.initState();
    _setupRound();
  }

  void _setupRound() {
    final others = (widget.words.where((w) => w.id != _target.id).toList()..shuffle(_r)).take(3);
    _choices = [_target, ...others]..shuffle(_r);
    _popped.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(ttsProvider).speak('Pop the balloon: ${_target.word}'));
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  Future<void> _pop(VocabWord w) async {
    if (_popped.contains(w.id)) return;
    setState(() => _popped.add(w.id));
    final rec = ref.read(recorderProvider);
    if (w.id == _target.id) {
      ref.read(audioProvider).play(Sfx.pop);
      final first = _popped.length == 1;
      if (first) _score++;
      setState(() => _msg = 'Pop! You found "${w.word}"!');
      await rec.record(module: Modules.games, itemId: 'balloon:${w.id}', correct: first, wordId: w.id, starKey: first ? rec.dailyKey(Modules.games, 'balloon:${w.id}') : null, sound: false);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      if (_round + 1 >= widget.words.length) {
        final badges = await rec.completeLesson(module: Modules.games, itemId: 'game:balloon_pop', score: _score / widget.words.length, seconds: DateTime.now().difference(_start).inSeconds);
        if (mounted) await showCelebration(context, title: 'Balloon champion!', message: 'You popped $_score on the first try.', stars: 3, badges: badges);
        if (mounted) Navigator.of(context).maybePop();
        return;
      }
      setState(() {
        _round++;
        _msg = null;
        _setupRound();
      });
    } else {
      setState(() => _msg = 'That says "${w.word}". Listen again!');
      ref.read(ttsProvider).speak(_target.word);
    }
  }

  @override
  Widget build(BuildContext context) {
    const colors = [AppColors.pink, AppColors.blue, AppColors.green, AppColors.orange];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          const BuddyOwl(mood: BuddyMood.encouraging, size: 70),
          Expanded(child: Text('Pop the balloon that says the word you hear.', style: AppText.body)),
          SpeakButton(text: _target.word),
        ]),
      ),
      Expanded(
        child: AnimatedBuilder(
          animation: _float,
          builder: (_, _) => LayoutBuilder(
            builder: (context, c) => Stack(children: [
              for (var i = 0; i < _choices.length; i++)
                if (!_popped.contains(_choices[i].id) || _choices[i].id != _target.id)
                  Positioned(
                    left: (c.maxWidth / _choices.length) * i + 6,
                    top: c.maxHeight * (0.15 + 0.12 * sin(_float.value * pi + i * 1.7)),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: _popped.contains(_choices[i].id) ? 0.3 : 1,
                      child: Semantics(
                        button: true,
                        label: 'Balloon ${_choices[i].word}',
                        child: GestureDetector(
                          onTap: () => _pop(_choices[i]),
                          child: Column(children: [
                            Container(
                              width: c.maxWidth / _choices.length - 12,
                              height: (c.maxWidth / _choices.length - 12) * 1.2,
                              decoration: BoxDecoration(color: colors[i % 4], borderRadius: const BorderRadius.all(Radius.elliptical(100, 120))),
                              alignment: Alignment.center,
                              child: FittedBox(child: Padding(padding: const EdgeInsets.all(6), child: Text(_choices[i].word, style: AppText.heading.copyWith(color: Colors.white)))),
                            ),
                            Container(width: 2, height: 40, color: AppColors.textSoft),
                          ]),
                        ),
                      ),
                    ),
                  ),
            ]),
          ),
        ),
      ),
      if (_msg != null) Padding(padding: const EdgeInsets.all(12), child: FeedbackBanner(FeedbackKind.info, _msg!)),
    ]);
  }
}

/// Five mixed challenges along a map; finish them all to open the treasure chest.
class TreasureHunt extends ConsumerStatefulWidget {
  final QuizBuilders builders;
  const TreasureHunt({super.key, required this.builders});
  @override
  ConsumerState<TreasureHunt> createState() => _TreasureHuntState();
}

class _TreasureHuntState extends ConsumerState<TreasureHunt> {
  late final List<QuizItem> _stops = () {
    final b = widget.builders;
    final p = b.pick(b.pool(singleWord: true), 5);
    // Missing-letter puzzles need words of 3+ letters.
    final spellWord = b.pick(b.pool(singleWord: true).where((w) => w.word.length >= 3).toList(), 1);
    return [
      b.pictureToWord([p[0]]).first,
      b.listenAndTapPicture([p[1]]).first,
      b.missingLetter(spellWord).first,
      b.englishToMarathi([p[3]]).first,
      b.opposites(1).first,
    ];
  }();
  int _at = 0;
  final _start = DateTime.now();

  Future<void> _open(int i) async {
    if (i != _at) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ModuleScaffold(
        title: 'Clue ${i + 1}',
        body: QuizRunner(
          module: Modules.games,
          lessonId: 'treasure:$i',
          title: 'Clue',
          items: [_stops[i]],
          celebrate: false,
          onFinished: (_, _) => Future<void>.delayed(const Duration(milliseconds: 300), () {
            if (mounted) Navigator.of(context).pop();
          }),
        ),
      ),
    ));
    if (!mounted) return;
    setState(() => _at = max(_at, i + 1));
    if (_at >= _stops.length) {
      final badges = await ref.read(recorderProvider).completeLesson(module: Modules.games, itemId: 'game:treasure_hunt', score: 1, seconds: DateTime.now().difference(_start).inSeconds);
      if (mounted) await showCelebration(context, title: 'You found the treasure! 💎', stars: 3, badges: badges);
    }
  }

  @override
  Widget build(BuildContext context) {
    const icons = ['🌴', '🏝️', '⛰️', '🌉', '🏰'];
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Follow the map! Answer each clue to reach the treasure.', style: AppText.heading, textAlign: TextAlign.center),
      const SizedBox(height: 16),
      for (var i = 0; i < _stops.length; i++) ...[
        Align(
          alignment: i.isEven ? Alignment.centerLeft : Alignment.centerRight,
          child: SizedBox(
            width: 200,
            child: PastelCard(
              color: i < _at ? AppColors.mint : (i == _at ? AppColors.yellow : const Color(0xFFEDEDED)),
              onTap: i == _at ? () => _open(i) : null,
              semanticLabel: 'Clue ${i + 1}${i < _at ? ', solved' : (i == _at ? ', tap to open' : ', locked')}',
              child: Row(children: [
                Text(i < _at ? '✅' : icons[i], style: const TextStyle(fontSize: 34)),
                const SizedBox(width: 10),
                Text('Clue ${i + 1}', style: AppText.heading),
              ]),
            ),
          ),
        ),
        const Center(child: Text('⋮', style: TextStyle(fontSize: 26, color: AppColors.textSoft))),
      ],
      Center(child: Text(_at >= _stops.length ? '💎🏆💎' : '🧰', style: const TextStyle(fontSize: 64))),
    ]);
  }
}
