import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/services/learning_recorder.dart';
import '../../core/theme/app_theme.dart';
import 'common.dart';

class ArrangeItem {
  final String id;
  final List<String> tokens; // correct order
  final String? emoji;
  final String? speak;
  final String? marathi;
  final String? wordId;
  final String joiner; // '' for letters, ' ' for words
  const ArrangeItem({required this.id, required this.tokens, this.emoji, this.speak, this.marathi, this.wordId, this.joiner = ''});
  String get answer => tokens.join(joiner);
}

/// Tap tiles in the right order: rearrange letters, word puzzle, build a sentence.
class ArrangeRunner extends ConsumerStatefulWidget {
  final String module, lessonId, instruction;
  final List<ArrangeItem> items;
  const ArrangeRunner({super.key, required this.module, required this.lessonId, required this.items, required this.instruction});
  @override
  ConsumerState<ArrangeRunner> createState() => _ArrangeRunnerState();
}

class _ArrangeRunnerState extends ConsumerState<ArrangeRunner> {
  int _i = 0, _correct = 0, _attempts = 0;
  late List<(int, String)> _tiles;
  final List<(int, String)> _placed = [];
  String? _msg;
  FeedbackKind _kind = FeedbackKind.info;
  bool _done = false, _finished = false;
  final _start = DateTime.now();
  final _r = Random();

  @override
  void initState() {
    super.initState();
    _setup();
  }

  void _setup() {
    final it = widget.items[_i];
    var t = it.tokens.asMap().entries.map((e) => (e.key, e.value)).toList();
    for (var k = 0; k < 5; k++) {
      t.shuffle(_r);
      if (t.map((e) => e.$2).join() != it.tokens.join() || it.tokens.length < 2) break;
    }
    _tiles = t;
    _placed.clear();
    _attempts = 0;
    _msg = null;
    _done = false;
    if (it.speak != null) WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(ttsProvider).speak(it.speak!));
  }

  Future<void> _check() async {
    final it = widget.items[_i];
    final got = _placed.map((e) => e.$2).join(it.joiner);
    _attempts++;
    final rec = ref.read(recorderProvider);
    if (got == it.answer) {
      if (_attempts == 1) _correct++;
      setState(() {
        _done = true;
        _kind = FeedbackKind.correct;
        _msg = 'Correct! ${it.answer}';
      });
      ref.read(ttsProvider).speak('Correct! ${it.answer}');
      await rec.record(module: widget.module, itemId: it.id, correct: _attempts == 1, wordId: it.wordId,
          starKey: _attempts == 1 ? rec.dailyKey(widget.module, '${widget.lessonId}:${it.id}') : null);
    } else {
      // Show how many tiles are already in the right place.
      var good = 0;
      for (var k = 0; k < _placed.length && k < it.tokens.length; k++) {
        if (_placed[k].$2 == it.tokens[k]) {
          good++;
        } else {
          break;
        }
      }
      setState(() {
        _kind = FeedbackKind.tryAgain;
        _msg = _attempts >= 2
            ? 'Almost! Answer: ${it.answer}. Try making it.'
            : (good > 0 ? 'Good start! The first $good ${good == 1 ? 'is' : 'are'} right. Try again.' : 'Good try! Listen again and try once more.');
        _placed.removeRange(good, _placed.length);
      });
      if (_attempts == 1) {
        await rec.record(module: widget.module, itemId: it.id, correct: false, wordId: it.wordId,
            prompt: 'Arrange: ${it.answer}', given: got, expected: it.answer);
      }
    }
  }

  Future<void> _next() async {
    if (_i + 1 >= widget.items.length) {
      setState(() => _finished = true);
      final score = _correct / widget.items.length;
      final badges = await ref.read(recorderProvider).completeLesson(
          module: widget.module, itemId: widget.lessonId, score: score, seconds: DateTime.now().difference(_start).inSeconds, stars: 2);
      if (mounted) {
        await showCelebration(context, title: 'Well done!', message: 'You solved $_correct of ${widget.items.length} on the first try.', stars: score >= 0.8 ? 3 : 2, badges: badges);
      }
      return;
    }
    setState(() {
      _i++;
      _setup();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const EmptyState(text: 'Nothing to arrange yet.');
    if (_finished) {
      return EmptyState(
          text: 'All done! $_correct of ${widget.items.length} right first time.',
          action: OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Back')));
    }
    final it = widget.items[_i];
    final showMarathi = ref.watch(settingsProvider).marathiEnabled && it.marathi != null;
    final word = it.joiner.isEmpty;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LinearProgressIndicator(value: (_i + 1) / widget.items.length, minHeight: 10, backgroundColor: AppColors.lavender, borderRadius: BorderRadius.circular(8)),
        const SizedBox(height: 12),
        Text(widget.instruction, style: AppText.heading, textAlign: TextAlign.center),
        const SizedBox(height: 10),
        if (it.emoji != null) Center(child: WordPicture(emoji: it.emoji!, word: it.answer, size: 120)),
        if (showMarathi) Padding(padding: const EdgeInsets.only(top: 8), child: MarathiText(it.marathi!)),
        if (it.speak != null) Center(child: SpeakButton(text: it.speak!, label: 'Listen')),
        const SizedBox(height: 12),
        Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.lavender, width: 3)),
          child: Semantics(
            label: 'Your answer: ${_placed.map((e) => e.$2).join(it.joiner)}',
            child: Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
              for (final p in _placed)
                _Tile(text: p.$2, color: AppColors.mint, big: word, onTap: _done ? null : () => setState(() => _placed.remove(p))),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
          for (final t in _tiles)
            if (!_placed.contains(t)) _Tile(text: t.$2, color: AppColors.yellow, big: word, onTap: _done ? null : () {
              ref.read(audioProvider);
              setState(() => _placed.add(t));
            }),
        ]),
        const SizedBox(height: 16),
        if (_msg != null) FeedbackBanner(_kind, _msg!),
        const SizedBox(height: 12),
        if (!_done)
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: _placed.isEmpty ? null : () => setState(() => _placed.clear()), child: const Text('Clear'))),
            const SizedBox(width: 12),
            Expanded(child: FilledButton(onPressed: _placed.length == it.tokens.length ? _check : null, child: const Text('Check'))),
          ])
        else
          FilledButton(onPressed: _next, child: Text(_i + 1 >= widget.items.length ? 'Finish' : 'Next')),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  final String text;
  final Color color;
  final bool big;
  final VoidCallback? onTap;
  const _Tile({required this.text, required this.color, required this.onTap, this.big = true});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: text,
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(16),
          elevation: 2,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              alignment: Alignment.center,
              child: Text(text, style: AppText.heading.copyWith(fontSize: big ? 26 : 20)),
            ),
          ),
        ),
      );
}
