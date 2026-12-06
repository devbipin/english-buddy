import '../../models/content_models.dart';
import 'teacher_models.dart';

class ValidationResult {
  final TeacherTurn? turn;
  final List<String> errors;
  const ValidationResult(this.turn, this.errors);
  bool get ok => turn != null;
}

/// Validates and sanitises every AI response before it is shown or spoken.
class TeacherResponseValidator {
  final LearningContent content;
  final bool marathiEnabled;
  TeacherResponseValidator(this.content, {this.marathiEnabled = true});

  static const maxSpeech = 500;
  static final _url = RegExp(r'(https?://|www\.)\S+', caseSensitive: false);
  static final _contact = RegExp(r'(\b\d{10}\b|@[a-z0-9-]+\.[a-z]{2,})', caseSensitive: false);
  // Conservative child-safety screen. The backend applies its own filter as well.
  static const _blocked = [
    'kill', 'blood', 'gun', 'sexy', 'sex', 'drug', 'alcohol', 'beer', 'cigarette', 'suicide', 'stupid',
    'idiot', 'dumb', 'shut up', 'hate you', 'password', 'home address', 'phone number', 'your address',
    'send a photo', 'send me a photo', 'which school do you',
  ];

  static bool isUnsafe(String text) {
    final t = text.toLowerCase();
    return _blocked.any((w) => RegExp('\\b${RegExp.escape(w)}\\b').hasMatch(t));
  }

  ValidationResult validateJson(Object? raw) {
    final errors = <String>[];
    if (raw is! Map<String, dynamic>) return const ValidationResult(null, ['response is not an object']);
    final speech = raw['teacherSpeech'];
    if (speech is! String || speech.trim().isEmpty) errors.add('teacherSpeech missing');
    for (final k in ['marathiExplanation', 'question', 'expectedAnswer', 'hint', 'illustration', 'vocabWordId']) {
      if (raw[k] != null && raw[k] is! String) errors.add('$k must be a string or null');
    }
    if (!TeacherTurn.activityWire.containsKey(raw['activityType'])) errors.add('invalid activityType');
    if (!TeacherTurn.feedbackWire.containsKey(raw['feedback'])) errors.add('invalid feedback');
    if (!TeacherTurn.nextWire.containsKey(raw['nextAction'])) errors.add('invalid nextAction');
    if (errors.isNotEmpty) return ValidationResult(null, errors);

    var turn = TeacherTurn.fromJson(raw);
    final allText = [turn.speech, turn.question, turn.hint, turn.marathi].whereType<String>().join(' ');
    if (isUnsafe(allText) || _url.hasMatch(allText) || _contact.hasMatch(allText)) {
      return const ValidationResult(null, ['unsafe or off-policy content']);
    }
    if (turn.speech.length > maxSpeech) {
      turn = turn.copyWith(speech: '${turn.speech.substring(0, maxSpeech).trimRight()}…');
    }
    if (!marathiEnabled || (turn.marathi?.trim().isEmpty ?? true)) turn = turn.copyWith(clearMarathi: true);
    // Only verified vocabulary may be shown as a word meaning.
    if (turn.vocabWordId != null && !content.wordById.containsKey(turn.vocabWordId)) {
      turn = turn.copyWith(clearVocab: true);
    }
    final ill = turn.illustration;
    if (ill != null && !_illustrationOk(ill)) turn = turn.copyWith(clearIllustration: true);
    return ValidationResult(turn, const []);
  }

  bool _illustrationOk(String id) {
    if (id.startsWith('word:')) return content.wordById.containsKey(id.substring(5));
    if (id.startsWith('story:')) return content.stories.any((s) => s.id == id.substring(6));
    if (id.startsWith('emoji:')) {
      final e = id.substring(6);
      return e.isNotEmpty && e.runes.length <= 12 && !RegExp(r'[A-Za-z0-9]').hasMatch(e);
    }
    return false;
  }
}
