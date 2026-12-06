/// Structured teacher turn shared by the offline teacher and the cloud AI teacher.
enum ActivityType { greeting, question, repeatAfterMe, explanation, story, phonics, quiz, revision, goodbye }

enum Feedback { none, correct, almost, incorrect, needsRepeat }

enum NextAction { waitForAnswer, proceed, endSession }

enum TeacherSource { offline, cloud }

enum SessionMode {
  teachEnglish('Teach me English', '🦉', 'teach_english'),
  newWords('Teach me new words', '🍎', 'new_words'),
  speaking('Practise speaking with me', '🎤', 'speaking'),
  story('Read a story with me', '📖', 'story'),
  phonics('Teach me phonics', '🔤', 'phonics'),
  questions('Ask me questions', '❓', 'questions'),
  grammar('Help me with grammar', '✏️', 'grammar'),
  revise('Revise my previous lessons', '🔁', 'revise');

  final String label, emoji, wire;
  const SessionMode(this.label, this.emoji, this.wire);
}

T _enum<T extends Enum>(List<T> values, String? wire, Map<String, T> map) => map[wire] ?? values.first;

class TeacherTurn {
  final String speech;
  final String? marathi;
  final ActivityType activity;
  final String? question;
  final String? expectedAnswer;
  final String? hint;
  /// `word:vocabId`, `emoji:🍎` or `story:storyId`
  final String? illustration;
  final Feedback feedback;
  final NextAction next;
  final String? vocabWordId;
  final TeacherSource source;

  const TeacherTurn({
    required this.speech,
    this.marathi,
    this.activity = ActivityType.question,
    this.question,
    this.expectedAnswer,
    this.hint,
    this.illustration,
    this.feedback = Feedback.none,
    this.next = NextAction.waitForAnswer,
    this.vocabWordId,
    this.source = TeacherSource.offline,
  });

  static const activityWire = {
    'greeting': ActivityType.greeting,
    'question': ActivityType.question,
    'repeat_after_me': ActivityType.repeatAfterMe,
    'explanation': ActivityType.explanation,
    'story': ActivityType.story,
    'phonics': ActivityType.phonics,
    'quiz': ActivityType.quiz,
    'revision': ActivityType.revision,
    'goodbye': ActivityType.goodbye,
  };
  static const feedbackWire = {
    'none': Feedback.none,
    'correct': Feedback.correct,
    'almost': Feedback.almost,
    'incorrect': Feedback.incorrect,
    'needs_repeat': Feedback.needsRepeat,
  };
  static const nextWire = {
    'wait_for_answer': NextAction.waitForAnswer,
    'continue': NextAction.proceed,
    'end_session': NextAction.endSession,
  };

  factory TeacherTurn.fromJson(Map<String, dynamic> j, {TeacherSource source = TeacherSource.cloud}) => TeacherTurn(
        speech: j['teacherSpeech'] as String,
        marathi: j['marathiExplanation'] as String?,
        activity: _enum(ActivityType.values, j['activityType'] as String?, activityWire),
        question: j['question'] as String?,
        expectedAnswer: j['expectedAnswer'] as String?,
        hint: j['hint'] as String?,
        illustration: j['illustration'] as String?,
        feedback: _enum(Feedback.values, j['feedback'] as String?, feedbackWire),
        next: _enum(NextAction.values, j['nextAction'] as String?, nextWire),
        vocabWordId: j['vocabWordId'] as String?,
        source: source,
      );

  TeacherTurn copyWith({String? speech, String? marathi, bool clearMarathi = false, String? illustration, bool clearIllustration = false, String? vocabWordId, bool clearVocab = false, String? hint}) =>
      TeacherTurn(
        speech: speech ?? this.speech,
        marathi: clearMarathi ? null : (marathi ?? this.marathi),
        activity: activity,
        question: question,
        expectedAnswer: expectedAnswer,
        hint: hint ?? this.hint,
        illustration: clearIllustration ? null : (illustration ?? this.illustration),
        feedback: feedback,
        next: next,
        vocabWordId: clearVocab ? null : (vocabWordId ?? this.vocabWordId),
        source: source,
      );
}

class TranscriptLine {
  final bool fromTeacher;
  final String text;
  const TranscriptLine(this.fromTeacher, this.text);
  Map<String, String> toJson() => {'role': fromTeacher ? 'teacher' : 'student', 'text': text};
}

class SessionConfig {
  final SessionMode mode;
  final String childName;
  final int difficulty;
  final bool marathiEnabled;
  const SessionConfig({required this.mode, required this.childName, this.difficulty = 1, this.marathiEnabled = true});
}

/// Student controls in the classroom.
enum StudentAction { answer, repeat, hint, explainMarathi, skip }

abstract class TeacherEngine {
  TeacherSource get source;
  Future<TeacherTurn> start(SessionConfig config);
  Future<TeacherTurn> respond(String studentText, {StudentAction action = StudentAction.answer, List<TranscriptLine> history = const []});
  Future<TeacherTurn> finish();
  /// Items practised this session with correctness (for progress tracking).
  List<({String itemId, bool correct})> drainResults();
}
