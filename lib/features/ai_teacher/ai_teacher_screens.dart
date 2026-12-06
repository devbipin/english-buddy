import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' hide Feedback;

import '../../core/models/content_models.dart';
import '../../core/providers.dart';
import '../../core/services/tts_service.dart';
import '../../core/repositories/progress_repository.dart';
import '../../core/services/ai/cloud_teacher.dart';
import '../../core/services/ai/offline_teacher.dart';
import '../../core/services/ai/teacher_models.dart';
import '../../core/services/learning_recorder.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/buddy_owl.dart';
import '../../shared/widgets/common.dart';

final _aiUsageProvider = FutureProvider<int>((ref) {
  ref.watch(progressTickProvider);
  return ref.watch(progressRepoProvider).aiUsageToday();
});

class AiTeacherHomeScreen extends ConsumerWidget {
  const AiTeacherHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final used = ref.watch(_aiUsageProvider).value ?? 0;
    final live = s.onlineAiEnabled && s.aiConfigured;
    return Scaffold(
      appBar: AppBar(title: const Text('AI Teacher'), actions: const [Padding(padding: EdgeInsets.only(right: 12), child: Center(child: StarCount()))]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        PastelCard(
          color: AppColors.lavender,
          child: Row(children: [
            const BuddyOwl(mood: BuddyMood.encouraging, size: 100),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('What shall we do today, ${s.childName}?', style: AppText.heading),
                const SizedBox(height: 6),
                _ModeBadge(live: live),
                if (live) Text('AI turns left today: ${(s.aiDailyLimit - used).clamp(0, 9999)}', style: AppText.small),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) => GridView.count(
            crossAxisCount: c.maxWidth > 600 ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.1,
            children: [
              for (var i = 0; i < SessionMode.values.length; i++)
                ModuleCard(
                  emoji: SessionMode.values[i].emoji,
                  title: SessionMode.values[i].label,
                  color: AppColors.pastel(i),
                  onTap: () => context.push('/teacher/session/${SessionMode.values[i].name}'),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

class _ModeBadge extends StatelessWidget {
  final bool live;
  const _ModeBadge({required this.live});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: live ? AppColors.mint : AppColors.yellow, borderRadius: BorderRadius.circular(12)),
        child: Text(live ? '🟢 Live AI teacher (online)' : '📚 Practice teacher (offline lessons)', style: AppText.small.copyWith(color: AppColors.text)),
      );
}

class ClassroomScreen extends ConsumerStatefulWidget {
  final SessionMode mode;
  const ClassroomScreen({super.key, required this.mode});
  @override
  ConsumerState<ClassroomScreen> createState() => _ClassroomScreenState();
}

class _ClassroomScreenState extends ConsumerState<ClassroomScreen> {
  late TeacherEngine _engine;
  TeacherTurn? _turn;
  final List<TranscriptLine> _history = [];
  BuddyMood _mood = BuddyMood.thinking;
  bool _busy = true, _paused = false, _handsFree = false, _ended = false, _typing = false, _showMarathi = false;
  String? _notice, _heard;
  final _text = TextEditingController();
  final _start = DateTime.now();
  int _turns = 0;

  late final TtsService _ttsSvc;
  late final SpeechService _speechSvc;

  @override
  void initState() {
    super.initState();
    _ttsSvc = ref.read(ttsProvider);
    _speechSvc = ref.read(speechProvider);
    ref.read(recorderProvider).rememberLesson('/teacher/session/${widget.mode.name}', widget.mode.label);
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  @override
  void dispose() {
    _ttsSvc.stop();
    _speechSvc.cancel();
    _text.dispose();
    super.dispose();
  }

  SessionConfig get _config {
    final s = ref.read(settingsProvider);
    return SessionConfig(mode: widget.mode, childName: s.childName, difficulty: s.difficulty, marathiEnabled: s.marathiEnabled);
  }

  OfflineTeacherEngine _offline(List<String> weak) {
    final s = ref.read(settingsProvider);
    return OfflineTeacherEngine(ref.read(contentProvider), weakWordIds: () => weak, disabledTopics: s.disabledTopics);
  }

  Future<void> _begin() async {
    final s = ref.read(settingsProvider);
    final progress = ref.read(progressRepoProvider);
    final weak = await progress.dueWords(limit: 10);
    String? notice;
    TeacherEngine engine = _offline(weak);
    if (s.onlineAiEnabled && s.aiConfigured) {
      final online = await ref.read(connectivityProvider).isOnline();
      final used = await progress.aiUsageToday();
      if (!online) {
        notice = 'You are offline, so Buddy will teach with offline lessons today.';
      } else if (used >= s.aiDailyLimit) {
        notice = 'Live AI time for today is finished. Let\'s practise with Buddy\'s lessons!';
      } else {
        engine = CloudTeacherEngine(baseUrl: s.backendUrl, deviceToken: s.backendToken, content: ref.read(contentProvider), client: ref.read(httpClientProvider), weakWordIds: () => weak);
      }
    }
    _engine = engine;
    setState(() => _notice = notice);
    await _run(() => _engine.start(_config));
  }

  /// Runs an engine call; on cloud failure, falls back to the offline teacher with a friendly note.
  Future<void> _run(Future<TeacherTurn> Function() call) async {
    setState(() {
      _busy = true;
      _mood = BuddyMood.thinking;
    });
    TeacherTurn t;
    try {
      t = await call();
      if (_engine.source == TeacherSource.cloud) await ref.read(progressRepoProvider).incrementAiUsage();
    } on CloudTeacherException catch (e) {
      final weak = await ref.read(progressRepoProvider).dueWords(limit: 10);
      _engine = _offline(weak);
      _notice = switch (e.kind) {
        'offline' || 'timeout' => 'Buddy could not reach the internet. Let\'s continue with offline lessons!',
        'rate_limited' => 'The live teacher is busy. Let\'s continue with offline lessons!',
        'auth' => 'The live teacher needs a parent to check the settings. Using offline lessons now.',
        _ => 'The live teacher had a problem. Using offline lessons now.',
      };
      t = await _engine.start(_config);
    }
    if (!mounted) return;
    await _recordResults();
    _history.add(TranscriptLine(true, t.speech));
    _turns++;
    setState(() {
      _turn = t;
      _busy = false;
      _showMarathi = t.marathi != null;
    });
    if (t.next == NextAction.endSession) {
      await _speak(t);
      await _finish();
      return;
    }
    await _speak(t);
    if (mounted && _handsFree && !_paused && t.next == NextAction.waitForAnswer) _listen();
  }

  Future<void> _recordResults() async {
    final rec = ref.read(recorderProvider);
    for (final r in _engine.drainResults()) {
      final wordId = r.itemId.startsWith('word:') ? r.itemId.substring(5) : null;
      await rec.record(
        module: Modules.aiTeacher,
        itemId: r.itemId,
        correct: r.correct,
        seconds: 15,
        wordId: wordId,
        starKey: r.correct ? rec.dailyKey(Modules.aiTeacher, r.itemId) : null,
        sound: false,
      );
    }
  }

  Future<void> _speak(TeacherTurn t, {bool slow = false}) async {
    if (_paused) return;
    setState(() => _mood = switch (t.feedback) {
          Feedback.correct => BuddyMood.celebrating,
          Feedback.almost || Feedback.incorrect => BuddyMood.encouraging,
          _ => BuddyMood.speaking,
        });
    if (t.feedback == Feedback.correct) await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() => _mood = BuddyMood.speaking);
    await ref.read(ttsProvider).speak(t.speech, slow: slow);
    if (mounted) setState(() => _mood = BuddyMood.idle);
  }

  Future<void> _listen() async {
    if (_busy || _ended || _paused) return;
    final s = ref.read(settingsProvider);
    if (!s.micEnabled) {
      setState(() {
        _typing = true;
        _notice = micStateMessage(MicState.disabledByParent);
      });
      return;
    }
    await ref.read(ttsProvider).stop(); // interrupt Buddy; never record the app's own voice
    final speech = ref.read(speechProvider);
    final st = await speech.prepare();
    if (st != MicState.ready) {
      setState(() {
        _typing = true;
        _handsFree = false;
        _notice = micStateMessage(st);
      });
      return;
    }
    setState(() => _mood = BuddyMood.listening);
    final r = await speech.listenOnce();
    if (!mounted || _paused) return;
    setState(() {
      _mood = BuddyMood.idle;
      _heard = r?.text;
    });
    if (r == null) return;
    if (r.lowConfidence) {
      // Low confidence: ask to repeat instead of marking wrong.
      await _send(r.isEmpty ? '' : r.text, lowConfidence: true);
      return;
    }
    await _send(r.text);
  }

  Future<void> _send(String text, {StudentAction action = StudentAction.answer, bool lowConfidence = false}) async {
    if (_busy || _ended) return;
    if (action == StudentAction.answer && text.trim().isNotEmpty) _history.add(TranscriptLine(false, text));
    final sendText = lowConfidence ? '' : text;
    if (action == StudentAction.repeat && _turn != null) {
      await _speak(_turn!);
      return;
    }
    await _run(() => _engine.respond(sendText, action: action, history: List.of(_history)));
  }

  Future<void> _finish() async {
    if (_ended) return;
    setState(() => _ended = true);
    await ref.read(speechProvider).cancel();
    final badges = await ref.read(recorderProvider).completeLesson(
        module: Modules.aiTeacher, itemId: 'session:${widget.mode.name}', score: 1, seconds: DateTime.now().difference(_start).inSeconds);
    if (mounted) {
      await showCelebration(context, title: 'Class finished!', message: 'You talked with Buddy $_turns times. Well done!', stars: 3, badges: badges);
    }
  }

  Future<void> _end() async {
    await ref.read(ttsProvider).stop();
    await ref.read(speechProvider).cancel();
    if (_ended) {
      if (mounted) context.pop();
      return;
    }
    final t = await _engine.finish().catchError((_) => const TeacherTurn(speech: 'Well done today! See you next time.', next: NextAction.endSession));
    if (!mounted) return;
    setState(() => _turn = t);
    await _speak(t);
    await _finish();
  }

  void _togglePause() async {
    if (!_paused) {
      await ref.read(ttsProvider).stop();
      await ref.read(speechProvider).cancel();
      setState(() {
        _paused = true;
        _mood = BuddyMood.idle;
      });
    } else {
      setState(() => _paused = false);
      if (_turn != null) await _speak(_turn!);
    }
  }

  Widget _illustration(TeacherTurn? t) {
    final c = ref.read(contentProvider);
    final id = t?.illustration;
    if (id == null) return const SizedBox(height: 8);
    if (id.startsWith('word:') && c.wordById[id.substring(5)] != null) {
      return WordPicture.word(c.wordById[id.substring(5)]!, size: 140);
    }
    if (id.startsWith('story:')) {
      final st = c.stories.where((s) => s.id == id.substring(6)).firstOrNull;
      if (st != null) return Text(st.scene, style: const TextStyle(fontSize: 64));
    }
    if (id.startsWith('emoji:')) return WordPicture(emoji: id.substring(6), word: t?.expectedAnswer ?? 'picture', size: 130);
    return const SizedBox(height: 8);
  }

  @override
  Widget build(BuildContext context) {
    final t = _turn;
    final s = ref.watch(settingsProvider);
    final c = ref.watch(contentProvider);
    final vocab = t?.vocabWordId != null ? c.wordById[t!.vocabWordId] : null;
    final live = _turn?.source == TeacherSource.cloud;
    return PopScope(
      onPopInvokedWithResult: (_, _) {
        ref.read(ttsProvider).stop();
        ref.read(speechProvider).cancel();
      },
      child: Scaffold(
        backgroundColor: AppColors.cream,
        appBar: AppBar(
          title: Text(widget.mode.label, style: AppText.heading),
          actions: [
            IconButton(tooltip: _paused ? 'Resume' : 'Pause', onPressed: _busy && !_paused ? null : _togglePause, icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded)),
            TextButton.icon(onPressed: _end, icon: const Icon(Icons.stop_circle_rounded), label: const Text('End')),
          ],
        ),
        body: SafeArea(
          child: Column(children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _ModeBadge(live: live)),
            if (_notice != null) Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: FeedbackBanner(FeedbackKind.info, _notice!)),
            Expanded(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  BuddyOwl(mood: _mood, size: 110),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      label: 'Buddy says: ${t?.speech ?? ''}',
                      child: PastelCard(
                        color: AppColors.lavender,
                        child: ExcludeSemantics(
                          child: _busy && t == null
                              ? const Text('Buddy is getting ready…', style: AppText.body)
                              : Text(t?.speech ?? '', style: AppText.body.copyWith(fontSize: 18)),
                        ),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                Center(child: _illustration(t)),
                if (vocab != null && s.marathiEnabled)
                  Center(child: Padding(padding: const EdgeInsets.only(top: 6), child: Text.rich(TextSpan(children: [
                    TextSpan(text: '${vocab.word} = ', style: AppText.heading),
                    TextSpan(text: vocab.marathi, style: AppText.marathi.copyWith(fontSize: 22)),
                  ])))),
                if (t?.question != null && !_ended)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: PastelCard(color: AppColors.yellow, child: Text(t!.question!, style: AppText.heading, textAlign: TextAlign.center)),
                  ),
                if (_showMarathi && t?.marathi != null && s.marathiEnabled)
                  Padding(padding: const EdgeInsets.only(top: 10), child: PastelCard(color: AppColors.peach, child: MarathiText(t!.marathi!))),
                if (_heard != null && _heard!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('You said: "$_heard"', style: AppText.small, textAlign: TextAlign.center)),
                if (_paused)
                  const Padding(padding: EdgeInsets.only(top: 16), child: FeedbackBanner(FeedbackKind.info, 'Paused. Tap ▶ to continue.')),
              ]),
            ),
            if (!_ended) _controls(s.micEnabled),
            if (_ended)
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(onPressed: () => context.pop(), child: const Text('Back to AI Teacher')),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _controls(bool micEnabled) {
    final disabled = _busy || _paused;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(28)), boxShadow: [BoxShadow(color: AppColors.text.withValues(alpha: .08), blurRadius: 12)]),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
          _Ctl(Icons.replay_rounded, 'Repeat', disabled ? null : () => _send('', action: StudentAction.repeat)),
          _Ctl(Icons.slow_motion_video_rounded, 'Slowly', disabled || _turn == null ? null : () => _speak(_turn!, slow: true)),
          if (ref.watch(settingsProvider).marathiEnabled) _Ctl(Icons.translate_rounded, 'मराठी', disabled ? null : () => _send('', action: StudentAction.explainMarathi)),
          _Ctl(Icons.lightbulb_rounded, 'Hint', disabled ? null : () => _send('', action: StudentAction.hint)),
          _Ctl(Icons.keyboard_rounded, 'Type', () => setState(() => _typing = !_typing)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Semantics(
              toggled: _handsFree,
              label: 'Hands-free: listen automatically after Buddy speaks',
              child: Column(children: [
                Switch(value: _handsFree, onChanged: micEnabled ? (v) => setState(() => _handsFree = v) : null),
                const Text('Hands-free', style: AppText.small),
              ]),
            ),
          ),
          MicButton(onPressed: _listen, enabled: micEnabled && !disabled),
          const Expanded(child: SizedBox()),
        ]),
        if (_typing)
          Row(children: [
            Expanded(child: TextField(controller: _text, decoration: const InputDecoration(hintText: 'Type your answer'), onSubmitted: (v) {
              _send(v);
              _text.clear();
            })),
            const SizedBox(width: 8),
            FilledButton(onPressed: disabled ? null : () {
              _send(_text.text);
              _text.clear();
            }, child: const Text('Send')),
          ]),
      ]),
    );
  }
}

class _Ctl extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const _Ctl(this.icon, this.label, this.onTap);
  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 12)),
        onPressed: onTap,
        icon: Icon(icon, size: 20),
        label: Text(label, style: const TextStyle(fontSize: 14, fontFamilyFallback: ['NotoSansDevanagari'])),
      );
}

/// Helper so other screens can find the vocabulary word for a teacher illustration.
VocabWord? wordForIllustration(LearningContent c, String? id) =>
    id != null && id.startsWith('word:') ? c.wordById[id.substring(5)] : null;
