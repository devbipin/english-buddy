/// Data models for bundled, offline learning content (assets/content/*.json).
library;

List<String> _strings(dynamic v) => (v as List? ?? const []).map((e) => e.toString()).toList();

class VocabCategory {
  final String id, name, marathiName, emoji;
  const VocabCategory({required this.id, required this.name, required this.marathiName, required this.emoji});
  factory VocabCategory.fromJson(Map<String, dynamic> j) =>
      VocabCategory(id: j['id'], name: j['name'], marathiName: j['marathiName'], emoji: j['emoji']);
}

class VocabWord {
  final String id, word, marathi, emoji, category, sentence, marathiSentence;
  final List<String> syllables;
  const VocabWord({
    required this.id,
    required this.word,
    required this.marathi,
    required this.emoji,
    required this.category,
    required this.syllables,
    required this.sentence,
    required this.marathiSentence,
  });
  factory VocabWord.fromJson(Map<String, dynamic> j) => VocabWord(
        id: j['id'],
        word: j['word'],
        marathi: j['marathi'],
        emoji: j['emoji'] ?? '',
        category: j['category'],
        syllables: _strings(j['syllables']),
        sentence: j['sentence'],
        marathiSentence: j['marathiSentence'],
      );
  bool get isSingleWord => !word.contains(' ');
}

class StoryQuestion {
  final String question;
  final List<String> answers;
  const StoryQuestion(this.question, this.answers);
}

class Story {
  final String id, topic, title, scene, text, moral;
  final int level;
  final List<StoryQuestion> questions;
  final List<String> vocabulary;
  const Story({
    required this.id,
    required this.level,
    required this.topic,
    required this.title,
    required this.scene,
    required this.text,
    required this.moral,
    required this.questions,
    required this.vocabulary,
  });
  factory Story.fromJson(Map<String, dynamic> j) => Story(
        id: j['id'],
        level: j['level'],
        topic: j['topic'],
        title: j['title'],
        scene: j['scene'],
        text: j['text'],
        moral: j['moral'] ?? '',
        questions: (j['questions'] as List)
            .map((q) => StoryQuestion(q['q'], _strings(q['answers'])))
            .toList(),
        vocabulary: _strings(j['vocabulary']),
      );
  List<String> get sentences =>
      RegExp(r'[^.!?]+[.!?]+"?').allMatches(text).map((m) => m.group(0)!.trim()).toList();
}

class GrammarItem {
  final String prompt, answer;
  final List<String> options;
  const GrammarItem(this.prompt, this.options, this.answer);
}

class GrammarLesson {
  final String id, title, marathiTitle, explanation, marathiExplanation, summary;
  final List<({String emoji, String text})> examples;
  final List<GrammarItem> exercise;
  const GrammarLesson({
    required this.id,
    required this.title,
    required this.marathiTitle,
    required this.explanation,
    required this.marathiExplanation,
    required this.examples,
    required this.exercise,
    required this.summary,
  });
  factory GrammarLesson.fromJson(Map<String, dynamic> j) => GrammarLesson(
        id: j['id'],
        title: j['title'],
        marathiTitle: j['marathiTitle'],
        explanation: j['explanation'],
        marathiExplanation: j['marathiExplanation'],
        examples: (j['examples'] as List).map((e) => (emoji: e['emoji'] as String, text: e['text'] as String)).toList(),
        exercise: (j['exercise'] as List)
            .map((e) => GrammarItem(e['prompt'], _strings(e['options']), e['answer']))
            .toList(),
        summary: j['summary'],
      );
}

class PhonicsSound {
  final String id, grapheme, ipa, keyword, emoji, marathiHint;
  const PhonicsSound(
      {required this.id,
      required this.grapheme,
      required this.ipa,
      required this.keyword,
      required this.emoji,
      required this.marathiHint});
  factory PhonicsSound.fromJson(Map<String, dynamic> j) => PhonicsSound(
        id: j['id'],
        grapheme: j['grapheme'],
        ipa: j['ipa'],
        keyword: j['keyword'],
        emoji: j['emoji'],
        marathiHint: j['marathiHint'] ?? '',
      );
}

class PhonicsWord {
  final String word, emoji;
  final List<String> segments;
  const PhonicsWord(this.word, this.emoji, this.segments);
}

class PhonicsLevel {
  final int level;
  final String title, marathiTitle, intro, marathiIntro;
  final List<PhonicsSound> sounds;
  final List<PhonicsWord> words;
  final List<List<String>> families;
  final List<List<String>> pairs;
  final List<String> sightWords;
  const PhonicsLevel({
    required this.level,
    required this.title,
    required this.marathiTitle,
    required this.intro,
    required this.marathiIntro,
    required this.sounds,
    required this.words,
    this.families = const [],
    this.pairs = const [],
    this.sightWords = const [],
  });
  factory PhonicsLevel.fromJson(Map<String, dynamic> j) => PhonicsLevel(
        level: j['level'],
        title: j['title'],
        marathiTitle: j['marathiTitle'],
        intro: j['intro'],
        marathiIntro: j['marathiIntro'],
        sounds: (j['sounds'] as List).map((e) => PhonicsSound.fromJson(e)).toList(),
        words: (j['words'] as List).map((e) => PhonicsWord(e['word'], e['emoji'], _strings(e['segments']))).toList(),
        families: (j['families'] as List? ?? const []).map(_strings).toList(),
        pairs: (j['pairs'] as List? ?? const []).map(_strings).toList(),
        sightWords: _strings(j['sightWords']).toSet().toList(),
      );
}

class SpeakingTurn {
  final String prompt, model, marathiHint;
  /// Each group must be matched by at least one keyword for the answer to count.
  final List<List<String>> expected;
  const SpeakingTurn(this.prompt, this.expected, this.model, this.marathiHint);
}

class SpeakingScenario {
  final String id, title, marathiTitle, emoji;
  final List<SpeakingTurn> turns;
  const SpeakingScenario(this.id, this.title, this.marathiTitle, this.emoji, this.turns);
  factory SpeakingScenario.fromJson(Map<String, dynamic> j) => SpeakingScenario(
        j['id'],
        j['title'],
        j['marathiTitle'],
        j['emoji'],
        (j['turns'] as List)
            .map((t) => SpeakingTurn(
                  t['prompt'],
                  (t['expected'] as List).map(_strings).toList(),
                  t['model'],
                  t['marathiHint'],
                ))
            .toList(),
      );
}

class LearningContent {
  final List<VocabCategory> categories;
  final List<VocabWord> words;
  final List<Story> stories;
  final List<GrammarLesson> grammar;
  final List<PhonicsLevel> phonics;
  final List<SpeakingScenario> scenarios;
  final List<({String marathi, String english})> marathiToEnglish;
  late final Map<String, VocabWord> wordById = {for (final w in words) w.id: w};
  late final Map<String, VocabWord> wordByText = {for (final w in words) w.word.toLowerCase(): w};

  LearningContent({
    required this.categories,
    required this.words,
    required this.stories,
    required this.grammar,
    required this.phonics,
    required this.scenarios,
    required this.marathiToEnglish,
  });

  List<VocabWord> wordsIn(String categoryId) => words.where((w) => w.category == categoryId).toList();
  VocabCategory category(String id) => categories.firstWhere((c) => c.id == id);

  /// Looks up a verified Marathi meaning for a word in running text (handles simple plurals).
  VocabWord? lookup(String token) {
    final t = token.toLowerCase().replaceAll(RegExp(r"[^a-z']"), '');
    if (t.isEmpty) return null;
    return wordByText[t] ??
        (t.endsWith('es') ? wordByText[t.substring(0, t.length - 2)] : null) ??
        (t.endsWith('s') ? wordByText[t.substring(0, t.length - 1)] : null);
  }
}
