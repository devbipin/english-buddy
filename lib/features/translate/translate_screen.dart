import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/repositories/progress_repository.dart';
import '../../core/services/learning_recorder.dart';
import '../../core/services/speech_service.dart';
import '../../core/services/translation_service.dart';
import '../../core/services/tts_service.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/buddy_owl.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/speak_runner.dart';

enum _Stage { ask, translating, needsDownload, downloading, english }

/// "Say it in English": the child says (or types) a Marathi sentence, Buddy shows and speaks
/// the English, then the child repeats it in English for a star.
class TranslateScreen extends ConsumerStatefulWidget {
  const TranslateScreen({super.key});
  @override
  ConsumerState<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends ConsumerState<TranslateScreen> {
  _Stage _stage = _Stage.ask;
  BuddyMood _mood = BuddyMood.idle;
  String? _marathi, _heard, _msg, _detail;
  FeedbackKind _kind = FeedbackKind.info;
  TranslationResult? _result;
  bool _typing = false, _done = false;
  int _misses = 0;
  static const _marathiHelp = 'If the phone keeps missing Marathi, a parent can add it: Google app › profile picture › '
      'Settings › Voice › Languages › add मराठी (Marathi). It needs internet unless Marathi is downloaded for offline use.';
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final List<TranslationResult> _history = [];
  final List<String> _historyMr = [];
  late final TtsService _ttsSvc;
  late final SpeechService _speechSvc;

  @override
  void initState() {
    super.initState();
    _ttsSvc = ref.read(ttsProvider);
    _speechSvc = ref.read(speechProvider);
    ref.read(recorderProvider).rememberLesson('/learn/translate', 'Say it in English');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ttsSvc.speak('Say a sentence in Marathi. I will tell you how to say it in English!');
      _checkTranslator();
    });
  }

  @override
  void dispose() {
    _ttsSvc.stop();
    _speechSvc.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<MicState> _micReady() async {
    if (!ref.read(settingsProvider).micEnabled) return MicState.disabledByParent;
    await _ttsSvc.stop(); // never record Buddy's own voice
    return _speechSvc.prepare();
  }

  Future<void> _listenMarathi() async {
    final st = await _micReady();
    if (st != MicState.ready) {
      setState(() {
        _typing = true;
        _kind = FeedbackKind.info;
        _msg = micStateMessage(st);
      });
      return;
    }
    setState(() {
      _mood = BuddyMood.listening;
      _msg = null;
    });
    final r = await _speechSvc.listenOnce(locale: 'mr_IN', max: const Duration(seconds: 10));
    if (!mounted) return;
    setState(() => _mood = BuddyMood.idle);
    if (r == null || r.isEmpty) {
      setState(() {
        _misses++;
        _kind = FeedbackKind.info;
        _msg = _misses >= 2 ? _marathiHelp : 'I could not hear you clearly. Please say it again, or type it.';
        if (_misses >= 2) _typing = true;
      });
      return;
    }
    // No Devanagari at all usually means the phone recognised English instead of Marathi.
    if (!RegExp(r'[\u0900-\u097F]').hasMatch(r.text)) {
      setState(() {
        _misses++;
        _typing = true;
        _kind = FeedbackKind.info;
        _msg = 'I heard "${r.text}" in English letters. Please speak in Marathi, or type it in Marathi. $_marathiHelp';
      });
      return;
    }
    _misses = 0;
    await _translate(r.text);
  }

  Future<void> _translate(String marathi) async {
    final s = ref.read(settingsProvider);
    setState(() {
      _marathi = marathi.trim();
      _stage = _Stage.translating;
      _mood = BuddyMood.thinking;
      _msg = null;
      _detail = null;
      _heard = null;
      _done = false;
    });
    final progress = ref.read(progressRepoProvider);
    final aiAllowed = s.onlineAiEnabled && s.aiConfigured && await progress.aiUsageToday() < s.aiDailyLimit;
    final online = aiAllowed && await ref.read(connectivityProvider).isOnline();
    try {
      final r = await ref.read(translatorProvider).translate(
            _marathi!,
            online: online,
            config: TranslatorConfig(useAi: aiAllowed, backendUrl: s.backendUrl, backendToken: s.backendToken),
          );
      if (r.source == TranslationSource.ai) await progress.incrementAiUsage();
      if (!mounted) return;
      setState(() {
        _result = r;
        _stage = _Stage.english;
        _mood = BuddyMood.speaking;
        _history.insert(0, r);
        _historyMr.insert(0, _marathi!);
      });
      _scrollToAnswer();
      await _ttsSvc.speak('In English we say: ${r.english}');
      if (mounted) setState(() => _mood = BuddyMood.idle);
    } catch (err) {
      final e = err is TranslationException ? err : TranslationException('failed', err.toString());
      if (!mounted) return;
      setState(() {
        _mood = BuddyMood.encouraging;
        _stage = e.kind == 'needs_download' ? _Stage.needsDownload : _Stage.ask;
        _kind = FeedbackKind.info;
        _msg = switch (e.kind) {
          'needs_download' => null,
          'unsafe' => 'Let\'s try a different sentence.',
          'empty' => 'Please say or type a Marathi sentence first.',
          'timeout' => 'The translator is taking too long. Please check the internet and tap Send again.',
          _ => 'Buddy could not translate that. Please try again.',
        };
        _detail = e.detail;
      });
    }
  }

  /// Brings the English sentence and the "now you say it" mic into view.
  void _scrollToAnswer() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent.clamp(0, 260).toDouble(), duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _download() async {
    setState(() {
      _stage = _Stage.downloading;
      _msg = null;
      _detail = null;
    });
    try {
      await ref.read(translatorProvider).downloadDeviceModel();
    } on TranslationException catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _Stage.needsDownload;
        _kind = FeedbackKind.tryAgain;
        _msg = 'The download did not finish. Please check the internet and try again.';
        _detail = e.detail;
      });
      return;
    }
    if (!mounted) return;
    if (_marathi != null) {
      await _translate(_marathi!);
    } else {
      setState(() {
        _stage = _Stage.ask;
        _kind = FeedbackKind.correct;
        _msg = 'The translator is ready! Now say or type a Marathi sentence.';
      });
    }
  }

  /// Checks the on-device translator when the screen opens, so the one-time download is offered
  /// before the child speaks (not after a long wait).
  Future<void> _checkTranslator() async {
    final s = ref.read(settingsProvider);
    if (s.onlineAiEnabled && s.aiConfigured) return; // AI translates; the device model is only a fallback
    final ready = await ref.read(translatorProvider).isDeviceReady();
    if (!mounted || ready || _stage != _Stage.ask) return;
    setState(() => _stage = _Stage.needsDownload);
  }

  Future<void> _listenEnglish() async {
    final st = await _micReady();
    if (st != MicState.ready) {
      setState(() {
        _typing = true;
        _kind = FeedbackKind.info;
        _msg = micStateMessage(st);
      });
      return;
    }
    setState(() => _mood = BuddyMood.listening);
    final r = await _speechSvc.listenOnce(locale: 'en_IN');
    if (!mounted) return;
    await _judge(r ?? const SpeechResult('', 0));
  }

  Future<void> _judge(SpeechResult r) async {
    final res = _result!;
    final item = SpeakItem(id: 'translate', prompt: '', target: res.english);
    final v = judgeSpeech(item, r);
    setState(() => _heard = r.text);
    String say;
    switch (v) {
      case SpeakVerdict.unclear:
        _kind = FeedbackKind.info;
        say = 'I could not hear you clearly. Please say it again.';
      case SpeakVerdict.correct:
        _kind = FeedbackKind.correct;
        say = 'Wonderful! You said it in English!';
        _done = true;
        final rec = ref.read(recorderProvider);
        await rec.record(
          module: Modules.speaking,
          itemId: 'translate:${MarathiTranslator.normalize(_marathi!)}',
          correct: true,
          starKey: rec.dailyKey(Modules.speaking, 'translate:${MarathiTranslator.normalize(res.english).toLowerCase()}'),
          prompt: _marathi,
          expected: res.english,
        );
      case SpeakVerdict.almost:
        _kind = FeedbackKind.almost;
        say = 'Almost! Listen once more and try again.';
      case SpeakVerdict.tryAgain:
        _kind = FeedbackKind.tryAgain;
        say = 'Good try! Listen and say it with me.';
    }
    if (!mounted) return;
    setState(() {
      _msg = say;
      _mood = v == SpeakVerdict.correct ? BuddyMood.celebrating : BuddyMood.encouraging;
    });
    await _ttsSvc.speak(v == SpeakVerdict.tryAgain || v == SpeakVerdict.almost ? '$say ${res.english}' : say);
  }

  void _again() => setState(() {
        _stage = _Stage.ask;
        _result = null;
        _marathi = null;
        _heard = null;
        _msg = null;
        _done = false;
        _text.clear();
        _mood = BuddyMood.idle;
      });

  String _sourceLabel(TranslationSource s) => switch (s) {
        TranslationSource.phrasebook => '✅ From Buddy\'s checked sentences',
        TranslationSource.ai => '🦉 Translated by Buddy\'s live AI',
        TranslationSource.device => '📱 Translated on this phone (may not be perfect)',
      };

  @override
  Widget build(BuildContext context) {
    final micOn = ref.watch(settingsProvider).micEnabled;
    return ModuleScaffold(
      title: 'Say it in English',
      body: ListView(controller: _scroll, padding: const EdgeInsets.all(16), children: [
        Center(child: BuddyOwl(mood: _mood, size: 110)),
        const SizedBox(height: 8),
        const Text('Say a sentence in Marathi.\nBuddy will teach you the English!', style: AppText.heading, textAlign: TextAlign.center),
        const MarathiText('मराठीत एक वाक्य बोल. बडी तुला इंग्रजीत कसे म्हणायचे ते शिकवेल!', size: 16),
        const SizedBox(height: 12),
        if (_msg != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: FeedbackBanner(_kind, _msg!)),
        if (_detail != null)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Details for a parent: $_detail', style: AppText.small, textAlign: TextAlign.center)),
        if (_marathi != null)
          PastelCard(
            color: AppColors.peach,
            semanticLabel: 'You said in Marathi: $_marathi',
            child: Column(children: [
              const Text('You said', style: AppText.small),
              MarathiText(_marathi!, size: 22),
            ]),
          ),
        const SizedBox(height: 12),
        ..._stageBody(micOn),
        if (_history.length > 1) ...[
          const SizedBox(height: 20),
          const Text('Sentences you learned today', style: AppText.heading),
          for (var i = 1; i < _history.length && i < 8; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_history[i].english, style: AppText.body),
              subtitle: MarathiText(_historyMr[i], size: 14, align: TextAlign.start),
              trailing: SpeakButton(text: _history[i].english),
            ),
        ],
      ]),
    );
  }

  List<Widget> _stageBody(bool micOn) {
    switch (_stage) {
      case _Stage.translating:
        return const [LoadingState(text: 'Buddy is thinking…')];
      case _Stage.needsDownload:
        return [
          PastelCard(
            color: AppColors.sky,
            child: Column(children: [
              const Text('First, Buddy needs to download the Marathi translator once (about 30 MB). '
                  'After that, it works without internet.', style: AppText.body, textAlign: TextAlign.center),
              const SizedBox(height: 4),
              const Text('Ask a grown-up first. It uses internet data.', style: AppText.small, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: _download, icon: const Icon(Icons.download_rounded), label: const Text('Download translator')),
              TextButton(onPressed: _again, child: const Text('Not now (type instead)')),
            ]),
          ),
        ];
      case _Stage.downloading:
        return const [LoadingState(text: 'Downloading the Marathi translator… This happens only once.')];
      case _Stage.english:
        final r = _result!;
        return [
          PastelCard(
            color: AppColors.mint,
            semanticLabel: 'In English: ${r.english}',
            child: Column(children: [
              const Text('In English', style: AppText.small),
              Text(r.english, style: AppText.title.copyWith(fontSize: 26), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                SpeakButton(text: r.english, label: 'Listen'),
                const SizedBox(width: 8),
                SpeakButton(text: r.english, slow: true, label: 'Slow'),
              ]),
              const SizedBox(height: 4),
              Text(_sourceLabel(r.source), style: AppText.small, textAlign: TextAlign.center),
            ]),
          ),
          const SizedBox(height: 16),
          if (!_done) ...[
            const Text('Now you say it in English!', style: AppText.heading, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Center(child: MicButton(onPressed: _listenEnglish, enabled: micOn)),
            if (_heard != null && _heard!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('I heard: "$_heard"', style: AppText.small, textAlign: TextAlign.center)),
            if (_typing || !micOn) _typeBox('Type it in English', (t) => _judge(SpeechResult(t, 1))),
          ],
          const SizedBox(height: 12),
          FilledButton.tonalIcon(onPressed: _again, icon: const Icon(Icons.refresh_rounded), label: const Text('Another sentence')),
        ];
      case _Stage.ask:
        return [
          Center(child: MicButton(onPressed: _listenMarathi, enabled: micOn, label: 'मराठीत बोल')),
          if (_typing || !micOn) _typeBox('Type in Marathi (मराठीत लिहा)', _translate),
          if (micOn && !_typing)
            TextButton(onPressed: () => setState(() => _typing = true), child: const Text('Type instead')),
        ];
    }
  }

  Widget _typeBox(String hint, void Function(String) onSubmit) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _text,
              decoration: InputDecoration(labelText: hint),
              style: const TextStyle(fontFamilyFallback: ['NotoSansDevanagari']),
              onSubmitted: (t) {
                if (t.trim().isNotEmpty) onSubmit(t.trim());
                _text.clear();
              },
            ),
          ),
          IconButton(
            tooltip: 'Send',
            icon: const Icon(Icons.send_rounded),
            onPressed: () {
              final t = _text.text.trim();
              if (t.isNotEmpty) onSubmit(t);
              _text.clear();
            },
          ),
        ]),
      );
}
