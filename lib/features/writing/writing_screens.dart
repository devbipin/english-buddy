import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/content_models.dart';
import '../../core/providers.dart';
import '../../core/repositories/progress_repository.dart';
import '../../core/services/learning_recorder.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/text_match.dart';
import '../../core/utils/tracing.dart';
import '../../shared/widgets/arrange_runner.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/quiz_runner.dart';
import 'tracing_canvas.dart';

const writingActivities = [
  ('trace/upper', '🔠', 'Capital letter tracing'),
  ('trace/lower', '🔡', 'Small letter tracing'),
  ('trace/words', '✏️', 'Word tracing'),
  ('free', '🖍️', 'Free writing'),
  ('spelling', '🐝', 'Spelling practice'),
  ('dictation', '👂', 'Dictation'),
  ('blanks', '🧩', 'Fill in the blanks'),
  ('rearrange', '🔀', 'Rearrange words'),
  ('picture', '🖼️', 'Picture sentence'),
  ('paragraph', '📝', 'Short paragraph'),
];

class WritingHomeScreen extends StatelessWidget {
  const WritingHomeScreen({super.key});
  @override
  Widget build(BuildContext context) => ModuleScaffold(
        title: 'Writing',
        body: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 200, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.05),
          itemCount: writingActivities.length,
          itemBuilder: (_, i) {
            final a = writingActivities[i];
            return ModuleCard(emoji: a.$2, title: a.$3, color: AppColors.pastel(i), onTap: () => context.push('/learn/writing/${a.$1}'));
          },
        ),
      );
}

/// Letter or word tracing with guided stroke order, tolerant evaluation and visual feedback.
class TracingScreen extends ConsumerStatefulWidget {
  final String mode; // upper, lower, words
  const TracingScreen({super.key, required this.mode});
  @override
  ConsumerState<TracingScreen> createState() => _TracingScreenState();
}

class _TracingScreenState extends ConsumerState<TracingScreen> {
  late final List<String> _items = _makeItems();
  int _i = 0;
  final _c = TracingController();
  TraceResult? _res;
  int _hint = -1;
  final _start = DateTime.now();

  List<String> _makeItems() {
    if (widget.mode == 'upper') return List.generate(26, (i) => String.fromCharCode(65 + i));
    if (widget.mode == 'lower') return List.generate(26, (i) => String.fromCharCode(97 + i));
    final c = ref.read(contentProvider);
    final words = c.words.where((w) => RegExp(r'^[a-z]{3,4}$').hasMatch(w.word) && w.emoji.isNotEmpty).toList()..shuffle(Random());
    return words.take(10).map((w) => w.word).toList();
  }

  String get _text => _items[_i];

  @override
  void initState() {
    super.initState();
    ref.read(recorderProvider).rememberLesson('/learn/writing/trace/${widget.mode}', 'Tracing');
    WidgetsBinding.instance.addPostFrameCallback((_) => _say());
  }

  void _say() => ref.read(ttsProvider).speak(widget.mode == 'words' ? 'Trace the word $_text' : 'Trace the letter $_text');

  Future<void> _submit() async {
    if (_c.strokes.isEmpty) {
      setState(() => _res = const TraceResult(0, 0, []));
      return;
    }
    final r = evaluateTrace(_text, _c);
    _c.showMissed(r.passed ? const [] : r.missedPoints);
    setState(() => _res = r);
    final rec = ref.read(recorderProvider);
    await rec.record(
      module: Modules.writing,
      itemId: 'trace:$_text',
      correct: r.passed,
      score: r.coverage,
      seconds: 20,
      starKey: r.passed ? rec.dailyKey(Modules.writing, 'trace:$_text') : null,
      stars: max(1, r.stars),
    );
    ref.read(ttsProvider).speak(r.passed ? 'Beautiful writing!' : 'Good try! Follow the dotted line. The orange dots show where to go.');
  }

  void _next(int d) {
    setState(() {
      _i = (_i + d).clamp(0, _items.length - 1);
      _res = null;
      _hint = -1;
      _c.clear();
    });
    _say();
  }

  @override
  Widget build(BuildContext context) {
    final nStrokes = _text.split('').fold<int>(0, (a, ch) => a + LetterTemplates.of(ch).length);
    return ModuleScaffold(
      title: widget.mode == 'words' ? 'Word tracing' : 'Letter tracing',
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            IconButton.filledTonal(tooltip: 'Previous', onPressed: _i == 0 ? null : () => _next(-1), icon: const Icon(Icons.arrow_back_rounded)),
            Expanded(child: Text(_text, style: AppText.title.copyWith(fontSize: 34), textAlign: TextAlign.center)),
            SpeakButton(text: _text),
            IconButton.filledTonal(tooltip: 'Next', onPressed: _i >= _items.length - 1 ? null : () => _next(1), icon: const Icon(Icons.arrow_forward_rounded)),
          ]),
          const SizedBox(height: 8),
          Expanded(child: TracingCanvas(text: _text, controller: _c)),
          const SizedBox(height: 8),
          if (_res != null)
            FeedbackBanner(
              _res!.passed ? FeedbackKind.correct : FeedbackKind.tryAgain,
              _res!.passed
                  ? '${'⭐' * _res!.stars} Beautiful writing! You covered ${(_res!.coverage * 100).round()}% of the letter shape.'
                  : (_c.strokes.isEmpty ? 'Use your finger to trace the dotted letter.' : 'Good try! Start at the green dot and follow the dots. The orange dots show the parts to trace.'),
            ),
          const SizedBox(height: 8),
          _CanvasToolbar(
            controller: _c,
            onHint: () {
              setState(() => _hint = (_hint + 1) % max(1, nStrokes));
              _c.showHint(_hint);
            },
            onSubmit: _submit,
            next: _res?.passed == true && _i < _items.length - 1 ? () => _next(1) : null,
            finish: _res?.passed == true && _i == _items.length - 1
                ? () async {
                    final badges = await ref.read(recorderProvider).completeLesson(module: Modules.writing, itemId: 'tracing:${widget.mode}', score: 1, seconds: DateTime.now().difference(_start).inSeconds);
                    if (context.mounted) await showCelebration(context, title: 'Writing Wizard!', stars: 3, badges: badges);
                  }
                : null,
          ),
        ]),
      ),
    );
  }
}

class _CanvasToolbar extends StatelessWidget {
  final TracingController controller;
  final VoidCallback? onHint, onSubmit, next, finish;
  const _CanvasToolbar({required this.controller, this.onHint, this.onSubmit, this.next, this.finish});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (_, _) => Column(children: [
          Wrap(alignment: WrapAlignment.center, spacing: 6, children: [
            IconButton.filledTonal(
              tooltip: 'Pencil',
              isSelected: controller.tool == PenTool.pencil,
              onPressed: () => controller.setTool(PenTool.pencil),
              icon: const Icon(Icons.edit_rounded),
            ),
            IconButton.filledTonal(
              tooltip: 'Eraser',
              isSelected: controller.tool == PenTool.eraser,
              onPressed: () => controller.setTool(PenTool.eraser),
              icon: const Icon(Icons.auto_fix_normal_rounded),
            ),
            IconButton.filledTonal(tooltip: 'Undo', onPressed: controller.undo, icon: const Icon(Icons.undo_rounded)),
            IconButton.filledTonal(tooltip: 'Clear', onPressed: controller.clear, icon: const Icon(Icons.delete_sweep_rounded)),
            if (onHint != null) IconButton.filledTonal(tooltip: 'Show hint', onPressed: onHint, icon: const Icon(Icons.lightbulb_rounded)),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            if (onSubmit != null) Expanded(child: FilledButton(onPressed: onSubmit, child: const Text('Check'))),
            if (next != null) ...[const SizedBox(width: 10), Expanded(child: FilledButton.tonal(onPressed: next, child: const Text('Next')))],
            if (finish != null) ...[const SizedBox(width: 10), Expanded(child: FilledButton.tonal(onPressed: finish, child: const Text('Finish')))],
          ]),
        ]),
      );
}

/// Free writing on lined paper. No handwriting recognition: the child shows it to a parent or self-checks.
class FreeWritingScreen extends ConsumerStatefulWidget {
  const FreeWritingScreen({super.key});
  @override
  ConsumerState<FreeWritingScreen> createState() => _FreeWritingScreenState();
}

class _FreeWritingScreenState extends ConsumerState<FreeWritingScreen> {
  final _c = TracingController();
  late VocabWord _w = _pick();
  VocabWord _pick() {
    final ws = ref.read(contentProvider).words.where((w) => RegExp(r'^[a-z]{3,6}$').hasMatch(w.word) && w.emoji.isNotEmpty).toList();
    return ws[Random().nextInt(ws.length)];
  }

  @override
  Widget build(BuildContext context) => ModuleScaffold(
        title: 'Free writing',
        body: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Row(children: [
              WordPicture.word(_w, size: 70),
              const SizedBox(width: 10),
              Expanded(child: Text('Write the word for this picture. Look: "${_w.word}"', style: AppText.body)),
              SpeakButton(text: _w.word),
            ]),
            const SizedBox(height: 8),
            Expanded(child: TracingCanvas(text: ' ' * _w.word.length, controller: _c, showGuide: false)),
            const SizedBox(height: 8),
            const Text('Buddy cannot read handwriting yet. Compare with the word above, or show it to a parent!', style: AppText.small, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            _CanvasToolbar(
              controller: _c,
              onSubmit: () async {
                if (_c.strokes.isEmpty) return;
                final rec = ref.read(recorderProvider);
                await rec.record(module: Modules.writing, itemId: 'free:${_w.id}', correct: true, score: 1, seconds: 30, starKey: rec.dailyKey(Modules.writing, 'free:${_w.id}'));
                if (context.mounted) {
                  await showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Check your writing'),
                      content: Text('Does your writing match "${_w.word}"? Every letter counts. Great effort!', style: AppText.body),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Try again')),
                        FilledButton(
                            onPressed: () {
                              Navigator.pop(context);
                              setState(() {
                                _w = _pick();
                                _c.clear();
                              });
                            },
                            child: const Text('Next word')),
                      ],
                    ),
                  );
                }
              },
            ),
          ]),
        ),
      );
}

/// Typed writing exercises: spelling, dictation, picture sentence and short paragraph.
class TypedWritingScreen extends ConsumerStatefulWidget {
  final String type; // spelling, dictation, picture, paragraph
  const TypedWritingScreen({super.key, required this.type});
  @override
  ConsumerState<TypedWritingScreen> createState() => _TypedWritingScreenState();
}

class _TypedWritingScreenState extends ConsumerState<TypedWritingScreen> {
  final _r = Random();
  late List<VocabWord> _words = _pickWords();
  int _i = 0, _hints = 0, _attempts = 0, _correct = 0;
  final _text = TextEditingController();
  String? _msg;
  FeedbackKind _kind = FeedbackKind.info;
  bool _done = false;
  final _start = DateTime.now();

  List<VocabWord> _pickWords() {
    final c = ref.read(contentProvider);
    final d = ref.read(settingsProvider).difficulty;
    final ws = c.words.where((w) => w.emoji.isNotEmpty && RegExp(r'^[a-z]+$').hasMatch(w.word) && w.word.length <= 3 + d * 2).toList()..shuffle(_r);
    return ws.take(widget.type == 'paragraph' ? 1 : 6).toList();
  }

  VocabWord get _w => _words[_i];

  static const paragraphTopics = [
    ('My family', '👨‍👩‍👧', ['My family has ...', 'My mother ...', 'I love ...']),
    ('My school', '🏫', ['My school is ...', 'My teacher ...', 'I like ...']),
    ('My favourite animal', '🐘', ['My favourite animal is ...', 'It is ...', 'It eats ...']),
    ('A rainy day', '🌧️', ['On a rainy day ...', 'I wear ...', 'I like to ...']),
  ];
  late final _topic = paragraphTopics[_r.nextInt(paragraphTopics.length)];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speak());
  }

  void _speak() {
    final tts = ref.read(ttsProvider);
    switch (widget.type) {
      case 'spelling':
        tts.speak('Spell the word: ${_w.word}');
      case 'dictation':
        tts.speak('Listen and write: ${_w.sentence}', slow: true);
      case 'picture':
        tts.speak('Write a sentence about the picture.');
      default:
        tts.speak('Write three sentences about ${_topic.$1}.');
    }
  }

  Future<void> _check() async {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    _attempts++;
    bool ok;
    String msg;
    switch (widget.type) {
      case 'spelling':
        ok = t.toLowerCase() == _w.word;
        msg = ok ? 'Perfect spelling!' : 'Almost! Check each letter. ${_attempts >= 2 ? 'It is spelled: ${_w.word.split('').join(' - ')}' : ''}';
      case 'dictation':
        final res = ReadingAligner.assess(_w.sentence, t);
        final wrong = res.words.where((x) => x.status != WordStatus.correct).map((x) => x.word).toList();
        ok = res.accuracy >= 0.99 || (res.accuracy >= 0.85 && _attempts >= 2);
        msg = res.accuracy >= 0.99
            ? 'Excellent! Every word is right.'
            : 'You wrote ${res.correct} of ${res.words.length} words correctly. ${wrong.isEmpty ? '' : 'Check: ${wrong.join(', ')}.'} The sentence is: "${_w.sentence}"';
        if (!RegExp(r'^[A-Z]').hasMatch(t)) msg += ' Remember the capital letter at the start.';
      case 'picture':
        final hasWord = TextMatch.containsPhrase(t, _w.word);
        final cap = RegExp(r'^[A-Z]').hasMatch(t);
        final stop = RegExp(r'[.!?]$').hasMatch(t);
        final words = TextMatch.tokens(t).length;
        ok = hasWord && words >= 3;
        msg = [
          if (hasWord) '✅ You used the word "${_w.word}".' else '➕ Use the word "${_w.word}".',
          if (words >= 3) '✅ Nice long sentence.' else '➕ Write at least 3 words.',
          if (cap) '✅ Capital letter at the start.' else '➕ Start with a capital letter.',
          if (stop) '✅ Full stop at the end.' else '➕ End with a full stop.',
          'Example: ${_w.sentence}',
        ].join('\n');
      default:
        final sents = t.split(RegExp(r'[.!?]+')).where((s) => s.trim().split(' ').length >= 2).length;
        final cap = RegExp(r'^[A-Z]').hasMatch(t);
        ok = sents >= 2;
        msg = [
          if (sents >= 3) '✅ You wrote $sents sentences. Wonderful!' else if (sents >= 2) '✅ $sents sentences. Can you add one more?' else '➕ Write 2 or 3 sentences.',
          if (cap) '✅ Capital letter at the start.' else '➕ Start with a capital letter.',
          if (RegExp(r'[.!?]\s*$').hasMatch(t)) '✅ Full stop at the end.' else '➕ End with a full stop.',
          if (RegExp(r'\bi\b').hasMatch(t)) '➕ Write "I" as a capital letter.',
        ].join('\n');
    }
    if (ok && _attempts == 1) _correct++;
    setState(() {
      _kind = ok ? FeedbackKind.correct : FeedbackKind.almost;
      _msg = msg;
      if (ok || _attempts >= 3) _done = true;
    });
    if (ok || _attempts == 1) {
      final rec = ref.read(recorderProvider);
      await rec.record(
        module: Modules.writing,
        itemId: '${widget.type}:${_w.id}',
        correct: ok && _attempts == 1,
        wordId: widget.type == 'spelling' ? _w.id : null,
        prompt: widget.type == 'spelling' ? 'Spell ${_w.word}' : (widget.type == 'dictation' ? 'Dictation: ${_w.sentence}' : 'Writing: ${widget.type}'),
        given: t,
        expected: widget.type == 'spelling' ? _w.word : _w.sentence,
        starKey: ok ? rec.dailyKey(Modules.writing, '${widget.type}:${_w.id}') : null,
      );
    }
  }

  Future<void> _next() async {
    if (_i + 1 >= _words.length) {
      final badges = await ref.read(recorderProvider).completeLesson(
          module: Modules.writing, itemId: 'typed:${widget.type}', score: max(0.6, _correct / _words.length), seconds: DateTime.now().difference(_start).inSeconds);
      if (mounted) await showCelebration(context, title: 'Writing Wizard!', message: 'Great writing practice!', stars: 3, badges: badges);
      if (mounted) {
        setState(() {
          _words = _pickWords();
          _i = 0;
          _reset();
        });
      }
      return;
    }
    setState(() {
      _i++;
      _reset();
    });
    _speak();
  }

  void _reset() {
    _text.clear();
    _hints = 0;
    _attempts = 0;
    _msg = null;
    _done = false;
  }

  @override
  Widget build(BuildContext context) {
    final title = writingActivities.firstWhere((a) => a.$1 == widget.type).$3;
    final mr = ref.watch(settingsProvider).marathiEnabled;
    final w = _w;
    return ModuleScaffold(
      title: title,
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.type != 'paragraph') Text('${_i + 1} of ${_words.length}', style: AppText.small, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        if (widget.type == 'spelling') ...[
          Center(child: WordPicture.word(w, size: 130)),
          if (mr) MarathiText(w.marathi),
          Center(child: SpeakButton(text: w.word, label: 'Hear the word')),
          if (_hints > 0)
            Text(w.word.split('').asMap().entries.map((e) => e.key < _hints ? e.value : '_').join(' '), style: AppText.title, textAlign: TextAlign.center),
        ],
        if (widget.type == 'dictation') ...[
          const Text('Listen carefully and write the sentence.', style: AppText.heading, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: [SpeakButton(text: w.sentence, label: 'Listen'), SpeakButton(text: w.sentence, slow: true, label: 'Slowly')]),
          if (_hints > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Hint: it starts with "${w.sentence.split(' ').take(_hints + 1).join(' ')}…"', style: AppText.body, textAlign: TextAlign.center)),
        ],
        if (widget.type == 'picture') ...[
          Center(child: WordPicture.word(w, size: 130)),
          Text('Write a sentence about the ${w.word}.', style: AppText.heading, textAlign: TextAlign.center),
          if (_hints > 0) Text('Idea: "This is ${w.word.startsWith(RegExp('[aeiou]')) ? 'an' : 'a'} ${w.word}." or "${w.sentence}"', style: AppText.body, textAlign: TextAlign.center),
        ],
        if (widget.type == 'paragraph') ...[
          Text('${_topic.$2}  ${_topic.$1}', style: AppText.title, textAlign: TextAlign.center),
          const Text('Write 2 or 3 sentences.', style: AppText.body, textAlign: TextAlign.center),
          if (_hints > 0) ...[const SizedBox(height: 6), for (final s in _topic.$3) Text('• $s', style: AppText.body)],
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _text,
          enabled: !_done,
          autocorrect: false,
          enableSuggestions: false,
          maxLines: widget.type == 'paragraph' ? 6 : (widget.type == 'spelling' ? 1 : 3),
          textCapitalization: widget.type == 'spelling' ? TextCapitalization.none : TextCapitalization.sentences,
          style: AppText.heading.copyWith(fontSize: 22),
          decoration: InputDecoration(hintText: widget.type == 'spelling' ? 'Type the word' : 'Write here'),
        ),
        const SizedBox(height: 10),
        if (_msg != null) FeedbackBanner(_kind, _msg!),
        const SizedBox(height: 10),
        if (!_done)
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: () => setState(() => _hints++), icon: const Icon(Icons.lightbulb_rounded), label: const Text('Hint'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(onPressed: _check, child: const Text('Submit'))),
          ])
        else
          FilledButton(onPressed: _next, child: Text(_i + 1 >= _words.length ? 'Finish' : 'Next')),
      ]),
    );
  }
}

class FillBlanksScreen extends ConsumerWidget {
  const FillBlanksScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(contentProvider);
    final r = Random();
    final ws = c.words.where((w) => w.isSingleWord && w.sentence.toLowerCase().contains(w.word.toLowerCase()) && w.emoji.isNotEmpty).toList()..shuffle(r);
    final items = <QuizItem>[];
    for (final w in ws.take(8)) {
      final others = (c.wordsIn(w.category).where((x) => x.id != w.id && x.isSingleWord).toList()..shuffle(r)).take(2).map((x) => x.word).toList();
      if (others.length < 2) continue;
      final opts = [w.word, ...others]..shuffle(r);
      items.add(QuizItem(
        id: 'blank:${w.id}',
        prompt: w.sentence.replaceFirst(RegExp(RegExp.escape(w.word), caseSensitive: false), '____'),
        promptEmoji: w.emoji,
        promptWord: w.word,
        options: opts.map((o) => QuizOption(o)).toList(),
        answer: opts.indexOf(w.word),
        wordId: w.id,
        marathiHint: w.marathiSentence,
      ));
    }
    return ModuleScaffold(title: 'Fill in the blanks', body: QuizRunner(module: Modules.writing, lessonId: 'blanks', title: 'Blanks', items: items));
  }
}

class RearrangeWordsScreen extends ConsumerWidget {
  const RearrangeWordsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(contentProvider);
    final ws = (c.words.where((w) => w.sentence.split(' ').length <= 6 && w.emoji.isNotEmpty).toList()..shuffle()).take(6);
    return ModuleScaffold(
      title: 'Rearrange words',
      body: ArrangeRunner(
        module: Modules.writing,
        lessonId: 'rearrange_words',
        instruction: 'Put the words in the right order',
        items: [for (final w in ws) ArrangeItem(id: 'sentence:${w.id}', tokens: w.sentence.split(' '), joiner: ' ', emoji: w.emoji, marathi: w.marathiSentence)],
      ),
    );
  }
}
