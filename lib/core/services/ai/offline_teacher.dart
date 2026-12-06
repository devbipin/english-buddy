import 'dart:math';

import '../../models/content_models.dart';
import '../../utils/text_match.dart';
import 'teacher_models.dart';

enum _Kind { nameWord, repeatSentence, question, phonicsBlend, firstSound, grammarChoice, speakingTurn }

class _Task {
  final _Kind kind;
  final String prompt; // what Buddy says to ask
  final String question; // short caption
  final List<String> accepted;
  final List<List<String>>? groups;
  final String model; // the correct answer to model
  final String hint;
  final String? marathi;
  final String? illustration;
  final String? vocabId;
  final String itemId;
  int attempts = 0;
  _Task(this.kind, {required this.prompt, required this.question, required this.accepted, required this.model, required this.hint, required this.itemId, this.groups, this.marathi, this.illustration, this.vocabId});
}

/// Offline practice teacher: predefined lesson content with responsive, rule-based feedback.
/// Clearly labelled in the UI as "Practice teacher (offline)", distinct from the live AI teacher.
class OfflineTeacherEngine implements TeacherEngine {
  final LearningContent content;
  final Random _r;
  final List<String> Function() weakWordIds;
  final Set<String> disabledTopics;
  OfflineTeacherEngine(this.content, {Random? random, List<String> Function()? weakWordIds, this.disabledTopics = const {}})
      : _r = random ?? Random(),
        weakWordIds = weakWordIds ?? (() => const []);

  late SessionConfig _cfg;
  final List<_Task> _queue = [];
  final List<String> _learned = [];
  final _results = <({String itemId, bool correct})>[];
  _Task? _cur;
  TeacherTurn? _last;
  int _streak = 0, _wrongStreak = 0, _level = 1, _done = 0;
  static const _sessionTasks = 10;

  static const _praise = ['Excellent!', 'Great job!', 'Wonderful!', 'Super!', 'Well done!', 'You are a star!', 'Fantastic!'];
  static const _tryPraise = ['Good try!', 'Nice effort!', 'Almost there!', 'You are improving!'];
  String _pick(List<String> l) => l[_r.nextInt(l.length)];

  @override
  TeacherSource get source => TeacherSource.offline;

  bool _isNounCategory(String c) =>
      const {'fruits', 'vegetables', 'animals', 'birds', 'school', 'household', 'clothes', 'transport', 'body', 'nature', 'food'}.contains(c);

  static String article(String word) => RegExp(r'^(a|e|i|o|u|hour|honest)', caseSensitive: false).hasMatch(word) &&
          !RegExp(r'^(uni|use|one)', caseSensitive: false).hasMatch(word)
      ? 'an'
      : 'a';

  List<VocabCategory> get _cats => content.categories.where((c) => !disabledTopics.contains(c.id)).toList();

  _Task _nameTask(VocabWord w) => _Task(
        _Kind.nameWord,
        prompt: 'Look at this picture. Can you tell me what this is?',
        question: 'What is this?',
        accepted: [w.word, if (w.word.endsWith('s')) w.word.substring(0, w.word.length - 1)],
        model: w.word,
        hint: 'It starts with "${w.word[0].toUpperCase()}". It has ${w.syllables.length} part${w.syllables.length > 1 ? 's' : ''}: ${w.syllables.join(' - ')}.',
        marathi: 'हे "${w.marathi}" आहे. इंग्रजीत याला "${w.word}" म्हणतात.',
        illustration: 'word:${w.id}',
        vocabId: w.id,
        itemId: 'word:${w.id}',
      );

  _Task _sentenceTask(VocabWord w) {
    final s = _isNounCategory(w.category) && w.isSingleWord ? 'This is ${article(w.word)} ${w.word}.' : w.sentence;
    return _Task(
      _Kind.repeatSentence,
      prompt: 'Now repeat after me: $s',
      question: 'Say: $s',
      accepted: [s],
      model: s,
      hint: 'Say it slowly, word by word: ${s.replaceAll(RegExp(r'[.!?]'), '').split(' ').join(' ... ')}',
      marathi: _isNounCategory(w.category) && w.isSingleWord ? 'हे ${w.marathi} आहे. आता इंग्रजीत म्हणा: $s' : '${w.marathiSentence} आता इंग्रजीत म्हणा: $s',
      illustration: 'word:${w.id}',
      vocabId: w.id,
      itemId: 'sentence:${w.id}',
    );
  }

  void _build() {
    _queue.clear();
    final m = _cfg.mode;
    if (m == SessionMode.newWords || m == SessionMode.teachEnglish || m == SessionMode.revise || m == SessionMode.questions) {
      List<VocabWord> words;
      if (m == SessionMode.revise) {
        words = weakWordIds().map((id) => content.wordById[id]).whereType<VocabWord>().take(6).toList();
        if (words.isEmpty) words = (List.of(content.words)..shuffle(_r)).take(6).toList();
      } else {
        final cats = _cats.isEmpty ? content.categories : _cats;
        final cat = cats[_r.nextInt(cats.length)];
        words = (content.wordsIn(cat.id).where((w) => w.emoji.isNotEmpty).toList()..shuffle(_r)).take(6).toList();
      }
      for (final w in words) {
        _queue.add(_nameTask(w));
        if (m != SessionMode.questions) _queue.add(_sentenceTask(w));
      }
      if (m == SessionMode.questions || m == SessionMode.teachEnglish) {
        final opp = content.grammar.firstWhere((g) => g.id == 'opposites');
        for (final it in (List.of(opp.exercise)..shuffle(_r)).take(2)) {
          _queue.insert(min(_queue.length, 2 + _r.nextInt(4)), _grammarTask(opp, it));
        }
      }
    } else if (m == SessionMode.story) {
      final lvl = (_cfg.difficulty + 1).clamp(1, 5);
      final pool = content.stories.where((s) => s.level == lvl).toList();
      final st = pool[_r.nextInt(pool.length)];
      for (final s in st.sentences.take(4)) {
        _queue.add(_Task(_Kind.repeatSentence,
            prompt: 'Read with me: $s', question: s, accepted: [s], model: s,
            hint: 'Read slowly, one word at a time.', illustration: 'story:${st.id}', itemId: 'story_line:${st.id}'));
      }
      for (final q in st.questions) {
        _queue.add(_Task(_Kind.question,
            prompt: q.question, question: q.question, accepted: q.answers, model: q.answers.first,
            hint: 'Think about the story: ${st.text.split('.').first}.', illustration: 'story:${st.id}', itemId: 'story_q:${st.id}'));
      }
    } else if (m == SessionMode.phonics) {
      final levels = content.phonics.where((p) => p.level >= 2 && p.level <= 2 + _cfg.difficulty + 1).toList();
      final words = levels.expand((l) => l.words).toList()..shuffle(_r);
      for (final w in words.take(5)) {
        _queue.add(_Task(_Kind.phonicsBlend,
            prompt: 'Listen to the sounds: ${w.segments.join(' ... ')}. What word do they make?',
            question: w.segments.join(' - '), accepted: [w.word], model: w.word,
            hint: 'Blend the sounds together quickly: ${w.segments.join('')}. It is a picture of ${w.emoji}.',
            illustration: 'emoji:${w.emoji}', itemId: 'phonics:${w.word}'));
        _queue.add(_Task(_Kind.firstSound,
            prompt: 'What is the first sound in ${w.word}?', question: 'First sound in "${w.word}"?',
            accepted: [w.segments.first, ...?_letterNames[w.segments.first]], model: w.segments.first,
            hint: 'Say ${w.word} slowly. Listen to the very beginning.', illustration: 'emoji:${w.emoji}', itemId: 'phonics_first:${w.word}'));
      }
    } else if (m == SessionMode.grammar) {
      final lessons = List.of(content.grammar)..shuffle(_r);
      for (final g in lessons.take(3)) {
        for (final it in (List.of(g.exercise)..shuffle(_r)).take(2)) {
          _queue.add(_grammarTask(g, it));
        }
      }
    } else if (m == SessionMode.speaking) {
      final sc = content.scenarios[_r.nextInt(content.scenarios.length)];
      for (final t in sc.turns) {
        final model = t.model.replaceAll('{name}', _cfg.childName);
        _queue.add(_Task(_Kind.speakingTurn,
            prompt: t.prompt, question: t.prompt, accepted: const [], groups: t.expected, model: model,
            hint: 'You can say: $model', marathi: t.marathiHint, illustration: 'emoji:${sc.emoji}', itemId: 'speak:${sc.id}'));
      }
      for (final p in (List.of(content.marathiToEnglish)..shuffle(_r)).take(2)) {
        _queue.add(_Task(_Kind.repeatSentence,
            prompt: 'How do we say this in English? ${p.marathi}', question: p.marathi, accepted: [p.english], model: p.english,
            hint: 'It starts with: ${p.english.split(' ').take(2).join(' ')} ...', marathi: p.marathi, itemId: 'mr2en:${p.english}'));
      }
    }
  }

  static const _letterNames = {
    'c': ['k', 'see', 'kuh'], 'b': ['bee', 'buh'], 'd': ['dee', 'duh'], 'p': ['pee', 'puh'], 't': ['tee', 'tuh'],
    's': ['ess', 'sss'], 'h': ['aitch', 'huh'], 'm': ['em', 'mmm'], 'f': ['eff', 'fff'], 'r': ['are', 'ruh'],
    'l': ['el', 'lll'], 'g': ['gee', 'guh'], 'w': ['double u', 'wuh'], 'n': ['en', 'nnn'], 'sh': ['shh'], 'ch': ['chuh'],
  };

  _Task _grammarTask(GrammarLesson g, GrammarItem it) {
    final spoken = it.prompt.replaceAll('___', 'blank');
    return _Task(_Kind.grammarChoice,
        prompt: '$spoken Is it ${it.options.join(', or ')}?',
        question: '${it.prompt}  (${it.options.join(' / ')})',
        accepted: [it.answer], model: it.answer,
        hint: g.explanation, marathi: g.marathiExplanation, illustration: 'emoji:${g.examples.first.emoji}', itemId: 'grammar:${g.id}');
  }

  TeacherTurn _ask(_Task t, {String prefix = '', Feedback fb = Feedback.none}) {
    _cur = t;
    final turn = TeacherTurn(
      speech: '$prefix${prefix.isEmpty ? '' : ' '}${t.prompt}'.trim(),
      activity: switch (t.kind) {
        _Kind.repeatSentence || _Kind.speakingTurn => ActivityType.repeatAfterMe,
        _Kind.phonicsBlend || _Kind.firstSound => ActivityType.phonics,
        _Kind.grammarChoice => ActivityType.quiz,
        _ => ActivityType.question,
      },
      question: t.question,
      expectedAnswer: t.model,
      hint: t.hint,
      illustration: t.illustration,
      vocabWordId: t.vocabId,
      feedback: fb,
      next: NextAction.waitForAnswer,
    );
    _last = turn;
    return turn;
  }

  @override
  Future<TeacherTurn> start(SessionConfig config) async {
    _cfg = config;
    _level = config.difficulty;
    _done = 0;
    _learned.clear();
    _build();
    final intro = switch (config.mode) {
      SessionMode.story => 'Hello, ${config.childName}! Today we will read a story together.',
      SessionMode.phonics => 'Hello, ${config.childName}! Let us play with sounds today.',
      SessionMode.grammar => 'Hello, ${config.childName}! Let us practise some grammar.',
      SessionMode.speaking => 'Hello, ${config.childName}! Let us talk in English. Answer in a full sentence if you can.',
      SessionMode.revise => 'Hello, ${config.childName}! Let us revise words you practised before.',
      _ => 'Hello, ${config.childName}! Today we are going to learn new words.',
    };
    return _ask(_queue.removeAt(0), prefix: intro);
  }

  bool _check(_Task t, String text) {
    switch (t.kind) {
      case _Kind.speakingTurn:
        return TextMatch.matchesGroups(text, t.groups ?? const []);
      case _Kind.repeatSentence:
        return ReadingAligner.assess(t.model, text).accuracy >= 0.85;
      case _Kind.firstSound:
        final n = TextMatch.normalize(text);
        return t.accepted.any((a) => n == a || n.startsWith('$a ') || TextMatch.containsPhrase(text, a));
      default:
        return TextMatch.matchesAny(text, t.accepted);
    }
  }

  @override
  Future<TeacherTurn> respond(String studentText, {StudentAction action = StudentAction.answer, List<TranscriptLine> history = const []}) async {
    final t = _cur;
    if (t == null) return finish();
    switch (action) {
      case StudentAction.repeat:
        return _last!;
      case StudentAction.hint:
        return _last = _ask(t, prefix: 'Here is a hint. ${t.hint}').copyWith(speech: 'Here is a hint. ${t.hint}');
      case StudentAction.explainMarathi:
        final mr = _cfg.marathiEnabled ? (t.marathi ?? 'चित्र नीट बघ आणि इंग्रजीत उत्तर दे.') : null;
        return _last = TeacherTurn(
            speech: mr == null ? 'Let me say it simply. ${t.hint}' : 'Let me explain in Marathi.',
            marathi: mr, activity: ActivityType.explanation, question: t.question, expectedAnswer: t.model,
            hint: t.hint, illustration: t.illustration, vocabWordId: t.vocabId);
      case StudentAction.skip:
        _results.add((itemId: t.itemId, correct: false));
        return _advance('That is okay! The answer is: ${t.model}.', Feedback.incorrect);
      case StudentAction.answer:
        break;
    }
    if (studentText.trim().isEmpty) {
      return _last = TeacherTurn(
          speech: 'I could not hear you clearly. Please say it again, a little louder.',
          activity: ActivityType.question, question: t.question, expectedAnswer: t.model, hint: t.hint,
          illustration: t.illustration, vocabWordId: t.vocabId, feedback: Feedback.needsRepeat);
    }
    t.attempts++;
    if (_check(t, studentText)) {
      _results.add((itemId: t.itemId, correct: t.attempts == 1));
      _streak++;
      _wrongStreak = 0;
      if (_streak >= 3 && _level < 3) {
        _level++;
        _streak = 0;
      }
      var extra = '';
      if (t.vocabId != null && t.kind == _Kind.nameWord) {
        final w = content.wordById[t.vocabId]!;
        if (!_learned.contains(w.word)) _learned.add(w.word);
        extra = _cfg.marathiEnabled ? ' ${_cap(w.word)} means ${w.marathi} in Marathi.' : ' ${w.sentence}';
      } else if (t.kind == _Kind.speakingTurn) {
        extra = ' You can also say: ${t.model}';
      }
      return _advance('${_pick(_praise)}$extra', Feedback.correct,
          marathi: t.vocabId != null && _cfg.marathiEnabled && t.kind == _Kind.nameWord ? content.wordById[t.vocabId]!.marathi : null);
    }
    _streak = 0;
    _wrongStreak++;
    if (t.kind == _Kind.repeatSentence || t.kind == _Kind.speakingTurn) {
      final diff = t.kind == _Kind.repeatSentence ? TextMatch.firstDifference(studentText, t.model) : null;
      if (t.attempts < 2) {
        final tip = diff != null ? ' Listen for the word "$diff".' : '';
        return _last = TeacherTurn(
            speech: '${_pick(_tryPraise)} We say: "${t.model}".$tip Let us say it together.',
            activity: ActivityType.repeatAfterMe, question: t.question, expectedAnswer: t.model, hint: t.hint,
            illustration: t.illustration, vocabWordId: t.vocabId, feedback: Feedback.almost,
            marathi: _wrongStreak >= 2 && _cfg.marathiEnabled ? t.marathi : null);
      }
      _results.add((itemId: t.itemId, correct: false));
      return _advance('Very good effort! Keep practising: "${t.model}".', Feedback.almost);
    }
    if (t.attempts < 2) {
      return _last = TeacherTurn(
          speech: '${_pick(_tryPraise)} Here is a hint: ${t.hint} Try again!',
          activity: ActivityType.question, question: t.question, expectedAnswer: t.model, hint: t.hint,
          illustration: t.illustration, vocabWordId: t.vocabId, feedback: Feedback.incorrect,
          marathi: _wrongStreak >= 2 && _cfg.marathiEnabled ? t.marathi : null);
    }
    _results.add((itemId: t.itemId, correct: false));
    if (t.vocabId != null && t.kind == _Kind.nameWord && !_learned.contains(t.model)) _learned.add(t.model);
    return _advance('Good try! The answer is "${t.model}". Let us remember it together.', Feedback.incorrect,
        marathi: _cfg.marathiEnabled ? t.marathi : null);
  }

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  Future<TeacherTurn> _advance(String feedbackText, Feedback fb, {String? marathi}) async {
    _done++;
    if (_queue.isEmpty || _done >= _sessionTasks + (_level - 1) * 2) return _revision(feedbackText);
    final next = _queue.removeAt(0);
    final turn = _ask(next, prefix: feedbackText, fb: fb);
    return _last = TeacherTurn(
      speech: turn.speech,
      marathi: marathi,
      activity: turn.activity,
      question: turn.question,
      expectedAnswer: turn.expectedAnswer,
      hint: turn.hint,
      illustration: turn.illustration,
      vocabWordId: turn.vocabWordId,
      feedback: fb,
    );
  }

  TeacherTurn _revision(String prefix) {
    _cur = null;
    final words = _learned.take(6).join(', ');
    final rev = words.isEmpty ? 'You practised so well today.' : 'Let us revise. Today we practised: $words.';
    return _last = TeacherTurn(
        speech: '$prefix $rev You worked very hard, ${_cfg.childName}. I am proud of you! See you next time.',
        activity: ActivityType.goodbye, next: NextAction.endSession, illustration: 'emoji:🎉');
  }

  @override
  Future<TeacherTurn> finish() async => _revision('');

  @override
  List<({String itemId, bool correct})> drainResults() {
    final r = List.of(_results);
    _results.clear();
    return r;
  }
}
