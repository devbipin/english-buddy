import 'package:english_buddy/core/models/settings.dart';
import 'package:english_buddy/core/providers.dart';
import 'package:english_buddy/core/repositories/progress_repository.dart';
import 'package:english_buddy/core/services/speech_service.dart';
import 'package:english_buddy/core/theme/app_theme.dart';
import 'package:english_buddy/router.dart';
import 'package:english_buddy/shared/widgets/common.dart';
import 'package:english_buddy/shared/widgets/quiz_runner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// Lets real async work (SQLite, engine calls) complete, then pumps frames.
Future<void> settle(WidgetTester tester, [int rounds = 3]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

void main() {
  testWidgets('parent dashboard is locked behind the PIN', (tester) async {
    final env = (await tester.runAsync(makeEnv))!;
    final c = await pumpApp(tester, env);
    c.read(routerProvider).go('/parent');
    await settle(tester);
    expect(find.text('Enter the parent PIN'), findsOneWidget);
    expect(find.text('Parent dashboard'), findsNothing);

    await tester.enterText(find.byType(TextField), '9999');
    await tester.tap(find.text('Unlock'));
    await settle(tester);
    expect(find.text('Parent dashboard'), findsNothing);

    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.text('Unlock'));
    await settle(tester);
    expect(find.text('Parent dashboard'), findsOneWidget);
  });

  testWidgets('quiz: wrong answer gives a gentle retry, right answer records progress and a star', (tester) async {
    final env = (await tester.runAsync(makeEnv))!;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final container = env.container();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: QuizRunner(
            module: Modules.vocabulary,
            lessonId: 'test',
            title: 'Test quiz',
            celebrate: false,
            items: const [
              QuizItem(id: 'q1', prompt: 'Which one is a fruit?', options: [QuizOption('apple', emoji: '🍎'), QuizOption('car', emoji: '🚗')], answer: 0),
              QuizItem(id: 'q2', prompt: 'Which one is an animal?', options: [QuizOption('cat', emoji: '🐱'), QuizOption('pen', emoji: '🖊️')], answer: 0),
            ],
          ),
        ),
      ),
    ));
    await settle(tester, 1);
    expect(find.text('Which one is a fruit?'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('car'));
    await settle(tester, 1);
    expect(find.text('Good try! Look again and choose another one.'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('apple'));
    await settle(tester, 4);
    expect(find.text('Which one is an animal?'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('cat'));
    await settle(tester, 4);

    final stars = await tester.runAsync(() => container.read(rewardsRepoProvider).totalStars());
    expect(stars, greaterThan(0), reason: 'first-try correct answer earns a star');
    final stats = (await tester.runAsync(() => container.read(progressRepoProvider).moduleStats()))!;
    expect(stats[Modules.vocabulary]!.attempts, greaterThanOrEqualTo(2));
  });

  testWidgets('AI classroom: microphone denied falls back to typing with a clear message', (tester) async {
    final env = (await tester.runAsync(() => makeEnv(speech: FakeSpeechService(state: MicState.denied))))!;
    final c = await pumpApp(tester, env);
    c.read(routerProvider).go('/teacher/session/newWords');
    await settle(tester);
    expect(find.text('📚 Practice teacher (offline lessons)'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Tap to speak'));
    await settle(tester);
    expect(find.text(micStateMessage(MicState.denied)), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);
  });

  testWidgets('AI classroom: live AI failure falls back to the offline teacher and says so', (tester) async {
    final env = (await tester.runAsync(makeEnv))!;
    env.online = true;
    env.httpClient = MockClient((_) async => http.Response('{}', 503));
    final settings = onboardedSettings().copyWith(onlineAiEnabled: true, backendUrl: 'https://buddy.example', backendToken: 'tok');
    final c = await pumpApp(tester, env, settings: settings);
    c.read(routerProvider).go('/teacher/session/newWords');
    await settle(tester, 4);
    expect(find.text('The live teacher had a problem. Using offline lessons now.'), findsOneWidget);
    expect(find.text('📚 Practice teacher (offline lessons)'), findsOneWidget);
    expect(find.text('🟢 Live AI teacher (online)'), findsNothing);
  });

  testWidgets('AI classroom: phone offline uses offline lessons without calling the backend', (tester) async {
    final env = (await tester.runAsync(makeEnv))!;
    var calls = 0;
    env.httpClient = MockClient((_) async {
      calls++;
      return http.Response('{}', 200);
    });
    final settings = onboardedSettings().copyWith(onlineAiEnabled: true, backendUrl: 'https://buddy.example', backendToken: 'tok');
    final c = await pumpApp(tester, env, settings: settings);
    c.read(routerProvider).go('/teacher/session/newWords');
    await settle(tester, 4);
    expect(find.text('You are offline, so Buddy will teach with offline lessons today.'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('Marathi text renders with the Devanagari font and Marathi locale', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: MarathiText('सफरचंद'))));
    final t = tester.widget<Text>(find.text('सफरचंद'));
    expect(t.locale, const Locale('mr', 'IN'));
    expect(t.style!.fontFamily, 'NotoSansDevanagari');
  });

  testWidgets('accessibility: home screen meets tap-target and label guidelines', (tester) async {
    final env = (await tester.runAsync(makeEnv))!;
    final handle = tester.ensureSemantics();
    await pumpApp(tester, env);
    await settle(tester, 2);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('small phone with large text: home and learn screens do not overflow', (tester) async {
    final env = (await tester.runAsync(makeEnv))!;
    final c = await pumpApp(tester, env);
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final r in ['/home', '/learn', '/rewards', '/profile', '/games', '/learn/grammar', '/learn/writing']) {
      c.read(routerProvider).go(r);
      await settle(tester, 2);
      expect(tester.takeException(), isNull, reason: r);
    }
  });

  testWidgets('Say it in English: Marathi speech is translated, spoken, and repeating it earns a star', (tester) async {
    final speech = FakeSpeechService(queue: [
      const SpeechResult('मी बाबांबरोबर बाजारात गेलो', 0.9),
      const SpeechResult('I went to the market with my father', 0.9),
    ]);
    final env = (await tester.runAsync(() => makeEnv(speech: speech)))!;
    final c = await pumpApp(tester, env);
    c.read(routerProvider).go('/learn/translate');
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('मराठीत बोल'));
    await settle(tester, 4);
    expect(speech.requestedLocales.first, 'mr_IN');
    expect(find.text('I went to the market with my father.'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('📱 Translated on this phone (may not be perfect)'), 200, scrollable: find.byType(Scrollable).last);
    await tester.scrollUntilVisible(find.bySemanticsLabel('Tap to speak'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.bySemanticsLabel('Tap to speak'));
    await settle(tester, 4);
    expect(speech.requestedLocales.last, 'en_IN');
    expect(find.text('Wonderful! You said it in English!'), findsOneWidget);
    final stars = await tester.runAsync(() => c.read(rewardsRepoProvider).totalStars());
    expect(stars, greaterThan(0));
  });

  testWidgets('Say it in English: English-only recognition result asks for Marathi and offers typing; translator download prompt', (tester) async {
    final speech = FakeSpeechService(queue: [const SpeechResult('me shalet gelo', 0.8)]);
    final env = (await tester.runAsync(() => makeEnv(speech: speech)))!;
    env.deviceTranslation = FakeDeviceTranslation(ready: false);
    final c = await pumpApp(tester, env);
    c.read(routerProvider).go('/learn/translate');
    await settle(tester);
    expect(find.textContaining('cannot listen'), findsNothing);
    expect(find.byType(StarCount), findsOneWidget, reason: 'only one star counter in the app bar');
    // Translator not downloaded yet: offered up front, before the child speaks.
    expect(find.text('Download translator'), findsOneWidget);
    await tester.tap(find.text('Not now (type instead)'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('मराठीत बोल'));
    await settle(tester, 3);
    expect(speech.requestedLocales, ['mr_IN']);
    expect(find.textContaining('in English letters'), findsOneWidget);
    await tester.scrollUntilVisible(find.byType(TextField), 200, scrollable: find.byType(Scrollable).last);
    await tester.enterText(find.byType(TextField), 'मी शाळेत गेलो');
    await tester.tap(find.byTooltip('Send'));
    await settle(tester, 3);
    expect(find.text('Download translator'), findsOneWidget);
    await tester.tap(find.text('Download translator'));
    await settle(tester, 4);
    expect(find.text('I went to the market with my father.'), findsOneWidget);
  });

  test('settings type used in tests compiles', () => expect(const AppSettings().onboarded, isFalse));
}
