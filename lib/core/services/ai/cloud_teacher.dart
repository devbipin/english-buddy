import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../../models/content_models.dart';
import 'response_validator.dart';
import 'teacher_models.dart';

class CloudTeacherException implements Exception {
  final String kind; // offline, timeout, rate_limited, auth, server, invalid_response, limit_reached
  final String message;
  CloudTeacherException(this.kind, this.message);
  @override
  String toString() => 'CloudTeacherException($kind): $message';
}

/// Talks to the English Buddy backend, which holds the AI provider key.
/// The app never contains a cloud AI key. Only minimal lesson context is sent:
/// no recordings, no surname, no location; the child's name is replaced by a placeholder.
class CloudTeacherEngine implements TeacherEngine {
  final String baseUrl;
  final String deviceToken;
  final LearningContent content;
  final http.Client client;
  final List<String> Function() weakWordIds;
  final Duration timeout;
  late SessionConfig _config;
  late TeacherResponseValidator _validator;
  final _results = <({String itemId, bool correct})>[];
  TeacherTurn? _last;
  final List<String> _topicWords = [];

  CloudTeacherEngine({
    required this.baseUrl,
    required this.deviceToken,
    required this.content,
    http.Client? client,
    List<String> Function()? weakWordIds,
    this.timeout = const Duration(seconds: 20),
  })  : client = client ?? http.Client(),
        weakWordIds = weakWordIds ?? (() => const []);

  @override
  TeacherSource get source => TeacherSource.cloud;

  String _redact(String s) => s.replaceAll(RegExp(RegExp.escape(_config.childName), caseSensitive: false), '{child}');
  String _personalise(String s) => s.replaceAll('{child}', _config.childName);

  List<Map<String, String>> _glossary() {
    final ids = <String>{...weakWordIds().take(10), ..._topicWords};
    return ids
        .map((id) => content.wordById[id])
        .whereType<VocabWord>()
        .map((w) => {'id': w.id, 'word': w.word, 'marathi': w.marathi, 'sentence': w.sentence})
        .toList();
  }

  Future<TeacherTurn> _call(String phase, {String studentText = '', StudentAction action = StudentAction.answer, List<TranscriptLine> history = const []}) async {
    final uri = Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}/v1/teacher/turn');
    final body = jsonEncode({
      'mode': _config.mode.wire,
      'phase': phase,
      'action': action.name,
      'studentText': _redact(studentText).trim(),
      'history': history.reversed.take(10).toList().reversed.map((l) => {...l.toJson(), 'text': _redact(l.text)}).toList(),
      'difficulty': _config.difficulty,
      'marathiEnabled': _config.marathiEnabled,
      'glossary': _glossary(),
    });
    http.Response res;
    try {
      res = await client
          .post(uri, headers: {'content-type': 'application/json', 'authorization': 'Bearer $deviceToken'}, body: body)
          .timeout(timeout);
    } on TimeoutException {
      throw CloudTeacherException('timeout', 'Buddy is taking too long to answer.');
    } catch (e) {
      throw CloudTeacherException('offline', 'Could not reach the AI teacher.');
    }
    switch (res.statusCode) {
      case 200:
        break;
      case 401:
      case 403:
        throw CloudTeacherException('auth', 'The AI teacher setup needs a parent to check it.');
      case 429:
        throw CloudTeacherException('rate_limited', 'Buddy needs a short rest.');
      default:
        throw CloudTeacherException('server', 'The AI teacher is not available right now (${res.statusCode}).');
    }
    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw CloudTeacherException('invalid_response', 'The AI response could not be read.');
    }
    final v = _validator.validateJson(decoded);
    if (!v.ok) throw CloudTeacherException('invalid_response', v.errors.join('; '));
    final t = v.turn!;
    final turn = t.copyWith(
      speech: _personalise(t.speech),
      marathi: t.marathi == null ? null : _personalise(t.marathi!),
    );
    if (turn.feedback == Feedback.correct || turn.feedback == Feedback.incorrect || turn.feedback == Feedback.almost) {
      _results.add((itemId: turn.vocabWordId != null ? 'word:${turn.vocabWordId}' : 'ai:${_last?.question ?? _config.mode.wire}', correct: turn.feedback == Feedback.correct));
    }
    _last = turn;
    return turn;
  }

  @override
  Future<TeacherTurn> start(SessionConfig config) {
    _config = config;
    _validator = TeacherResponseValidator(content, marathiEnabled: config.marathiEnabled);
    final r = Random();
    final cats = content.categories;
    final cat = cats[r.nextInt(cats.length)];
    _topicWords
      ..clear()
      ..addAll((content.wordsIn(cat.id)..shuffle(r)).take(12).map((w) => w.id));
    return _call('start');
  }

  @override
  Future<TeacherTurn> respond(String studentText, {StudentAction action = StudentAction.answer, List<TranscriptLine> history = const []}) =>
      _call('turn', studentText: studentText, action: action, history: history);

  @override
  Future<TeacherTurn> finish() => _call('finish');

  @override
  List<({String itemId, bool correct})> drainResults() {
    final r = List.of(_results);
    _results.clear();
    return r;
  }
}
