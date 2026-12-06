import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/content_models.dart';
import '../../core/providers.dart';
import '../../core/repositories/progress_repository.dart';
import '../../core/services/learning_recorder.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/arrange_runner.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/quiz_runner.dart';
import '../../shared/widgets/speak_runner.dart';

final _phonicsDoneProvider = FutureProvider<Set<String>>((ref) {
  ref.watch(progressTickProvider);
  return ref.watch(progressRepoProvider).completedItems(Modules.phonics, minScore: 0.6);
});

class PhonicsHomeScreen extends ConsumerWidget {
  const PhonicsHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final levels = ref.watch(contentProvider).phonics;
    final done = ref.watch(_phonicsDoneProvider).value ?? const {};
    final mr = ref.watch(settingsProvider).marathiEnabled;
    return ModuleScaffold(
      title: 'Phonics',
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: levels.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          final l = levels[i];
          final finished = done.any((d) => d.startsWith('level:${l.level}'));
          return PastelCard(
            color: AppColors.pastel(i),
            onTap: () => context.push('/learn/phonics/${l.level}'),
            semanticLabel: 'Level ${l.level}: ${l.title}${finished ? ', completed' : ''}',
            child: Row(children: [
              CircleAvatar(radius: 28, backgroundColor: Colors.white, child: Text('${l.level}', style: AppText.title)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.title, style: AppText.heading),
                  if (mr) MarathiText(l.marathiTitle, align: TextAlign.start, size: 15),
                ]),
              ),
              Text(finished ? '✅' : '▶️', style: const TextStyle(fontSize: 26)),
            ]),
          );
        },
      ),
    );
  }
}

/// Plays a sound: a verified recording if bundled, otherwise the keyword word (never an isolated TTS phoneme).
Future<void> playSound(WidgetRef ref, PhonicsSound s) async {
  final played = await ref.read(audioProvider).playPhoneme(s.id);
  if (!played) await ref.read(ttsProvider).speak('${s.keyword}. ${s.keyword}.', slow: true);
}

class PhonicsLevelScreen extends ConsumerWidget {
  final int level;
  const PhonicsLevelScreen({super.key, required this.level});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(contentProvider).phonics.firstWhere((p) => p.level == level);
    final mr = ref.watch(settingsProvider).marathiEnabled;
    ref.read(recorderProvider).rememberLesson('/learn/phonics/$level', 'Phonics level $level');
    void open(String title, Widget body) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ModuleScaffold(title: title, body: body)));
    final acts = PhonicsActivities(l, Random());
    return ModuleScaffold(
      title: 'Level $level: ${l.title}',
      body: ListView(padding: const EdgeInsets.all(16), children: [
        PastelCard(
          color: AppColors.sky,
          child: Column(children: [
            Text(l.intro, style: AppText.body, textAlign: TextAlign.center),
            if (mr) ...[const SizedBox(height: 6), MarathiText(l.marathiIntro, size: 16)],
            const SizedBox(height: 6),
            SpeakButton(text: l.intro, label: 'Listen'),
          ]),
        ),
        const SizedBox(height: 16),
        if (l.sounds.isNotEmpty) ...[
          const Text('Sounds', style: AppText.heading),
          const SizedBox(height: 4),
          const _AudioNote(),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [for (final s in l.sounds) _SoundTile(sound: s, showMarathi: mr)]),
          const SizedBox(height: 16),
        ],
        if (l.sightWords.isNotEmpty) ...[
          const Text('Sight words', style: AppText.heading),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final w in l.sightWords)
              ActionChip(label: Text(w, style: AppText.heading.copyWith(fontSize: 20)), onPressed: () => ref.read(ttsProvider).speak(w)),
          ]),
          const SizedBox(height: 16),
        ],
        const Text('Activities', style: AppText.heading),
        const SizedBox(height: 8),
        _ActTile('🚂', 'Blend the sounds', 'Watch the sounds join to make a word', () => open('Blend the sounds', BlendingLesson(words: l.words, level: level))),
        _ActTile('👂', 'Listen and find the sound', 'Which sound does the word start with?', () => open('Find the sound', QuizRunner(module: Modules.phonics, lessonId: 'level:$level:first', title: 'Sound', items: acts.firstSound()))),
        _ActTile('🧩', 'Missing sound', 'Choose the sound that is missing', () => open('Missing sound', QuizRunner(module: Modules.phonics, lessonId: 'level:$level:missing', title: 'Missing', items: acts.missingSound()))),
        _ActTile('🔠', 'Build the word', 'Tap the sounds in order', () => open('Build the word', ArrangeRunner(module: Modules.phonics, lessonId: 'level:$level:build', instruction: 'Tap the sounds in order', items: acts.buildWord()))),
        if (acts.rhymes().isNotEmpty)
          _ActTile('🎵', 'Rhyming words', 'Find the word that rhymes', () => open('Rhyming words', QuizRunner(module: Modules.phonics, lessonId: 'level:$level:rhyme', title: 'Rhyme', items: acts.rhymes()))),
        _ActTile('🗣️', 'Say the words', 'Practise saying each word', () => open('Say the words', SpeakRunner(module: Modules.phonics, lessonId: 'level:$level:say', title: 'Say', items: acts.say()))),
      ]),
    );
  }
}

class _AudioNote extends ConsumerWidget {
  const _AudioNote();
  @override
  Widget build(BuildContext context, WidgetRef ref) => FutureBuilder<bool>(
        future: ref.read(audioProvider).hasPhoneme('l_a'),
        builder: (_, snap) => snap.data == true
            ? const SizedBox.shrink()
            : const Text('Tap a sound to hear it inside its key word. (Recorded single sounds can be added by a parent or teacher — see the README.)',
                style: AppText.small),
      );
}

class _ActTile extends StatelessWidget {
  final String emoji, title, subtitle;
  final VoidCallback onTap;
  const _ActTile(this.emoji, this.title, this.subtitle, this.onTap);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: PastelCard(
          onTap: onTap,
          semanticLabel: title,
          child: Row(children: [
            Text(emoji, style: const TextStyle(fontSize: 34)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: AppText.heading), Text(subtitle, style: AppText.small)])),
            const Icon(Icons.chevron_right_rounded),
          ]),
        ),
      );
}

class _SoundTile extends ConsumerWidget {
  final PhonicsSound sound;
  final bool showMarathi;
  const _SoundTile({required this.sound, required this.showMarathi});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = sound.grapheme.replaceAll('_', '…');
    final upper = sound.id.startsWith('l_') ? '${sound.grapheme.toUpperCase()} ' : '';
    return Semantics(
      button: true,
      label: '$g as in ${sound.keyword}',
      child: SizedBox(
        width: 100,
        child: PastelCard(
          color: AppColors.yellow,
          padding: const EdgeInsets.all(8),
          onTap: () => playSound(ref, sound),
          child: ExcludeSemantics(
            child: Column(children: [
              Text('$upper$g', style: AppText.title.copyWith(fontSize: 28, color: AppColors.purple)),
              Text(sound.emoji, style: const TextStyle(fontSize: 26)),
              _KeywordText(word: sound.keyword, grapheme: sound.grapheme),
              if (showMarathi && sound.marathiHint.isNotEmpty) MarathiText('(${sound.marathiHint})', size: 13),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Shows the keyword with the target letters highlighted.
class _KeywordText extends StatelessWidget {
  final String word, grapheme;
  const _KeywordText({required this.word, required this.grapheme});
  @override
  Widget build(BuildContext context) {
    final g = grapheme.split('_').first;
    final i = word.indexOf(g);
    if (i < 0 || g.isEmpty) return Text(word, style: AppText.small.copyWith(color: AppColors.text));
    return Text.rich(TextSpan(style: AppText.small.copyWith(color: AppColors.text, fontSize: 15), children: [
      TextSpan(text: word.substring(0, i)),
      TextSpan(text: g, style: const TextStyle(color: AppColors.pink, fontWeight: FontWeight.w800)),
      TextSpan(text: word.substring(i + g.length)),
    ]));
  }
}

class PhonicsActivities {
  final PhonicsLevel l;
  final Random r;
  PhonicsActivities(this.l, this.r);

  List<PhonicsWord> get words => (List.of(l.words)..shuffle(r)).take(8).toList();

  List<QuizItem> firstSound() {
    final starts = l.words.map((w) => w.segments.first).toSet().toList();
    const extra = ['s', 'm', 't', 'p', 'b', 'd', 'f', 'g', 'h', 'r', 'l', 'n'];
    return words.map((w) {
      final opts = <String>{w.segments.first};
      final pool = [...starts, ...extra]..shuffle(r);
      for (final p in pool) {
        if (opts.length >= 3) break;
        opts.add(p);
      }
      final list = opts.toList()..shuffle(r);
      return QuizItem(id: 'first:${w.word}', prompt: 'Which sound does "${w.word}" start with?', promptEmoji: w.emoji, promptWord: w.word, speak: w.word,
          options: list.map((o) => QuizOption(o)).toList(), answer: list.indexOf(w.segments.first));
    }).toList();
  }

  List<QuizItem> missingSound() {
    final allSegs = l.words.expand((w) => w.segments).toSet().toList();
    return words.where((w) => w.segments.length >= 2).map((w) {
      final i = r.nextInt(w.segments.length);
      final ans = w.segments[i];
      final opts = <String>{ans};
      final pool = List.of(allSegs)..shuffle(r);
      for (final p in pool) {
        if (opts.length >= 3) break;
        opts.add(p);
      }
      final list = opts.toList()..shuffle(r);
      final masked = w.segments.asMap().entries.map((e) => e.key == i ? '_' : e.value.replaceAll('_', '')).join(' ');
      return QuizItem(id: 'missing:${w.word}', prompt: masked, promptEmoji: w.emoji, promptWord: w.word, speak: w.word,
          options: list.map((o) => QuizOption(o.replaceAll('_', '…'))).toList(), answer: list.indexOf(ans));
    }).toList();
  }

  List<ArrangeItem> buildWord() => words
      .map((w) => ArrangeItem(id: 'build:${w.word}', tokens: w.segments.map((s) => s.replaceAll('_', '')).toList(), emoji: w.emoji, speak: w.word))
      .where((a) => a.answer == a.answer.toLowerCase())
      .toList();

  List<QuizItem> rhymes() {
    final fams = l.families.isNotEmpty ? l.families : _familiesFromWords();
    if (fams.length < 2) return const [];
    final items = <QuizItem>[];
    for (final f in fams) {
      if (f.length < 2) continue;
      final others = fams.where((x) => x != f).expand((x) => x).toList()..shuffle(r);
      final target = f[0], ans = f[1 + r.nextInt(f.length - 1)];
      final opts = [ans, others[0], others[1]]..shuffle(r);
      items.add(QuizItem(id: 'rhyme:$target', prompt: 'Which word rhymes with "$target"?', speak: 'Which word rhymes with $target?',
          options: opts.map((o) => QuizOption(o)).toList(), answer: opts.indexOf(ans)));
    }
    return items;
  }

  List<List<String>> _familiesFromWords() {
    final m = <String, List<String>>{};
    for (final w in l.words) {
      if (w.word.length < 3) continue;
      m.putIfAbsent(w.word.substring(w.word.length - 2), () => []).add(w.word);
    }
    return m.values.where((v) => v.length >= 2).toList();
  }

  List<SpeakItem> say() => words.take(6).map((w) => SpeakItem(id: 'say:${w.word}', prompt: 'Listen and say:', target: w.word, emoji: w.emoji)).toList();
}

/// Animated blending: sounds appear one by one, slide together and become the word.
class BlendingLesson extends ConsumerStatefulWidget {
  final List<PhonicsWord> words;
  final int level;
  const BlendingLesson({super.key, required this.words, required this.level});
  @override
  ConsumerState<BlendingLesson> createState() => _BlendingLessonState();
}

class _BlendingLessonState extends ConsumerState<BlendingLesson> with SingleTickerProviderStateMixin {
  int _i = 0;
  int _lit = -1;
  bool _joined = false, _busy = false;
  late final List<PhonicsWord> _words = (List.of(widget.words)..shuffle()).take(8).toList();

  PhonicsWord get _w => _words[_i];

  Future<void> _play() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _joined = false;
      _lit = -1;
    });
    final audio = ref.read(audioProvider);
    for (var k = 0; k < _w.segments.length; k++) {
      if (!mounted) return;
      setState(() => _lit = k);
      final seg = _w.segments[k];
      await audio.playPhoneme('seg_$seg');
      await Future<void>.delayed(const Duration(milliseconds: 750));
    }
    if (!mounted) return;
    setState(() => _joined = true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await ref.read(ttsProvider).speak(_w.word, slow: true);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _next() async {
    final rec = ref.read(recorderProvider);
    await rec.record(module: Modules.phonics, itemId: 'blend:${_w.word}', correct: true, starKey: rec.dailyKey(Modules.phonics, 'blend:${_w.word}'), sound: false);
    if (_i + 1 >= _words.length) {
      final badges = await rec.completeLesson(module: Modules.phonics, itemId: 'level:${widget.level}:blend', score: 1, seconds: _words.length * 20);
      if (mounted) await showCelebration(context, title: 'Super blending!', stars: 3, badges: badges);
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _i++;
      _joined = false;
      _lit = -1;
    });
    _play();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  @override
  Widget build(BuildContext context) {
    final w = _w;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Text('Word ${_i + 1} of ${_words.length}', style: AppText.small),
        const Spacer(),
        Semantics(
          label: _joined ? 'The sounds make ${w.word}' : 'Sounds: ${w.segments.join(', ')}',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var k = 0; k < w.segments.length; k++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeInOut,
                  margin: EdgeInsets.symmetric(horizontal: _joined ? 0 : 10),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: _joined ? AppColors.mint : (k == _lit ? AppColors.yellow : Colors.white),
                    borderRadius: BorderRadius.circular(_joined ? 6 : 18),
                    boxShadow: [if (k == _lit && !_joined) BoxShadow(color: AppColors.gold.withValues(alpha: .5), blurRadius: 16)],
                  ),
                  child: AnimatedScale(
                    scale: k == _lit && !_joined ? 1.2 : 1,
                    duration: const Duration(milliseconds: 250),
                    child: Text(w.segments[k].replaceAll('_', ''), style: AppText.title.copyWith(fontSize: 44, color: AppColors.purple)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AnimatedOpacity(
          opacity: _joined ? 1 : 0,
          duration: const Duration(milliseconds: 400),
          child: Column(children: [
            WordPicture(emoji: w.emoji, word: w.word, size: 140),
            const SizedBox(height: 8),
            Text(w.word, style: AppText.title.copyWith(fontSize: 40)),
          ]),
        ),
        const Spacer(),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : _play, icon: const Icon(Icons.replay_rounded), label: const Text('Again'))),
          const SizedBox(width: 12),
          Expanded(child: FilledButton(onPressed: _busy ? null : _next, child: Text(_i + 1 >= _words.length ? 'Finish' : 'Next word'))),
        ]),
      ]),
    );
  }
}
