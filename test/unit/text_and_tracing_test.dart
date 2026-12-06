import 'package:english_buddy/core/utils/text_match.dart';
import 'package:english_buddy/core/utils/tracing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TextMatch', () {
    test('normalises case, punctuation and numbers', () {
      expect(TextMatch.normalize('  The CAT, sat!! '), 'the cat sat');
      expect(TextMatch.normalize('I have 2 apples'), 'i have two apples');
    });
    test('levenshtein distance', () {
      expect(TextMatch.levenshtein('kitten', 'sitting'), 3);
      expect(TextMatch.levenshtein('', 'abc'), 3);
    });
    test('forgives small recognition slips but not different words', () {
      expect(TextMatch.similarWord('elephant', 'elefant'), isTrue);
      expect(TextMatch.similarWord('cat', 'dog'), isFalse);
    });
    test('finds a phrase inside a longer answer', () {
      expect(TextMatch.containsPhrase('I think it is an apple', 'apple'), isTrue);
      expect(TextMatch.containsPhrase('my name is Ayan', 'my name is'), isTrue);
      expect(TextMatch.containsPhrase('banana', 'apple'), isFalse);
    });
    test('matchesAny and matchesGroups', () {
      expect(TextMatch.matchesAny('It is a dog.', ['dog', 'puppy']), isTrue);
      expect(TextMatch.matchesGroups('I like mangoes', [['i like', 'i love'], ['mango', 'mangoes']]), isTrue);
      expect(TextMatch.matchesGroups('mangoes', [['i like', 'i love'], ['mango', 'mangoes']]), isFalse);
    });
    test('firstDifference points at the first missed word', () {
      expect(TextMatch.firstDifference('the cat on the mat', 'the cat is on the mat'), 'is');
      expect(TextMatch.firstDifference('the cat is on the mat', 'The cat is on the mat.'), isNull);
    });
  });

  group('ReadingAligner', () {
    test('perfect reading', () {
      final r = ReadingAligner.assess('The sun is hot.', 'the sun is hot');
      expect(r.accuracy, 1.0);
      expect(r.extraWords, 0);
    });
    test('missed and substituted words', () {
      final r = ReadingAligner.assess('The big red ball', 'the red cup');
      expect(r.words.map((w) => w.status).toList(), [WordStatus.correct, WordStatus.missed, WordStatus.correct, WordStatus.substituted]);
      expect(r.accuracy, closeTo(0.5, 1e-9));
    });
    test('extra words are counted, not penalised as wrong words', () {
      final r = ReadingAligner.assess('I like tea', 'um I like like tea');
      expect(r.accuracy, 1.0);
      expect(r.extraWords, 2);
    });
    test('silence gives zero accuracy', () {
      expect(ReadingAligner.assess('Hello friend', '').accuracy, 0);
    });
  });

  group('TracingEvaluator', () {
    test('templates exist for every letter', () {
      for (final c in [...'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split(''), ...'abcdefghijklmnopqrstuvwxyz'.split('')]) {
        expect(LetterTemplates.has(c), isTrue, reason: c);
        expect(LetterTemplates.of(c), isNotEmpty);
      }
    });
    test('tracing exactly on the letter passes with 3 stars', () {
      final t = LetterTemplates.of('L');
      final r = TracingEvaluator.evaluate(t, t);
      expect(r.passed, isTrue);
      expect(r.stars, 3);
    });
    test('a slightly wobbly trace still passes (tolerant)', () {
      final t = LetterTemplates.of('A');
      final wobbly = t.map((s) => [for (var i = 0; i < s.length; i++) s[i] + Offset(i.isEven ? 0.04 : -0.04, 0.03)]).toList();
      expect(TracingEvaluator.evaluate(t, wobbly).passed, isTrue);
    });
    test('scribbling elsewhere or tracing only part fails', () {
      final t = LetterTemplates.of('E');
      final scribble = [
        [for (var i = 0; i < 30; i++) Offset(0.95, i / 30)]
      ];
      expect(TracingEvaluator.evaluate(t, scribble).passed, isFalse);
      expect(TracingEvaluator.evaluate(t, [t.first]).passed, isFalse);
      expect(TracingEvaluator.evaluate(t, []).passed, isFalse);
    });
  });
}
