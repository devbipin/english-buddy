import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/settings.dart';
import '../../core/providers.dart';
import '../../core/repositories/progress_repository.dart';
import '../../core/services/pin_service.dart';
import '../../core/services/tts_service.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common.dart';

/// Session-only unlock (re-locks when the app restarts).
class ParentUnlock extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool v) => state = v;
}

final parentUnlockedProvider = NotifierProvider<ParentUnlock, bool>(ParentUnlock.new);

class ParentGateScreen extends ConsumerStatefulWidget {
  const ParentGateScreen({super.key});
  @override
  ConsumerState<ParentGateScreen> createState() => _ParentGateScreenState();
}

class _ParentGateScreenState extends ConsumerState<ParentGateScreen> {
  final _pin = TextEditingController();
  int _fails = 0;
  DateTime? _lockedUntil;
  String? _error;

  void _submit() {
    final s = ref.read(settingsProvider);
    final now = DateTime.now();
    if (_lockedUntil != null && now.isBefore(_lockedUntil!)) {
      setState(() => _error = 'Too many tries. Please wait ${_lockedUntil!.difference(now).inSeconds + 1} seconds.');
      return;
    }
    if (PinService.verify(_pin.text, s.pinSalt, s.pinHash)) {
      ref.read(parentUnlockedProvider.notifier).set(true);
      context.pushReplacement('/parent/dashboard');
      return;
    }
    _fails++;
    _pin.clear();
    if (_fails >= 5) {
      _lockedUntil = now.add(const Duration(seconds: 30));
      _fails = 0;
    }
    setState(() => _error = 'That PIN is not correct.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Parents only')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          const Text('🔒', style: TextStyle(fontSize: 64), textAlign: TextAlign.center),
          const Text('Enter the parent PIN', style: AppText.heading, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          TextField(
            controller: _pin,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            decoration: const InputDecoration(labelText: 'PIN'),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: FeedbackBanner(FeedbackKind.tryAgain, _error!)),
          const SizedBox(height: 16),
          FilledButton(onPressed: _submit, child: const Text('Unlock')),
          const SizedBox(height: 12),
          const Text('Forgot the PIN? Clear the app\'s data in Android Settings › Apps › English Buddy. This also removes learning progress.', style: AppText.small, textAlign: TextAlign.center),
        ]),
      );
}

class _Report {
  final ProgressSummary summary;
  final List<DayStat> days;
  final Map<String, ModuleStat> periodModules;
  final List<MistakeSummary> mistakes;
  final List<String> weak;
  final int aiToday;
  final VoiceStatus voices;
  const _Report(this.summary, this.days, this.periodModules, this.mistakes, this.weak, this.aiToday, this.voices);
}

class _Period extends Notifier<int> {
  @override
  int build() => 7;
  void set(int v) => state = v;
}

final _periodProvider = NotifierProvider<_Period, int>(_Period.new);

final _reportProvider = FutureProvider<_Report>((ref) async {
  ref.watch(progressTickProvider);
  final days = ref.watch(_periodProvider);
  final p = ref.watch(progressRepoProvider);
  final since = DateTime(p.now().year, p.now().month, p.now().day).subtract(Duration(days: days - 1));
  return _Report(
    await p.summary(),
    await p.daily(days),
    await p.moduleStats(since: since),
    await p.frequentMistakes(),
    await ref.watch(adaptiveProvider).weakModules(),
    await p.aiUsageToday(),
    await ref.watch(ttsProvider).checkVoices(),
  );
});

class ParentDashboardScreen extends ConsumerWidget {
  const ParentDashboardScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(parentUnlockedProvider)) {
      return Scaffold(body: EmptyState(text: 'Please unlock with the parent PIN.', action: FilledButton(onPressed: () => context.pushReplacement('/parent'), child: const Text('Unlock'))));
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Parent dashboard'),
          actions: [
            IconButton(
              tooltip: 'Lock',
              onPressed: () {
                ref.read(parentUnlockedProvider.notifier).set(false);
                context.go('/profile');
              },
              icon: const Icon(Icons.lock_rounded),
            ),
          ],
          bottom: const TabBar(tabs: [Tab(text: 'Reports'), Tab(text: 'Settings'), Tab(text: 'Data & privacy')]),
        ),
        body: const TabBarView(children: [_ReportsTab(), _SettingsTab(), _DataTab()]),
      ),
    );
  }
}

String _mins(int s) => s < 60 ? '${s}s' : '${(s / 60).round()} min';

class _ReportsTab extends ConsumerWidget {
  const _ReportsTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(_reportProvider);
    final period = ref.watch(_periodProvider);
    return r.when(
      loading: () => const LoadingState(),
      error: (e, _) => ErrorState(text: 'Could not build the report.', onRetry: () => ref.invalidate(_reportProvider)),
      data: (d) {
        final s = d.summary;
        final periodSecs = d.days.fold<int>(0, (a, b) => a + b.seconds);
        final strong = d.periodModules.values.where((m) => m.attempts >= 5 && m.accuracy >= 0.8).map((m) => Modules.label(m.module)).toList();
        return ListView(padding: const EdgeInsets.all(16), children: [
          SegmentedButton<int>(
            segments: const [ButtonSegment(value: 7, label: Text('Weekly')), ButtonSegment(value: 30, label: Text('Monthly'))],
            selected: {period},
            onSelectionChanged: (v) => ref.read(_periodProvider.notifier).set(v.first),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _Kpi('Total learning time', _mins(s.totalSeconds)),
            _Kpi('This period', _mins(periodSecs)),
            _Kpi('Lessons/activities', '${s.attempts}'),
            _Kpi('Words learned', '${s.wordsLearned} (of ${s.wordsPractised} practised)'),
            _Kpi('Vocabulary retention', s.wordsPractised == 0 ? '—' : '${(s.retention * 100).round()}%'),
            _Kpi('Reading accuracy*', s.readingAccuracy == 0 ? '—' : '${(s.readingAccuracy * 100).round()}%'),
            _Kpi('Stories read', '${s.storiesRead}'),
            _Kpi('Speaking activities', '${s.module(Modules.speaking).attempts}'),
            _Kpi('Writing activities', '${s.module(Modules.writing).attempts}'),
            _Kpi('Phonics accuracy', _pct(s.module(Modules.phonics))),
            _Kpi('Grammar quiz accuracy', _pct(s.module(Modules.grammar))),
            _Kpi('AI teacher turns today', '${d.aiToday}'),
          ]),
          const SizedBox(height: 4),
          const Text('*Reading accuracy = share of words the phone\'s speech recogniser matched. It is not a pronunciation score.', style: AppText.small),
          const SizedBox(height: 16),
          Text('Minutes learned per day (last $period days)', style: AppText.heading),
          const SizedBox(height: 8),
          SizedBox(height: 200, child: _MinutesChart(days: d.days)),
          const SizedBox(height: 16),
          Text('First-try accuracy by area (last $period days)', style: AppText.heading),
          const SizedBox(height: 8),
          if (d.periodModules.isEmpty)
            const Text('No activity in this period yet.', style: AppText.body)
          else
            for (final m in d.periodModules.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  label: '${Modules.label(m.module)}: ${(m.accuracy * 100).round()} percent of ${m.attempts} attempts',
                  child: Row(children: [
                    SizedBox(width: 100, child: Text(Modules.label(m.module), style: AppText.body)),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                        child: LinearProgressIndicator(value: m.accuracy, minHeight: 14, backgroundColor: const Color(0xFFEDEAF5), color: AppColors.purple),
                      ),
                    ),
                    SizedBox(width: 110, child: Text('  ${(m.accuracy * 100).round()}% · ${m.attempts} tries', style: AppText.small)),
                  ]),
                ),
              ),
          const SizedBox(height: 16),
          const Text('Strong and weak areas', style: AppText.heading),
          const SizedBox(height: 6),
          Text('Strong: ${strong.isEmpty ? 'keep practising to find out' : strong.join(', ')}', style: AppText.body),
          Text('Needs practice: ${d.weak.isEmpty ? 'nothing stands out' : d.weak.map(Modules.label).join(', ')}', style: AppText.body),
          const SizedBox(height: 16),
          const Text('Frequently incorrect answers', style: AppText.heading),
          const SizedBox(height: 6),
          if (d.mistakes.isEmpty) const Text('None recorded yet.', style: AppText.body),
          for (final m in d.mistakes)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(m.prompt, style: AppText.body),
              subtitle: Text('${Modules.label(m.module)} · correct answer: ${m.expected}', style: AppText.small),
              trailing: Text('×${m.count}', style: AppText.heading),
            ),
          const SizedBox(height: 16),
          const Text('Recommended activities', style: AppText.heading),
          const SizedBox(height: 6),
          for (final rec in _recommendations(d)) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $rec', style: AppText.body)),
        ]);
      },
    );
  }

  String _pct(ModuleStat m) => m.attempts == 0 ? '—' : '${(m.accuracy * 100).round()}%';

  List<String> _recommendations(_Report d) {
    final out = <String>[];
    for (final w in d.weak) {
      out.add(switch (w) {
        Modules.vocabulary => 'Vocabulary: use "Revise tricky words" daily for 5 minutes.',
        Modules.phonics => 'Phonics: repeat "Blend the sounds" in the current level before moving on.',
        Modules.reading => 'Reading: use "Read with Buddy" on Level ${(d.summary.storiesRead ~/ 5 + 1).clamp(1, 5)} stories.',
        Modules.speaking => 'Speaking: try one "Talk with Buddy" scenario each day; answer in full sentences.',
        Modules.writing => 'Writing: trace 3 letters a day, then try spelling practice.',
        Modules.grammar => 'Grammar: revisit one lesson and its quiz; read the Marathi explanation together.',
        _ => 'Practise ${Modules.label(w)} a little more often.',
      });
    }
    if (d.summary.todaySeconds == 0) out.add('Start today\'s Daily Challenge together.');
    if (d.mistakes.isNotEmpty) out.add('Talk about "${d.mistakes.first.expected}" — it was missed most often.');
    if (out.isEmpty) out.add('Great balance! Keep the daily routine of about ${d.summary.totalSeconds > 0 ? 25 : 20} minutes.');
    return out;
  }
}

class _Kpi extends StatelessWidget {
  final String label, value;
  const _Kpi(this.label, this.value);
  @override
  Widget build(BuildContext context) => Container(
        width: 165,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: AppText.heading),
          Text(label, style: AppText.small),
        ]),
      );
}

/// Single-series bar chart: one hue, thin bars with 4px rounded tops, recessive grid, tap tooltip.
class _MinutesChart extends StatelessWidget {
  final List<DayStat> days;
  const _MinutesChart({required this.days});
  @override
  Widget build(BuildContext context) {
    final maxM = days.fold<double>(5, (a, b) => b.seconds / 60 > a ? b.seconds / 60 : a);
    final step = days.length > 10 ? 5 : 1;
    return Semantics(
      label: 'Bar chart of minutes per day. ${days.where((d) => d.seconds > 0).length} days with learning.',
      child: BarChart(
        BarChartData(
          maxY: (maxM * 1.2).ceilToDouble(),
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => const FlLine(color: Color(0xFFEDEAF5), strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                getTitlesWidget: (v, meta) => SideTitleWidget(meta: meta, child: Text(v.toInt().toString(), style: AppText.small.copyWith(fontSize: 11))),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i % step != 0 || i >= days.length) return const SizedBox.shrink();
                  final d = days[i].day;
                  return SideTitleWidget(meta: meta, child: Text(days.length > 10 ? '${d.day}/${d.month}' : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][d.weekday - 1], style: AppText.small.copyWith(fontSize: 11)));
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.text,
              getTooltipItem: (group, _, rod, _) {
                final d = days[group.x].day;
                return BarTooltipItem('${d.day}/${d.month}\n${rod.toY.toStringAsFixed(1)} min', const TextStyle(color: Colors.white, fontWeight: FontWeight.w700));
              },
            ),
          ),
          barGroups: [
            for (var i = 0; i < days.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: days[i].seconds / 60,
                  width: days.length > 10 ? 6 : 16,
                  color: AppColors.purple,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

class _SettingsTab extends ConsumerStatefulWidget {
  const _SettingsTab();
  @override
  ConsumerState<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends ConsumerState<_SettingsTab> {
  late final _name = TextEditingController(text: ref.read(settingsProvider).childName);
  late final _url = TextEditingController(text: ref.read(settingsProvider).backendUrl);
  late final _token = TextEditingController(text: ref.read(settingsProvider).backendToken);

  Future<void> _set(AppSettings Function(AppSettings) f) => ref.read(settingsProvider.notifier).update(f);

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Child profile', style: AppText.heading),
      const SizedBox(height: 8),
      TextField(controller: _name, maxLength: 20, decoration: const InputDecoration(labelText: 'First name'), onSubmitted: (v) => _set((s) => s.copyWith(childName: v.trim().isEmpty ? 'Ayan' : v.trim()))),
      Row(children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: s.grade,
            decoration: const InputDecoration(labelText: 'Grade'),
            items: const ['Grade 1', 'Grade 2', 'Grade 3', 'Grade 4'].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
            onChanged: (v) => _set((s) => s.copyWith(grade: v)),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(onPressed: () => _set((s) => s.copyWith(childName: _name.text.trim().isEmpty ? 'Ayan' : _name.text.trim())), child: const Text('Save name')),
      ]),
      const Divider(height: 32),
      const Text('Learning', style: AppText.heading),
      Text('Daily learning time: ${s.dailyMinutes} minutes', style: AppText.body),
      Slider(value: s.dailyMinutes.toDouble(), min: 10, max: 60, divisions: 10, label: '${s.dailyMinutes} min', onChanged: (v) => _set((s) => s.copyWith(dailyMinutes: v.round()))),
      const Text('Difficulty', style: AppText.body),
      const SizedBox(height: 4),
      SegmentedButton<int>(
        segments: const [ButtonSegment(value: 1, label: Text('Easy')), ButtonSegment(value: 2, label: Text('Normal')), ButtonSegment(value: 3, label: Text('Challenge'))],
        selected: {s.difficulty},
        onSelectionChanged: (v) => _set((s) => s.copyWith(difficulty: v.first)),
      ),
      SwitchListTile(contentPadding: EdgeInsets.zero, value: s.marathiEnabled, onChanged: (v) => _set((s) => s.copyWith(marathiEnabled: v)), title: const Text('Marathi explanations')),
      SwitchListTile(contentPadding: EdgeInsets.zero, value: s.soundEffects, onChanged: (v) => _set((s) => s.copyWith(soundEffects: v)), title: const Text('Sound effects')),
      Text('Buddy\'s speaking speed', style: AppText.body),
      Slider(value: s.speechRate, min: 0.25, max: 0.6, divisions: 7, onChanged: (v) => _set((s) => s.copyWith(speechRate: v))),
      const SizedBox(height: 4),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text('Vocabulary topics (${content.categories.length - s.disabledTopics.length} on)', style: AppText.body),
        children: [
          for (final c in content.categories)
            CheckboxListTile(
              dense: true,
              value: !s.disabledTopics.contains(c.id),
              title: Text('${c.emoji} ${c.name}'),
              onChanged: (v) => _set((s) {
                final d = {...s.disabledTopics};
                v == true ? d.remove(c.id) : d.add(c.id);
                if (d.length >= content.categories.length) return s; // keep at least one topic
                return s.copyWith(disabledTopics: d);
              }),
            ),
        ],
      ),
      const Divider(height: 32),
      const Text('Microphone', style: AppText.heading),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: s.micEnabled,
        onChanged: (v) => _set((s) => s.copyWith(micEnabled: v)),
        title: const Text('Allow speaking activities'),
        subtitle: const Text('Listens only after the child taps the mic. A red indicator shows while listening. No recordings are saved.'),
      ),
      const Divider(height: 32),
      const Text('Live AI teacher (online)', style: AppText.heading),
      const Text(
          'Needs the English Buddy backend (see README). The app never stores an AI provider key; the backend keeps it. Only the lesson mode, recent answers (with the child\'s name replaced) and word list are sent.',
          style: AppText.small),
      SwitchListTile(contentPadding: EdgeInsets.zero, value: s.onlineAiEnabled, onChanged: (v) => _set((s) => s.copyWith(onlineAiEnabled: v)), title: const Text('Enable live AI teacher')),
      TextField(controller: _url, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Backend URL (https://…)')),
      const SizedBox(height: 8),
      TextField(controller: _token, obscureText: true, decoration: const InputDecoration(labelText: 'Device access token (from backend setup)')),
      const SizedBox(height: 8),
      FilledButton.tonal(
        onPressed: () {
          final u = _url.text.trim();
          if (u.isNotEmpty && !u.startsWith('https://') && !u.startsWith('http://10.0.2.2') && !u.startsWith('http://localhost')) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please use an https:// address for security.')));
            return;
          }
          _set((s) => s.copyWith(backendUrl: u, backendToken: _token.text.trim()));
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI settings saved.')));
        },
        child: const Text('Save AI settings'),
      ),
      const SizedBox(height: 8),
      Text('Daily AI limit: ${s.aiDailyLimit} teacher turns', style: AppText.body),
      Slider(value: s.aiDailyLimit.toDouble(), min: 10, max: 150, divisions: 14, label: '${s.aiDailyLimit}', onChanged: (v) => _set((s) => s.copyWith(aiDailyLimit: v.round()))),
      const Divider(height: 32),
      const Text('Parent PIN', style: AppText.heading),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () => _changePin(context), child: const Text('Change PIN')),
      const SizedBox(height: 24),
    ]);
  }

  Future<void> _changePin(BuildContext context) async {
    final a = TextEditingController(), b = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('New PIN'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: a, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'New PIN (4–6 digits)')),
          const SizedBox(height: 8),
          TextField(controller: b, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Repeat')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    if (!PinService.isValidPin(a.text) || a.text != b.text) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN not changed: use 4–6 digits and type it twice.')));
      return;
    }
    final salt = PinService.newSalt();
    await _set((s) => s.copyWith(pinSalt: salt, pinHash: PinService.hash(a.text, salt)));
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN changed.')));
  }
}

class _DataTab extends ConsumerWidget {
  const _DataTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voices = ref.watch(_reportProvider).value?.voices;
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Voices on this phone', style: AppText.heading),
      const SizedBox(height: 6),
      Text(voices == null
          ? 'Checking…'
          : 'English (India): ${voices.englishIndia ? 'available' : (voices.englishAny ? 'not installed — using another English voice' : 'not available')}\n'
              'Marathi: ${voices.marathi ? 'available' : 'not installed — Marathi text is shown instead'}',
          style: AppText.body),
      const Text('To add voices: Android Settings › System › Languages › Text-to-speech › Install voice data.', style: AppText.small),
      const Divider(height: 32),
      const Text('Export progress', style: AppText.heading),
      const SizedBox(height: 6),
      FilledButton.icon(
        icon: const Icon(Icons.ios_share_rounded),
        label: const Text('Export as JSON'),
        onPressed: () async {
          final s = ref.read(settingsProvider);
          final json = await ref.read(progressRepoProvider).exportJson({'childName': s.childName, 'grade': s.grade});
          await SharePlus.instance.share(ShareParams(text: json, subject: 'English Buddy progress'));
        },
      ),
      const Divider(height: 32),
      const Text('Reset or delete', style: AppText.heading),
      const SizedBox(height: 6),
      OutlinedButton(
        onPressed: () => _confirm(context, 'Reset learning progress?', 'Stars, badges, word practice and history will be deleted. Settings are kept.', () async {
          await ref.read(databaseProvider).wipe();
          ref.read(progressTickProvider.notifier).bump();
        }),
        child: const Text('Reset learning progress'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade800, side: BorderSide(color: Colors.red.shade800, width: 2)),
        onPressed: () => _confirm(context, 'Delete all data?', 'All progress, settings, the PIN and the profile will be deleted and setup will start again.', () async {
          await ref.read(databaseProvider).wipe(includeSettings: true);
          ref.read(parentUnlockedProvider.notifier).set(false);
          await ref.read(settingsProvider.notifier).update((_) => const AppSettings());
          ref.read(progressTickProvider.notifier).bump();
          if (context.mounted) context.go('/onboarding');
        }),
        child: const Text('Delete all data'),
      ),
      const Divider(height: 32),
      const Text('Privacy', style: AppText.heading),
      const SizedBox(height: 6),
      const Text(
        '• No ads, no social features, no tracking or analytics SDKs.\n'
        '• Learning records stay in a local database on this phone.\n'
        '• The microphone works only after the child taps it; audio is converted to text by the phone\'s speech recognition service (on many phones this is Google\'s speech service, which may process audio online). The app does not save recordings.\n'
        '• Text-to-speech uses the phone\'s voice engine.\n'
        '• Only if a parent enables the live AI teacher: the lesson mode, recent typed/recognised answers (child name replaced by a placeholder) and a small word list are sent to your English Buddy backend, which forwards them to the AI provider (Anthropic Claude by default). No recordings, photos, location or contact details are sent.',
        style: AppText.body,
      ),
    ]);
  }

  Future<void> _confirm(BuildContext context, String title, String body, Future<void> Function() action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes, delete')),
        ],
      ),
    );
    if (ok == true) {
      await action();
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Done.')));
    }
  }
}
