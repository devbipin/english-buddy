import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/content_models.dart';
import '../../core/providers.dart';
import '../../core/services/tts_service.dart';
import '../../core/repositories/progress_repository.dart';
import '../../core/services/learning_recorder.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/text_match.dart';
import '../../shared/widgets/buddy_owl.dart';
import '../../shared/widgets/common.dart';

final _readDoneProvider = FutureProvider<Set<String>>((ref) {
  ref.watch(progressTickProvider);
  return ref.watch(progressRepoProvider).completedItems(Modules.reading);
});

const readingLevels = {
  1: 'Simple words',
  2: 'Short sentences',
  3: 'Three to five sentences',
  4: 'Short paragraphs',
  5: 'Illustrated stories',
};

class ReadingHomeScreen extends ConsumerWidget {
  const ReadingHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stories = ref.watch(contentProvider).stories;
    final done = ref.watch(_readDoneProvider).value ?? const {};
    return DefaultTabController(
      length: 5,
      child: ModuleScaffold(
        title: 'Reading',
        body: Column(children: [
          TabBar(
            isScrollable: true,
            labelStyle: AppText.body,
            tabs: [for (final e in readingLevels.entries) Tab(text: 'Level ${e.key}')],
          ),
          Expanded(
            child: TabBarView(children: [
              for (final e in readingLevels.entries)
                ListView(padding: const EdgeInsets.all(16), children: [
                  Text(e.value, style: AppText.small),
                  const SizedBox(height: 8),
                  for (final s in stories.where((s) => s.level == e.key))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PastelCard(
                        color: AppColors.pastel(s.id.hashCode.abs()),
                        onTap: () => context.push('/learn/reading/${s.id}'),
                        semanticLabel: '${s.title}${done.contains('story:${s.id}') ? ', read' : ''}',
                        child: Row(children: [
                          Text(s.scene, style: const TextStyle(fontSize: 30)),
                          const SizedBox(width: 12),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.title, style: AppText.heading), Text(s.topic, style: AppText.small)])),
                          if (done.contains('story:${s.id}')) const Text('✅', style: TextStyle(fontSize: 22)),
                        ]),
                      ),
                    ),
                ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class StoryScreen extends ConsumerStatefulWidget {
  final String storyId;
  const StoryScreen({super.key, required this.storyId});
  @override
  ConsumerState<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends ConsumerState<StoryScreen> {
  late final Story story = ref.read(contentProvider).stories.firstWhere((s) => s.id == widget.storyId);
  late final List<(int, int, String)> _words = RegExp(r"[A-Za-z0-9'’]+|[^A-Za-z0-9'’]+")
      .allMatches(story.text)
      .map((m) => (m.start, m.end, m.group(0)!))
      .toList();
  double _rate = 0.42;
  bool _reading = false;
  int _sentence = -1;
  ReadingResult? _result;
  String? _readMsg;
  final _answers = <int, bool>{};
  final _start = DateTime.now();
  int _offset = 0; // char offset of the text currently being spoken (for highlighting)

  late final TtsService _ttsSvc;

  @override
  void initState() {
    super.initState();
    _ttsSvc = ref.read(ttsProvider);
    _rate = ref.read(settingsProvider).speechRate;
    ref.read(recorderProvider).rememberLesson('/learn/reading/${story.id}', 'Story: ${story.title}');
  }

  @override
  void dispose() {
    _ttsSvc.stop();
    super.dispose();
  }

  Future<void> _readAloud() async {
    final tts = ref.read(ttsProvider);
    if (_reading) {
      await tts.stop();
      setState(() => _reading = false);
      return;
    }
    tts.rate = _rate;
    setState(() {
      _reading = true;
      _offset = 0;
    });
    await tts.speak(story.text);
    tts.rate = ref.read(settingsProvider).speechRate;
    if (mounted) setState(() => _reading = false);
  }

  Future<void> _tapWord(String raw) async {
    final w = raw.replaceAll(RegExp(r"[^A-Za-z']"), '');
    if (w.isEmpty) return;
    ref.read(ttsProvider).speak(w, slow: true);
    final v = ref.read(contentProvider).lookup(w);
    final mr = ref.read(settingsProvider).marathiEnabled;
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: AppColors.text,
      content: Row(children: [
        if (v != null && v.emoji.isNotEmpty) Text(v.emoji, style: const TextStyle(fontSize: 26)),
        const SizedBox(width: 8),
        Expanded(
          child: v != null && mr
              ? Text.rich(TextSpan(children: [
                  TextSpan(text: '$w = ', style: const TextStyle(fontSize: 18, color: Colors.white)),
                  TextSpan(text: v.marathi, style: AppText.marathi.copyWith(color: Colors.white)),
                ]))
              : Text(v == null && mr ? '$w — this word is not in Buddy\'s word list yet.' : w, style: const TextStyle(fontSize: 18, color: Colors.white)),
        ),
      ]),
    ));
  }

  Future<void> _readWithBuddy() async {
    final sents = story.sentences;
    final tts = ref.read(ttsProvider);
    for (var i = 0; i < sents.length; i++) {
      if (!mounted) return;
      setState(() {
        _sentence = i;
        _offset = story.text.indexOf(sents[i]);
      });
      await tts.speak(sents[i], slow: true);
      if (!mounted) return;
      final ok = await _listenAndCheck(sents[i], prompt: 'Now you read: "${sents[i]}"');
      if (ok == null) break;
    }
    if (mounted) setState(() => _sentence = -1);
  }

  /// Returns null if the mic is not usable.
  Future<bool?> _listenAndCheck(String expected, {required String prompt}) async {
    final s = ref.read(settingsProvider);
    final speech = ref.read(speechProvider);
    final st = s.micEnabled ? await speech.prepare() : MicState.disabledByParent;
    if (st != MicState.ready) {
      setState(() => _readMsg = micStateMessage(st));
      return null;
    }
    setState(() => _readMsg = prompt);
    await ref.read(ttsProvider).stop();
    final r = await speech.listenOnce(max: Duration(seconds: 4 + expected.split(' ').length));
    if (!mounted || r == null) return null;
    if (r.isEmpty) {
      setState(() => _readMsg = 'I could not hear you. That is okay — let us keep going!');
      return false;
    }
    final res = ReadingAligner.assess(expected, r.text);
    setState(() => _readMsg = res.accuracy >= 0.8 ? 'Great reading! 🎉' : 'Good try! Words in orange need a little more practice.');
    return res.accuracy >= 0.8;
  }

  Future<void> _readIndependently() async {
    final s = ref.read(settingsProvider);
    final speech = ref.read(speechProvider);
    final st = s.micEnabled ? await speech.prepare() : MicState.disabledByParent;
    if (st != MicState.ready) {
      setState(() => _readMsg = micStateMessage(st));
      return;
    }
    await ref.read(ttsProvider).stop();
    setState(() {
      _readMsg = 'Read the whole story aloud. I am listening…';
      _result = null;
    });
    final r = await speech.listenOnce(max: Duration(seconds: (story.text.split(' ').length * 0.9).round().clamp(8, 60)));
    if (!mounted || r == null) return;
    if (r.isEmpty) {
      setState(() => _readMsg = 'I could not hear you clearly. Please try again in a quiet place.');
      return;
    }
    final res = ReadingAligner.assess(story.text, r.text);
    setState(() {
      _result = res;
      _readMsg = 'I recognised ${res.correct} of ${res.words.length} words (${(res.accuracy * 100).round()}%). '
          '${res.accuracy >= 0.8 ? 'Wonderful reading!' : 'Words in orange need more practice. You are improving!'}';
    });
    final rec = ref.read(recorderProvider);
    await rec.record(module: Modules.reading, itemId: 'aloud:${story.id}', correct: res.accuracy >= 0.8, score: res.accuracy,
        starKey: res.accuracy >= 0.8 ? rec.dailyKey(Modules.reading, 'aloud:${story.id}') : null);
  }

  Future<void> _answer(int qi, String text) async {
    final q = story.questions[qi];
    final ok = TextMatch.matchesAny(text, q.answers);
    final rec = ref.read(recorderProvider);
    await rec.record(module: Modules.reading, itemId: 'q:${story.id}:$qi', correct: ok,
        prompt: q.question, given: text, expected: q.answers.first, starKey: ok ? rec.dailyKey(Modules.reading, 'q:${story.id}:$qi') : null);
    setState(() => _answers[qi] = ok);
    ref.read(ttsProvider).speak(ok ? 'Correct! Well done!' : 'Good try! The answer is ${q.answers.first}.');
    if (_answers.length == story.questions.length) {
      final score = _answers.values.where((v) => v).length / story.questions.length;
      final badges = await rec.completeLesson(module: Modules.reading, itemId: 'story:${story.id}', score: score < 0.6 ? 0.6 : score,
          seconds: DateTime.now().difference(_start).inSeconds);
      if (mounted) {
        await showCelebration(context, title: 'Reading Hero!', message: story.moral.isEmpty ? 'You finished "${story.title}".' : 'Lesson: ${story.moral}', stars: 3, badges: badges);
      }
    }
  }

  TextStyle _wordStyle(int start, int end, (int, int)? prog) {
    var style = AppText.body.copyWith(fontSize: 22 + (5 - story.level) * 1.5, height: 1.6);
    if (_result != null) {
      final idx = _words.where((w) => RegExp(r"[A-Za-z0-9]").hasMatch(w.$3)).toList().indexWhere((w) => w.$1 == start);
      if (idx >= 0 && idx < _result!.words.length) {
        final st = _result!.words[idx].status;
        style = style.copyWith(color: st == WordStatus.correct ? AppColors.green : AppColors.orange);
      }
    }
    if (prog != null) {
      final ps = prog.$1 + _offset;
      if (ps >= start && ps < end) style = style.copyWith(backgroundColor: AppColors.yellow, fontWeight: FontWeight.w800);
    }
    if (_sentence >= 0) {
      final sent = story.sentences[_sentence];
      final so = story.text.indexOf(sent);
      if (start >= so && end <= so + sent.length) style = style.copyWith(decoration: TextDecoration.underline, decorationColor: AppColors.purple);
    }
    return style;
  }

  @override
  Widget build(BuildContext context) {
    final tts = ref.watch(ttsProvider);
    final s = ref.watch(settingsProvider);
    final c = ref.watch(contentProvider);
    return ModuleScaffold(
      title: story.title,
      body: ListView(padding: const EdgeInsets.all(16), children: [
        PastelCard(
          color: AppColors.sky,
          child: Column(children: [
            Semantics(label: 'Story picture', child: Text(story.scene, style: const TextStyle(fontSize: 64), textAlign: TextAlign.center)),
            const SizedBox(height: 8),
            ValueListenableBuilder<(int, int)?>(
              valueListenable: tts.progress,
              builder: (_, prog, _) => Text.rich(
                TextSpan(children: [
                  for (final w in _words)
                    RegExp(r"[A-Za-z0-9]").hasMatch(w.$3)
                        ? TextSpan(text: w.$3, style: _wordStyle(w.$1, w.$2, _reading || _sentence >= 0 ? prog : null), recognizer: TapGestureRecognizer()..onTap = () => _tapWord(w.$3))
                        : TextSpan(text: w.$3, style: AppText.body.copyWith(fontSize: 22 + (5 - story.level) * 1.5, height: 1.6)),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            const Text('Tip: tap any word to hear it and see its meaning.', style: AppText.small),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          const Text('🐢', style: TextStyle(fontSize: 22)),
          Expanded(
            child: Slider(
              value: _rate,
              min: 0.25,
              max: 0.6,
              divisions: 7,
              label: 'Reading speed',
              semanticFormatterCallback: (v) => 'Reading speed ${(v * 100).round()}',
              onChanged: (v) => setState(() => _rate = v),
            ),
          ),
          const Text('🐇', style: TextStyle(fontSize: 22)),
        ]),
        Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
          FilledButton.icon(onPressed: _readAloud, icon: Icon(_reading ? Icons.stop_rounded : Icons.volume_up_rounded), label: Text(_reading ? 'Stop' : 'Read to me')),
          FilledButton.tonalIcon(onPressed: _readWithBuddy, icon: const Icon(Icons.people_rounded), label: const Text('Read with Buddy')),
          OutlinedButton.icon(onPressed: _readIndependently, icon: const Icon(Icons.mic_rounded), label: const Text('Read by myself')),
        ]),
        ValueListenableBuilder<bool>(
          valueListenable: ref.watch(speechProvider).listening,
          builder: (_, l, _) => l
              ? const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.fiber_manual_record, color: Colors.red), Text(' Listening…', style: AppText.body)]))
              : const SizedBox.shrink(),
        ),
        if (_readMsg != null) Padding(padding: const EdgeInsets.only(top: 10), child: FeedbackBanner(FeedbackKind.info, _readMsg!)),
        if (_result != null)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Reading check counts the words the phone recognised. It does not grade your accent.', style: AppText.small, textAlign: TextAlign.center),
          ),
        const SizedBox(height: 16),
        if (story.vocabulary.isNotEmpty) ...[
          const Text('Words from the story', style: AppText.heading),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final id in story.vocabulary)
              if (c.wordById[id] != null)
                ActionChip(
                  avatar: Text(c.wordById[id]!.emoji),
                  label: Text(s.marathiEnabled ? '${c.wordById[id]!.word} · ${c.wordById[id]!.marathi}' : c.wordById[id]!.word, style: AppText.body),
                  onPressed: () => ref.read(ttsProvider).speak(c.wordById[id]!.word),
                ),
          ]),
          const SizedBox(height: 16),
        ],
        const Text('Questions', style: AppText.heading),
        const SizedBox(height: 8),
        for (var i = 0; i < story.questions.length; i++) _QuestionCard(index: i, q: story.questions[i], result: _answers[i], onAnswer: (t) => _answer(i, t)),
        if (story.moral.isNotEmpty && _answers.length == story.questions.length)
          PastelCard(color: AppColors.yellow, child: Row(children: [const Text('🌟', style: TextStyle(fontSize: 30)), const SizedBox(width: 8), Expanded(child: Text('Lesson: ${story.moral}', style: AppText.body))])),
      ]),
    );
  }
}

class _QuestionCard extends ConsumerStatefulWidget {
  final int index;
  final StoryQuestion q;
  final bool? result;
  final ValueChanged<String> onAnswer;
  const _QuestionCard({required this.index, required this.q, required this.result, required this.onAnswer});
  @override
  ConsumerState<_QuestionCard> createState() => _QuestionCardState();
}

class _QuestionCardState extends ConsumerState<_QuestionCard> {
  final _c = TextEditingController();
  bool _listening = false;

  Future<void> _speak() async {
    final s = ref.read(settingsProvider);
    final speech = ref.read(speechProvider);
    final st = s.micEnabled ? await speech.prepare() : MicState.disabledByParent;
    if (st != MicState.ready) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(micStateMessage(st))));
      return;
    }
    await ref.read(ttsProvider).stop();
    setState(() => _listening = true);
    final r = await speech.listenOnce();
    if (!mounted) return;
    setState(() => _listening = false);
    if (r == null || r.lowConfidence) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('I could not hear you clearly. Please say it again or type it.')));
      return;
    }
    _c.text = r.text;
    widget.onAnswer(r.text);
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.result;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PastelCard(
        color: res == null ? Colors.white : (res ? AppColors.mint : AppColors.peach),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('${widget.index + 1}. ${widget.q.question}', style: AppText.heading.copyWith(fontSize: 18))),
            SpeakButton(text: widget.q.question),
          ]),
          if (res == null) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: _c, decoration: const InputDecoration(hintText: 'Type or speak your answer'), onSubmitted: (v) => v.trim().isEmpty ? null : widget.onAnswer(v))),
              const SizedBox(width: 6),
              IconButton.filled(tooltip: 'Speak your answer', onPressed: _listening ? null : _speak, icon: Icon(_listening ? Icons.graphic_eq_rounded : Icons.mic_rounded)),
              IconButton.filledTonal(tooltip: 'Check', onPressed: () => _c.text.trim().isEmpty ? null : widget.onAnswer(_c.text), icon: const Icon(Icons.check_rounded)),
            ]),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                if (res) const BuddyOwl(mood: BuddyMood.celebrating, size: 44),
                Expanded(child: Text(res ? 'Correct! Well done!' : 'Good try! Answer: ${widget.q.answers.first}', style: AppText.body)),
              ]),
            ),
        ]),
      ),
    );
  }
}
