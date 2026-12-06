import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/services/learning_recorder.dart';
import '../../core/theme/app_theme.dart';
import 'buddy_owl.dart';
import 'common.dart';

class QuizOption {
  final String label;
  final String? emoji;
  const QuizOption(this.label, {this.emoji});
}

class QuizItem {
  final String id;
  final String prompt;
  final String? promptEmoji;
  final String? promptWord; // for the picture tile fallback
  final String? speak; // spoken when the item appears ("Listen and tap")
  final bool hidePromptText;
  final List<QuizOption> options;
  final int answer;
  final String? wordId;
  final String? marathiHint;
  const QuizItem({
    required this.id,
    required this.prompt,
    required this.options,
    required this.answer,
    this.promptEmoji,
    this.promptWord,
    this.speak,
    this.hidePromptText = false,
    this.wordId,
    this.marathiHint,
  });
}

/// Generic multiple-choice runner used by vocabulary activities, games, grammar and phonics.
/// Gentle feedback, no timers, no penalties: a wrong tap gets a hint and another try.
class QuizRunner extends ConsumerStatefulWidget {
  final String module;
  final String lessonId;
  final List<QuizItem> items;
  final String title;
  final bool showMarathiHints;
  final bool celebrate;
  final void Function(int correct, int total)? onFinished;
  const QuizRunner({super.key, required this.module, required this.lessonId, required this.items, required this.title, this.showMarathiHints = true, this.celebrate = true, this.onFinished});

  @override
  ConsumerState<QuizRunner> createState() => _QuizRunnerState();
}

class _QuizRunnerState extends ConsumerState<QuizRunner> {
  int _i = 0, _correct = 0, _tries = 0;
  final Set<int> _wrong = {};
  bool _locked = false, _finished = false;
  String? _feedback;
  FeedbackKind _kind = FeedbackKind.info;
  final _start = DateTime.now();

  QuizItem get _item => widget.items[_i];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakPrompt());
  }

  void _speakPrompt() {
    if (!mounted || _finished) return;
    final s = _item.speak;
    if (s != null) ref.read(ttsProvider).speak(s);
  }

  Future<void> _tap(int idx) async {
    if (_locked || _wrong.contains(idx)) return;
    final rec = ref.read(recorderProvider);
    final item = _item;
    _tries++;
    if (idx == item.answer) {
      final firstTry = _tries == 1;
      if (firstTry) _correct++;
      setState(() {
        _locked = true;
        _kind = FeedbackKind.correct;
        _feedback = firstTry ? 'Correct! Well done!' : 'Yes! You found it!';
      });
      ref.read(ttsProvider).speak(firstTry ? 'Correct! ${item.options[idx].label}' : 'Yes! ${item.options[idx].label}');
      await rec.record(
        module: widget.module,
        itemId: item.id,
        correct: firstTry,
        wordId: item.wordId,
        starKey: firstTry ? rec.dailyKey(widget.module, '${widget.lessonId}:${item.id}') : null,
        prompt: item.prompt,
        expected: item.options[item.answer].label,
        given: firstTry ? null : 'needed more tries',
      );
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      if (!mounted) return;
      _next();
    } else {
      setState(() {
        _wrong.add(idx);
        _kind = _tries >= 2 ? FeedbackKind.almost : FeedbackKind.tryAgain;
        _feedback = _tries >= 2
            ? 'Almost! The answer is shown in green. Tap it.'
            : 'Good try! Look again and choose another one.';
      });
      if (_tries == 1) {
        await rec.record(
          module: widget.module,
          itemId: item.id,
          correct: false,
          wordId: item.wordId,
          prompt: item.prompt,
          given: item.options[idx].label,
          expected: item.options[item.answer].label,
        );
      }
    }
  }

  Future<void> _next() async {
    if (_i + 1 >= widget.items.length) {
      setState(() => _finished = true);
      final secs = DateTime.now().difference(_start).inSeconds;
      final score = widget.items.isEmpty ? 0.0 : _correct / widget.items.length;
      final badges = await ref.read(recorderProvider).completeLesson(
          module: widget.module, itemId: widget.lessonId, score: score, seconds: secs, stars: 2);
      widget.onFinished?.call(_correct, widget.items.length);
      if (mounted && widget.celebrate) {
        await showCelebration(context,
            title: score >= 0.8 ? 'Amazing!' : (score >= 0.5 ? 'Great effort!' : 'You are improving!'),
            message: 'You got $_correct of ${widget.items.length} on the first try.',
            stars: score >= 0.8 ? 3 : (score >= 0.5 ? 2 : 1),
            badges: badges);
      }
      return;
    }
    setState(() {
      _i++;
      _tries = 0;
      _wrong.clear();
      _locked = false;
      _feedback = null;
    });
    _speakPrompt();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const EmptyState(text: 'No questions here yet.');
    if (_finished) {
      return EmptyState(
        text: 'All done! You got $_correct of ${widget.items.length}.',
        action: Wrap(spacing: 12, children: [
          FilledButton(
              onPressed: () => setState(() {
                    _i = 0;
                    _correct = 0;
                    _tries = 0;
                    _wrong.clear();
                    _finished = false;
                    _locked = false;
                    _feedback = null;
                  }),
              child: const Text('Play again')),
          OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Back')),
        ]),
      );
    }
    final item = _item;
    final showMarathi = widget.showMarathiHints && ref.watch(settingsProvider).marathiEnabled && item.marathiHint != null && _tries >= 1;
    final pictureOptions = item.options.every((o) => o.emoji != null);
    return LayoutBuilder(builder: (context, c) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (_i + 1) / widget.items.length,
              minHeight: 10,
              backgroundColor: AppColors.lavender,
              semanticsLabel: 'Question ${_i + 1} of ${widget.items.length}',
            ),
          ),
          const SizedBox(height: 12),
          if (item.promptEmoji != null)
            Center(child: WordPicture(emoji: item.promptEmoji!, word: item.promptWord ?? item.prompt, size: 140)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Text(item.hidePromptText ? 'Listen and choose' : item.prompt,
                  style: AppText.heading.copyWith(fontSize: 22), textAlign: TextAlign.center),
            ),
            if (item.speak != null) SpeakButton(text: item.speak!),
          ]),
          if (showMarathi) ...[const SizedBox(height: 6), MarathiText(item.marathiHint!)],
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: pictureOptions || c.maxWidth > 500 ? 2 : 1,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: pictureOptions ? 1.15 : (c.maxWidth > 500 ? 3.2 : 4.6),
            children: [
              for (var k = 0; k < item.options.length; k++)
                _OptionTile(
                  option: item.options[k],
                  state: _wrong.contains(k)
                      ? _OptState.wrong
                      : ((_locked && k == item.answer) || (_tries >= 2 && k == item.answer) ? _OptState.right : _OptState.normal),
                  onTap: () => _tap(k),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (_feedback != null) FeedbackBanner(_kind, _feedback!),
          if (_feedback == null)
            const Center(child: BuddyOwl(mood: BuddyMood.idle, size: 90)),
        ]),
      );
    });
  }
}

enum _OptState { normal, right, wrong }

class _OptionTile extends StatelessWidget {
  final QuizOption option;
  final _OptState state;
  final VoidCallback onTap;
  const _OptionTile({required this.option, required this.state, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      _OptState.right => AppColors.mint,
      _OptState.wrong => const Color(0xFFEDEDED),
      _OptState.normal => Colors.white,
    };
    return Semantics(
      button: true,
      label: '${option.label}${state == _OptState.right ? ', correct' : (state == _OptState.wrong ? ', not this one' : '')}',
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: state == _OptState.wrong ? 0.5 : 1,
        child: PastelCard(
          color: color,
          onTap: onTap,
          padding: const EdgeInsets.all(10),
          child: ExcludeSemantics(
            child: Center(
              child: option.emoji != null
                  ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(option.emoji!.isEmpty ? option.label[0].toUpperCase() : option.emoji!, style: const TextStyle(fontSize: 46)),
                      if (option.label.isNotEmpty && option.emoji!.isNotEmpty) const SizedBox(height: 4),
                    ])
                  : Text(option.label, style: AppText.heading.copyWith(fontSize: 20), textAlign: TextAlign.center),
            ),
          ),
        ),
      ),
    );
  }
}
