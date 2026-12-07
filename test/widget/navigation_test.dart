import 'package:english_buddy/router.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

const routes = [
  '/home', '/learn', '/teacher', '/rewards', '/profile',
  '/learn/vocabulary', '/learn/vocabulary/review', '/learn/vocabulary/favorites',
  '/learn/vocabulary/topic/fruits', '/learn/vocabulary/topic/animals/card/2',
  '/learn/vocabulary/activity/picture', '/learn/vocabulary/activity/marathi', '/learn/vocabulary/activity/listen',
  '/learn/vocabulary/activity/missing', '/learn/vocabulary/activity/rearrange', '/learn/vocabulary/activity/guess',
  '/learn/vocabulary/activity/speak', '/learn/vocabulary/activity/quiz',
  '/learn/phonics', '/learn/phonics/1', '/learn/phonics/3', '/learn/phonics/7',
  '/learn/reading', '/learn/reading/s21', '/learn/reading/s41',
  '/learn/speaking', '/learn/speaking/scenario/intro', '/learn/speaking/repeat', '/learn/speaking/mr2en', '/learn/speaking/build',
  '/learn/writing', '/learn/writing/trace/upper', '/learn/writing/trace/lower', '/learn/writing/trace/words', '/learn/writing/free',
  '/learn/writing/spelling', '/learn/writing/dictation', '/learn/writing/blanks', '/learn/writing/rearrange',
  '/learn/writing/picture', '/learn/writing/paragraph',
  '/learn/grammar', '/learn/grammar/nouns', '/learn/grammar/articles',
  '/games', '/games/word_match', '/games/memory', '/games/spelling_bee', '/games/word_puzzle', '/games/listen_tap',
  '/games/picture_quiz', '/games/build_sentence', '/games/phonics_train', '/games/balloon_pop', '/games/guess_animal',
  '/games/missing_letter', '/games/treasure_hunt', '/learn/translate',
  '/daily', '/progress', '/parent', '/teacher/session/newWords', '/teacher/session/story', '/teacher/session/phonics',
  '/teacher/session/grammar', '/teacher/session/speaking', '/teacher/session/revise', '/teacher/session/questions', '/teacher/session/teachEnglish',
];

void main() {
  for (final r in routes) {
    testWidgets('route $r renders without errors', (tester) async {
      final env = await tester.runAsync(() => makeEnv());
      final c = await pumpApp(tester, env!);
      c.read(routerProvider).go(r);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      expect(find.text('Page not found'), findsNothing);
    });
  }
}
