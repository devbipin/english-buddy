import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:english_buddy/core/models/content_models.dart';
import 'package:english_buddy/core/services/ai/cloud_teacher.dart';
import 'package:english_buddy/core/services/ai/offline_teacher.dart';
import 'package:english_buddy/core/services/ai/response_validator.dart';
import 'package:english_buddy/core/services/ai/teacher_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers.dart';

Map<String, dynamic> wire([Map<String, dynamic> p = const {}]) => {
      'teacherSpeech': 'Hello {child}! What is this?',
      'marathiExplanation': 'हे काय आहे?',
      'activityType': 'question',
      'question': 'What is this?',
      'expectedAnswer': 'apple',
      'hint': 'It is red.',
      'illustration': 'emoji:🍎',
      'feedback': 'none',
      'nextAction': 'wait_for_answer',
      'vocabWordId': null,
      ...p,
    };

void main() {
  late LearningContent content;
  setUpAll(() async => content = await loadContent());

  group('TeacherResponseValidator', () {
    test('accepts a well-formed response', () {
      final r = TeacherResponseValidator(content).validateJson(wire());
      expect(r.ok, isTrue);
      expect(r.turn!.activity, ActivityType.question);
    });
    test('rejects malformed responses', () {
      final v = TeacherResponseValidator(content);
      expect(v.validateJson('text').ok, isFalse);
      expect(v.validateJson(wire({'teacherSpeech': ''})).ok, isFalse);
      expect(v.validateJson(wire({'activityType': 'dance'})).ok, isFalse);
      expect(v.validateJson(wire({'hint': 5})).ok, isFalse);
    });
    test('blocks unsafe words, links and contact details', () {
      final v = TeacherResponseValidator(content);
      expect(v.validateJson(wire({'teacherSpeech': 'Go to www.site.com'})).ok, isFalse);
      expect(v.validateJson(wire({'hint': 'call 9876543210'})).ok, isFalse);
      expect(v.validateJson(wire({'teacherSpeech': 'You are stupid'})).ok, isFalse);
      expect(v.validateJson(wire({'teacherSpeech': 'What is your home address?'})).ok, isFalse);
    });
    test('truncates very long speech, drops unknown vocab ids and Marathi when disabled', () {
      final r = TeacherResponseValidator(content, marathiEnabled: false)
          .validateJson(wire({'teacherSpeech': 'a ' * 400, 'vocabWordId': 'not_a_word', 'illustration': 'word:not_a_word'}));
      expect(r.ok, isTrue);
      expect(r.turn!.speech.length, lessThanOrEqualTo(TeacherResponseValidator.maxSpeech + 1));
      expect(r.turn!.vocabWordId, isNull);
      expect(r.turn!.illustration, isNull);
      expect(r.turn!.marathi, isNull);
    });
  });

  group('CloudTeacherEngine', () {
    const cfg = SessionConfig(mode: SessionMode.newWords, childName: 'Ayan');

    test('sends minimal, redacted context with the device token and personalises the reply', () async {
      late http.Request sent;
      final client = MockClient((req) async {
        sent = req;
        return http.Response.bytes(utf8.encode(jsonEncode(wire())), 200, headers: {'content-type': 'application/json'});
      });
      final engine = CloudTeacherEngine(baseUrl: 'https://buddy.example/', deviceToken: 'tok123', content: content, client: client);
      final t = await engine.start(cfg);
      expect(t.speech, 'Hello Ayan! What is this?');
      expect(t.source, TeacherSource.cloud);
      expect(sent.url.toString(), 'https://buddy.example/v1/teacher/turn');
      expect(sent.headers['authorization'], 'Bearer tok123');
      await engine.respond('My name is Ayan and it is apple', history: const [TranscriptLine(false, 'I am Ayan')]);
      final body = jsonDecode(sent.body) as Map<String, dynamic>;
      expect(body['studentText'], isNot(contains('Ayan')));
      expect(body['studentText'], contains('{child}'));
      expect(jsonEncode(body['history']), isNot(contains('Ayan')));
      expect(body.keys.toSet(), {'mode', 'phase', 'action', 'studentText', 'history', 'difficulty', 'marathiEnabled', 'glossary'});
      expect(body['mode'], 'new_words');
    });

    Future<String> kindFor(MockClient client, {Duration timeout = const Duration(seconds: 5)}) async {
      final engine = CloudTeacherEngine(baseUrl: 'https://b.example', deviceToken: 't', content: content, client: client, timeout: timeout);
      try {
        await engine.start(cfg);
        return 'none';
      } on CloudTeacherException catch (e) {
        return e.kind;
      }
    }

    test('maps errors so the app can fall back to the offline teacher', () async {
      expect(await kindFor(MockClient((_) async => http.Response('{}', 429))), 'rate_limited');
      expect(await kindFor(MockClient((_) async => http.Response('{}', 401))), 'auth');
      expect(await kindFor(MockClient((_) async => http.Response('{}', 503))), 'server');
      expect(await kindFor(MockClient((_) async => http.Response('not json', 200))), 'invalid_response');
      expect(await kindFor(MockClient((_) async => http.Response.bytes(utf8.encode(jsonEncode(wire({'activityType': 'x'}))), 200))), 'invalid_response');
      expect(await kindFor(MockClient((_) async => throw http.ClientException('no network'))), 'offline');
      expect(
        await kindFor(MockClient((_) => Completer<http.Response>().future), timeout: const Duration(milliseconds: 50)),
        'timeout',
      );
    });
  });

  group('OfflineTeacherEngine (demo mode)', () {
    for (final mode in SessionMode.values) {
      test('${mode.name}: a full session with correct answers ends in a revision goodbye', () async {
        final e = OfflineTeacherEngine(content, random: Random(1));
        var t = await e.start(SessionConfig(mode: mode, childName: 'Ayan'));
        expect(t.source, TeacherSource.offline);
        expect(t.speech, contains('Ayan'));
        var answered = 0;
        for (var i = 0; i < 40 && t.next != NextAction.endSession; i++) {
          expect(t.expectedAnswer, isNotNull, reason: t.speech);
          t = await e.respond(t.expectedAnswer!.split('|').first);
          answered++;
          // Every answer is correct; the last one is acknowledged inside the goodbye turn.
          if (t.next != NextAction.endSession) expect(t.feedback, Feedback.correct, reason: t.speech);
        }
        expect(t.next, NextAction.endSession);
        expect(t.activity, ActivityType.goodbye);
        expect(answered, greaterThanOrEqualTo(4));
        final results = e.drainResults();
        expect(results.length, answered);
        expect(results.every((r) => r.correct), isTrue);
      });
    }

    test('silence asks to repeat instead of marking wrong', () async {
      final e = OfflineTeacherEngine(content, random: Random(2));
      await e.start(const SessionConfig(mode: SessionMode.newWords, childName: 'Ayan'));
      final t = await e.respond('   ');
      expect(t.feedback, Feedback.needsRepeat);
    });

    test('hint, Marathi help and skip', () async {
      final e = OfflineTeacherEngine(content, random: Random(3));
      await e.start(const SessionConfig(mode: SessionMode.newWords, childName: 'Ayan'));
      expect((await e.respond('', action: StudentAction.hint)).speech, startsWith('Here is a hint'));
      final mr = await e.respond('', action: StudentAction.explainMarathi);
      expect(mr.marathi, isNotNull);
      final skipped = await e.respond('', action: StudentAction.skip);
      expect(skipped.feedback, Feedback.incorrect);
    });

    test('no Marathi when Marathi support is off', () async {
      final e = OfflineTeacherEngine(content, random: Random(4));
      await e.start(const SessionConfig(mode: SessionMode.newWords, childName: 'Ayan', marathiEnabled: false));
      final mr = await e.respond('', action: StudentAction.explainMarathi);
      expect(mr.marathi, isNull);
    });
  });
}
