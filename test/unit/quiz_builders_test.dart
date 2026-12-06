import 'dart:math';

import 'package:english_buddy/features/vocabulary/quiz_builders.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  test('every builder makes valid questions for every word (answer is among options, options unique)', () async {
    final content = await loadContent();
    final b = QuizBuilders(content, random: Random(7));
    final words = b.pool(singleWord: true);
    expect(words.length, greaterThan(100));
    final items = [
      ...b.wordToPicture(words),
      ...b.pictureToWord(words),
      ...b.englishToMarathi(words),
      ...b.listenAndIdentify(words),
      ...b.listenAndTapPicture(words),
      ...b.missingLetter(words),
      ...b.guessTheWord(words),
      ...b.opposites(10),
    ];
    for (final q in items) {
      expect(q.answer, inInclusiveRange(0, q.options.length - 1), reason: q.id);
      expect(q.options.length, greaterThanOrEqualTo(2), reason: q.id);
      expect(q.options.map((o) => o.label).toSet().length, q.options.length, reason: 'duplicate options in ${q.id}');
    }
    expect(b.missingLetter(words.where((w) => w.word.length >= 3).toList()).length, words.where((w) => w.word.length >= 3).length);
  });
}
