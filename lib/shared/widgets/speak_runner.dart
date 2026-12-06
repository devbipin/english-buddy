import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/services/learning_recorder.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/text_match.dart';
import 'buddy_owl.dart';
import 'common.dart';

class SpeakItem {
  final String id;
  final String prompt; // what Buddy says / shows
  final String target; // model answer the child should say
  final String? emoji;
  final String? marathi;
  final String? wordId;
  /// If set, the answer is accepted when every group has a keyword (open answers).
  final List<List<String>>? groups;
  final bool repeatAfterMe;
  const SpeakItem({required this.id, required this.prompt, required this.target, this.emoji, this.marathi, this.wordId, this.groups, this.repeatAfterMe = true});
}

enum SpeakVerdict { correct, almost, tryAgain, unclear }

SpeakVerdict judgeSpeech(SpeakItem item, SpeechResult r) {
  if (r.lowConfidence && r.isEmpty) return SpeakVerdict.unclear;
  if (item.groups != null) {
    if (TextMatch.matchesGroups(r.text, item.groups!)) return SpeakVerdict.correct;
    return r.lowConfidence ? SpeakVerdict.unclear : SpeakVerdict.tryAgain;
  }
  final acc = ReadingAligner.assess(item.target, r.text).accuracy;
  if (acc >= 0.8) return SpeakVerdict.correct;
  if (r.lowConfidence) return SpeakVerdict.unclear; // ask to repeat rather than mark wrong
  if (acc >= 0.5) return SpeakVerdict.almost;
  return SpeakVerdict.tryAgain;
}

/// Listen-and-repeat / answer-by-voice practice with typed fallback.
class SpeakRunner extends ConsumerStatefulWidget {
  final String module, lessonId, title;
  final List<SpeakItem> items;
  const SpeakRunner({super.key, required this.module, required this.lessonId, required this.items, required this.title});
  @override
  ConsumerState<SpeakRunner> createState() => _SpeakRunnerState();
}

class _SpeakRunnerState extends ConsumerState<SpeakRunner> {
  int _i = 0, _correct = 0, _tries = 0;
  String? _heard, _msg;
  FeedbackKind _kind = FeedbackKind.info;
  BuddyMood _mood = BuddyMood.speaking;
  bool _done = false, _finished = false, _typing = false;
  final _text = TextEditingController();
  final _start = DateTime.now();

  SpeakItem get _item => widget.items[_i];

  late final SpeechService _speechSvc;

  @override
  void initState() {
    super.initState();
    _speechSvc = ref.read(speechProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) => _say());
  }

  @override
  void dispose() {
    _speechSvc.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _say({bool slow = false}) async {
    setState(() => _mood = BuddyMood.speaking);
    final it = _item;
    await ref.read(ttsProvider).speak(it.repeatAfterMe ? '${it.prompt} ${it.target}' : it.prompt, slow: slow);
    if (mounted) setState(() => _mood = BuddyMood.idle);
  }

  Future<void> _listen() async {
    final s = ref.read(settingsProvider);
    if (!s.micEnabled) {
      setState(() {
        _typing = true;
        _kind = FeedbackKind.info;
        _msg = micStateMessage(MicState.disabledByParent);
      });
      return;
    }
    await ref.read(ttsProvider).stop(); // never record Buddy's own voice
    final speech = ref.read(speechProvider);
    final st = await speech.prepare();
    if (st != MicState.ready) {
      setState(() {
        _typing = true;
        _kind = FeedbackKind.info;
        _msg = micStateMessage(st);
      });
      return;
    }
    setState(() => _mood = BuddyMood.listening);
    final r = await speech.listenOnce();
    if (!mounted) return;
    await _evaluate(r ?? const SpeechResult('', 0));
  }

  Future<void> _evaluate(SpeechResult r) async {
    final it = _item;
    final v = judgeSpeech(it, r);
    setState(() {
      _heard = r.text;
      _mood = BuddyMood.thinking;
    });
    if (v == SpeakVerdict.unclear) {
      setState(() {
        _kind = FeedbackKind.info;
        _msg = 'I could not hear you clearly. Please say it again.';
        _mood = BuddyMood.encouraging;
      });
      ref.read(ttsProvider).speak('I could not hear you clearly. Please say it again.');
      return;
    }
    _tries++;
    final rec = ref.read(recorderProvider);
    final ok = v == SpeakVerdict.correct;
    if (ok && _tries == 1) _correct++;
    final diff = TextMatch.firstDifference(r.text, it.target);
    setState(() {
      _mood = ok ? BuddyMood.celebrating : BuddyMood.encouraging;
      _kind = ok ? FeedbackKind.correct : (v == SpeakVerdict.almost ? FeedbackKind.almost : FeedbackKind.tryAgain);
      _msg = ok
          ? (it.groups != null ? 'Great job! You can also say: "${it.target}"' : 'Excellent! You said it well.')
          : (v == SpeakVerdict.almost
              ? 'Almost correct! We say: "${it.target}".${diff != null ? ' Listen for "$diff".' : ''} Let\'s try again.'
              : 'Good try! Listen and say: "${it.target}"');
      if (ok || _tries >= 3) _done = true;
    });
    ref.read(ttsProvider).speak(ok ? 'Great job!' : (v == SpeakVerdict.almost ? 'Almost correct! We say: ${it.target}' : 'Good try! Say: ${it.target}'));
    if (ok || _tries == 1) {
      await rec.record(
        module: widget.module,
        itemId: it.id,
        correct: ok && _tries == 1,
        score: ok ? 1 : (v == SpeakVerdict.almost ? 0.5 : 0),
        wordId: it.wordId,
        starKey: ok ? rec.dailyKey(widget.module, '${widget.lessonId}:${it.id}') : null,
        prompt: it.prompt,
        given: r.text,
        expected: it.target,
      );
    }
  }

  Future<void> _next() async {
    if (_i + 1 >= widget.items.length) {
      setState(() => _finished = true);
      final score = _correct / widget.items.length;
      final badges = await ref.read(recorderProvider).completeLesson(
          module: widget.module, itemId: widget.lessonId, score: score, seconds: DateTime.now().difference(_start).inSeconds);
      if (mounted) {
        await showCelebration(context, title: 'Speaking Star!', message: 'You practised ${widget.items.length} times. Keep talking in English!', stars: score >= 0.7 ? 3 : 2, badges: badges);
      }
      return;
    }
    setState(() {
      _i++;
      _tries = 0;
      _heard = null;
      _msg = null;
      _done = false;
      _text.clear();
    });
    _say();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const EmptyState(text: 'Nothing to practise yet.');
    if (_finished) {
      return EmptyState(text: 'Wonderful speaking practice!', action: OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Back')));
    }
    final it = _item;
    final s = ref.watch(settingsProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LinearProgressIndicator(value: (_i + 1) / widget.items.length, minHeight: 10, backgroundColor: AppColors.lavender, borderRadius: BorderRadius.circular(8)),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          BuddyOwl(mood: _mood, size: 96),
          const SizedBox(width: 8),
          Expanded(child: PastelCard(color: AppColors.lavender, child: Text(it.prompt, style: AppText.body))),
        ]),
        const SizedBox(height: 10),
        if (it.emoji != null) Center(child: WordPicture(emoji: it.emoji!, word: it.target, size: 120)),
        const SizedBox(height: 10),
        if (it.repeatAfterMe || _tries > 0)
          PastelCard(color: AppColors.yellow, child: Text(it.target, style: AppText.title.copyWith(fontSize: 24), textAlign: TextAlign.center)),
        if (s.marathiEnabled && it.marathi != null) Padding(padding: const EdgeInsets.only(top: 8), child: MarathiText(it.marathi!)),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton.filledTonal(tooltip: 'Repeat', onPressed: _say, icon: const Icon(Icons.replay_rounded)),
          const SizedBox(width: 12),
          IconButton.filledTonal(tooltip: 'Speak slowly', onPressed: () => _say(slow: true), icon: const Icon(Icons.slow_motion_video_rounded)),
          const SizedBox(width: 12),
          IconButton.filledTonal(tooltip: 'Type instead', onPressed: () => setState(() => _typing = !_typing), icon: const Icon(Icons.keyboard_rounded)),
        ]),
        const SizedBox(height: 12),
        if (!_done) Center(child: MicButton(onPressed: _listen, enabled: s.micEnabled)),
        if (_typing && !_done)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(children: [
              Expanded(child: TextField(controller: _text, decoration: const InputDecoration(hintText: 'Type your answer'), onSubmitted: (v) => _evaluate(SpeechResult(v, 1)))),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => _evaluate(SpeechResult(_text.text, 1)), child: const Text('OK')),
            ]),
          ),
        if (_heard != null && _heard!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('I heard: "$_heard"', style: AppText.small, textAlign: TextAlign.center)),
        const SizedBox(height: 10),
        if (_msg != null) FeedbackBanner(_kind, _msg!),
        const SizedBox(height: 12),
        if (_done) FilledButton(onPressed: _next, child: Text(_i + 1 >= widget.items.length ? 'Finish' : 'Next')),
        if (!_done && _tries >= 1) TextButton(onPressed: () => setState(() => _done = true), child: const Text('Skip this one')),
      ]),
    );
  }
}
