import 'dart:math';

import '../../core/models/content_models.dart';
import '../../shared/widgets/quiz_runner.dart';

/// Builds quiz items from verified vocabulary. Distractors come from the same category when possible.
class QuizBuilders {
  final LearningContent content;
  final Random r;
  final Set<String> disabledTopics;
  QuizBuilders(this.content, {Random? random, this.disabledTopics = const {}}) : r = random ?? Random();

  List<VocabWord> pool({String? category, bool needEmoji = true, bool singleWord = false}) => content.words
      .where((w) => category == null ? !disabledTopics.contains(w.category) : w.category == category)
      .where((w) => !needEmoji || w.emoji.isNotEmpty)
      .where((w) => !singleWord || (w.isSingleWord && RegExp(r'^[a-z]+$').hasMatch(w.word)))
      .toList();

  List<VocabWord> pick(List<VocabWord> from, int n) => (List.of(from)..shuffle(r)).take(n).toList();

  List<VocabWord> _distractors(VocabWord w, int n, {bool needEmoji = true}) {
    final same = content.wordsIn(w.category).where((x) => x.id != w.id && (!needEmoji || x.emoji.isNotEmpty) && x.emoji != w.emoji && x.word != w.word).toList();
    final other = content.words.where((x) => x.category != w.category && (!needEmoji || x.emoji.isNotEmpty) && x.emoji != w.emoji).toList();
    final out = pick(same, n);
    if (out.length < n) out.addAll(pick(other, n - out.length));
    return out;
  }

  (List<QuizOption>, int) _options(VocabWord w, QuizOption Function(VocabWord) f, {bool needEmoji = true, int count = 4}) {
    final all = [w, ..._distractors(w, count - 1, needEmoji: needEmoji)]..shuffle(r);
    return (all.map(f).toList(), all.indexOf(w));
  }

  /// Word shown -> choose the picture.
  List<QuizItem> wordToPicture(List<VocabWord> words) => words.map((w) {
        final (opts, ans) = _options(w, (x) => QuizOption(x.word, emoji: x.emoji));
        return QuizItem(id: 'w2p:${w.id}', prompt: 'Find: ${w.word}', speak: w.word, options: opts, answer: ans, wordId: w.id, marathiHint: w.marathi);
      }).toList();

  /// Picture shown -> choose the word.
  List<QuizItem> pictureToWord(List<VocabWord> words) => words.map((w) {
        final (opts, ans) = _options(w, (x) => QuizOption(x.word));
        return QuizItem(id: 'p2w:${w.id}', prompt: 'What is this?', promptEmoji: w.emoji, promptWord: w.word, options: opts, answer: ans, wordId: w.id, marathiHint: w.marathi);
      }).toList();

  /// English word -> Marathi meaning.
  List<QuizItem> englishToMarathi(List<VocabWord> words) => words.map((w) {
        final (opts, ans) = _options(w, (x) => QuizOption(x.marathi), needEmoji: false);
        return QuizItem(id: 'e2m:${w.id}', prompt: '${w.word} = ?', speak: w.word, options: opts, answer: ans, wordId: w.id);
      }).toList();

  /// Listen -> tap the word.
  List<QuizItem> listenAndIdentify(List<VocabWord> words) => words.map((w) {
        final (opts, ans) = _options(w, (x) => QuizOption(x.word));
        return QuizItem(id: 'listen:${w.id}', prompt: 'Listen and tap the word', speak: w.word, hidePromptText: true, options: opts, answer: ans, wordId: w.id, marathiHint: w.marathi);
      }).toList();

  /// Listen -> tap the picture.
  List<QuizItem> listenAndTapPicture(List<VocabWord> words) => words.map((w) {
        final (opts, ans) = _options(w, (x) => QuizOption(x.word, emoji: x.emoji));
        return QuizItem(id: 'tap:${w.id}', prompt: 'Listen and tap the picture', speak: w.word, hidePromptText: true, options: opts, answer: ans, wordId: w.id);
      }).toList();

  /// Missing letter: "c _ t" -> choose the letter.
  List<QuizItem> missingLetter(List<VocabWord> words) {
    const letters = 'abcdefghijklmnopqrstuvwxyz';
    return words.where((w) => w.word.length >= 3).map((w) {
      final i = 1 + r.nextInt(w.word.length - 1);
      final correct = w.word[i];
      final opts = <String>{correct};
      while (opts.length < 3) {
        opts.add(letters[r.nextInt(26)]);
      }
      final list = opts.toList()..shuffle(r);
      final masked = w.word.split('').asMap().entries.map((e) => e.key == i ? '_' : e.value).join(' ');
      return QuizItem(
        id: 'missing:${w.id}',
        prompt: masked,
        promptEmoji: w.emoji,
        promptWord: w.word,
        speak: w.word,
        options: list.map((l) => QuizOption(l)).toList(),
        answer: list.indexOf(correct),
        wordId: w.id,
        marathiHint: w.marathi,
      );
    }).toList();
  }

  /// Guess the word from its Marathi meaning and a sentence clue.
  List<QuizItem> guessTheWord(List<VocabWord> words) => words.map((w) {
        final (opts, ans) = _options(w, (x) => QuizOption(x.word), needEmoji: false);
        final clue = w.sentence.replaceAll(RegExp(RegExp.escape(w.word), caseSensitive: false), '____');
        return QuizItem(id: 'guess:${w.id}', prompt: clue, options: opts, answer: ans, wordId: w.id, marathiHint: '${w.marathi} — ${w.marathiSentence}');
      }).toList();

  /// "What is the opposite of ...?" from the opposites category pairs.
  List<QuizItem> opposites(int n) {
    const pairs = [
      ['big', 'small'], ['tall', 'short'], ['fast', 'slow'], ['up', 'down'], ['in', 'out'], ['day', 'night'], ['old', 'new'],
      ['clean', 'dirty'], ['full', 'empty'], ['heavy', 'light'], ['wet', 'dry'], ['soft', 'hard'], ['near', 'far'],
      ['thick', 'thin'], ['sweet', 'sour'], ['good', 'bad'], ['rich', 'poor'], ['early', 'late'], ['hot', 'cold'], ['happy', 'sad'],
    ];
    final ps = (List.of(pairs)..shuffle(r)).take(n);
    return ps.map((p) {
      final others = pairs.where((x) => x != p).map((x) => x[1]).toList()..shuffle(r);
      final opts = [p[1], others[0], others[1]]..shuffle(r);
      return QuizItem(id: 'opp:${p[0]}', prompt: 'The opposite of "${p[0]}" is…', speak: 'What is the opposite of ${p[0]}?', options: opts.map((o) => QuizOption(o)).toList(), answer: opts.indexOf(p[1]));
    }).toList();
  }
}
