import 'dart:convert';

/// Parent-controlled settings and the child's profile. Persisted as JSON in local SQLite.
class AppSettings {
  final bool onboarded;
  final String childName;
  final String grade;
  final int dailyMinutes;
  final int difficulty; // 1 easy, 2 normal, 3 challenge
  final bool marathiEnabled;
  final bool micEnabled;
  final bool onlineAiEnabled;
  final int aiDailyLimit; // AI teacher turns per day
  final String backendUrl;
  final String backendToken;
  final double speechRate; // 0.3 - 0.6 on Android TTS
  final bool soundEffects;
  final Set<String> disabledTopics; // vocabulary category ids hidden by parent
  final String pinHash;
  final String pinSalt;
  final String lastLessonRoute;
  final String lastLessonTitle;

  const AppSettings({
    this.onboarded = false,
    this.childName = 'Ayan',
    this.grade = 'Grade 2',
    this.dailyMinutes = 25,
    this.difficulty = 1,
    this.marathiEnabled = true,
    this.micEnabled = true,
    this.onlineAiEnabled = false,
    this.aiDailyLimit = 40,
    this.backendUrl = '',
    this.backendToken = '',
    this.speechRate = 0.42,
    this.soundEffects = true,
    this.disabledTopics = const {},
    this.pinHash = '',
    this.pinSalt = '',
    this.lastLessonRoute = '',
    this.lastLessonTitle = '',
  });

  bool get hasPin => pinHash.isNotEmpty;
  bool get aiConfigured => backendUrl.trim().isNotEmpty;

  AppSettings copyWith({
    bool? onboarded,
    String? childName,
    String? grade,
    int? dailyMinutes,
    int? difficulty,
    bool? marathiEnabled,
    bool? micEnabled,
    bool? onlineAiEnabled,
    int? aiDailyLimit,
    String? backendUrl,
    String? backendToken,
    double? speechRate,
    bool? soundEffects,
    Set<String>? disabledTopics,
    String? pinHash,
    String? pinSalt,
    String? lastLessonRoute,
    String? lastLessonTitle,
  }) =>
      AppSettings(
        onboarded: onboarded ?? this.onboarded,
        childName: childName ?? this.childName,
        grade: grade ?? this.grade,
        dailyMinutes: dailyMinutes ?? this.dailyMinutes,
        difficulty: difficulty ?? this.difficulty,
        marathiEnabled: marathiEnabled ?? this.marathiEnabled,
        micEnabled: micEnabled ?? this.micEnabled,
        onlineAiEnabled: onlineAiEnabled ?? this.onlineAiEnabled,
        aiDailyLimit: aiDailyLimit ?? this.aiDailyLimit,
        backendUrl: backendUrl ?? this.backendUrl,
        backendToken: backendToken ?? this.backendToken,
        speechRate: speechRate ?? this.speechRate,
        soundEffects: soundEffects ?? this.soundEffects,
        disabledTopics: disabledTopics ?? this.disabledTopics,
        pinHash: pinHash ?? this.pinHash,
        pinSalt: pinSalt ?? this.pinSalt,
        lastLessonRoute: lastLessonRoute ?? this.lastLessonRoute,
        lastLessonTitle: lastLessonTitle ?? this.lastLessonTitle,
      );

  Map<String, dynamic> toJson() => {
        'onboarded': onboarded,
        'childName': childName,
        'grade': grade,
        'dailyMinutes': dailyMinutes,
        'difficulty': difficulty,
        'marathiEnabled': marathiEnabled,
        'micEnabled': micEnabled,
        'onlineAiEnabled': onlineAiEnabled,
        'aiDailyLimit': aiDailyLimit,
        'backendUrl': backendUrl,
        'backendToken': backendToken,
        'speechRate': speechRate,
        'soundEffects': soundEffects,
        'disabledTopics': disabledTopics.toList(),
        'pinHash': pinHash,
        'pinSalt': pinSalt,
        'lastLessonRoute': lastLessonRoute,
        'lastLessonTitle': lastLessonTitle,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    const d = AppSettings();
    return AppSettings(
      onboarded: j['onboarded'] ?? d.onboarded,
      childName: j['childName'] ?? d.childName,
      grade: j['grade'] ?? d.grade,
      dailyMinutes: j['dailyMinutes'] ?? d.dailyMinutes,
      difficulty: j['difficulty'] ?? d.difficulty,
      marathiEnabled: j['marathiEnabled'] ?? d.marathiEnabled,
      micEnabled: j['micEnabled'] ?? d.micEnabled,
      onlineAiEnabled: j['onlineAiEnabled'] ?? d.onlineAiEnabled,
      aiDailyLimit: j['aiDailyLimit'] ?? d.aiDailyLimit,
      backendUrl: j['backendUrl'] ?? d.backendUrl,
      backendToken: j['backendToken'] ?? d.backendToken,
      speechRate: (j['speechRate'] as num?)?.toDouble() ?? d.speechRate,
      soundEffects: j['soundEffects'] ?? d.soundEffects,
      disabledTopics: ((j['disabledTopics'] as List?) ?? const []).map((e) => e.toString()).toSet(),
      pinHash: j['pinHash'] ?? d.pinHash,
      pinSalt: j['pinSalt'] ?? d.pinSalt,
      lastLessonRoute: j['lastLessonRoute'] ?? d.lastLessonRoute,
      lastLessonTitle: j['lastLessonTitle'] ?? d.lastLessonTitle,
    );
  }

  String encode() => jsonEncode(toJson());
  static AppSettings decode(String? s) =>
      (s == null || s.isEmpty) ? const AppSettings() : AppSettings.fromJson(jsonDecode(s));
}
