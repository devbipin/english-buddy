import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/content_models.dart';

/// Loads the bundled offline learning content.
class ContentRepository {
  final AssetBundle bundle;
  ContentRepository([AssetBundle? bundle]) : bundle = bundle ?? rootBundle;

  Future<dynamic> _json(String name) async => jsonDecode(await bundle.loadString('assets/content/$name'));

  Future<LearningContent> load() async {
    final vocab = await _json('vocabulary.json') as Map<String, dynamic>;
    final stories = await _json('stories.json') as List;
    final grammar = await _json('grammar.json') as List;
    final phonics = await _json('phonics.json') as List;
    final speaking = await _json('speaking.json') as Map<String, dynamic>;
    return LearningContent(
      categories: (vocab['categories'] as List).map((e) => VocabCategory.fromJson(e)).toList(),
      words: (vocab['words'] as List).map((e) => VocabWord.fromJson(e)).toList(),
      stories: stories.map((e) => Story.fromJson(e)).toList(),
      grammar: grammar.map((e) => GrammarLesson.fromJson(e)).toList(),
      phonics: phonics.map((e) => PhonicsLevel.fromJson(e)).toList(),
      scenarios: (speaking['scenarios'] as List).map((e) => SpeakingScenario.fromJson(e)).toList(),
      marathiToEnglish: (speaking['marathiToEnglish'] as List)
          .map((e) => (marathi: e['marathi'] as String, english: e['english'] as String))
          .toList(),
    );
  }
}
