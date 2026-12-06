import 'package:english_buddy/core/models/content_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

final devanagari = RegExp(r'[ऀ-ॿ]');

void main() {
  late LearningContent c;
  setUpAll(() async => c = await loadContent());

  test('at least 500 vocabulary words, each with a Marathi meaning in Devanagari', () {
    expect(c.words.length, greaterThanOrEqualTo(500));
    for (final w in c.words) {
      expect(w.marathi, matches(devanagari), reason: w.id);
      expect(w.sentence.trim(), isNotEmpty, reason: w.id);
      expect(c.categories.any((k) => k.id == w.category), isTrue, reason: w.id);
    }
    expect(c.words.map((w) => w.id).toSet().length, c.words.length, reason: 'ids are unique');
  });

  test('50 stories across 5 levels with questions', () {
    expect(c.stories.length, greaterThanOrEqualTo(50));
    expect(c.stories.map((s) => s.level).toSet(), {1, 2, 3, 4, 5});
    for (final s in c.stories) {
      expect(s.questions, isNotEmpty, reason: s.id);
      expect(s.text.trim(), isNotEmpty);
    }
  });

  test('18 grammar lessons, each with Marathi explanation and exercise', () {
    expect(c.grammar.length, greaterThanOrEqualTo(18));
    for (final g in c.grammar) {
      expect(g.marathiExplanation, matches(devanagari), reason: g.id);
      expect(g.exercise, isNotEmpty, reason: g.id);
      for (final e in g.exercise) {
        expect(e.options, contains(e.answer), reason: '${g.id}: ${e.prompt}');
      }
    }
  });

  test('7 phonics levels and 12 speaking scenarios', () {
    expect(c.phonics.map((p) => p.level).toList(), [1, 2, 3, 4, 5, 6, 7]);
    expect(c.scenarios.length, greaterThanOrEqualTo(12));
    for (final s in c.scenarios) {
      expect(s.turns, isNotEmpty, reason: s.id);
    }
    expect(c.marathiToEnglish, isNotEmpty);
    for (final p in c.marathiToEnglish) {
      expect(p.marathi, matches(devanagari));
    }
  });

  test('story vocabulary lookups work for tap-for-meaning', () {
    final apple = c.wordByText['apple'];
    expect(apple, isNotNull);
    expect(c.lookup('Apples,'), isNotNull);
  });
}
