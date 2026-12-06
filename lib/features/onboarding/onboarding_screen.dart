import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/services/pin_service.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/buddy_owl.dart';
import '../../shared/widgets/common.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  late final _name = TextEditingController(text: ref.read(settingsProvider).childName);
  String _grade = 'Grade 2';
  final _pin = TextEditingController();
  final _pin2 = TextEditingController();
  bool _marathi = true;
  bool _mic = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => ref.read(ttsProvider).speak('Hello! I am Buddy, your English teacher. Let us get ready to learn!'));
  }

  Future<void> _finish() async {
    final salt = PinService.newSalt();
    await ref.read(settingsProvider.notifier).update((s) => s.copyWith(
          onboarded: true,
          childName: _name.text.trim().isEmpty ? 'Ayan' : _name.text.trim(),
          grade: _grade,
          marathiEnabled: _marathi,
          micEnabled: _mic,
          pinSalt: salt,
          pinHash: PinService.hash(_pin.text, salt),
        ));
    if (mounted) context.go('/home');
  }

  void _next() {
    setState(() => _error = null);
    if (_step == 1 && _name.text.trim().isEmpty) {
      setState(() => _error = 'Please enter the child\'s first name.');
      return;
    }
    if (_step == 2) {
      if (!PinService.isValidPin(_pin.text)) {
        setState(() => _error = 'The PIN must be 4 to 6 digits.');
        return;
      }
      if (_pin.text != _pin2.text) {
        setState(() => _error = 'The two PINs do not match.');
        return;
      }
    }
    if (_step == 3) {
      _finish();
      return;
    }
    setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      Column(children: [
        const BuddyOwl(mood: BuddyMood.encouraging, size: 200),
        const SizedBox(height: 12),
        const Text('English Buddy', style: AppText.title),
        Text('Learn, Speak, Read & Shine!', style: AppText.body.copyWith(color: AppColors.purple)),
        const SizedBox(height: 16),
        const Text('Hello! I am Buddy, your English teacher. Let us get ready to learn!', style: AppText.body, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        const Text('Parents: please complete this short setup with your child.', style: AppText.small, textAlign: TextAlign.center),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Center(child: BuddyOwl(mood: BuddyMood.listening, size: 140)),
        const Text('What is the child\'s name?', style: AppText.heading),
        const SizedBox(height: 8),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          maxLength: 20,
          decoration: const InputDecoration(labelText: 'First name only', helperText: 'We only use the first name, to greet your child.'),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _grade,
          decoration: const InputDecoration(labelText: 'Class / Grade'),
          items: const ['Grade 1', 'Grade 2', 'Grade 3', 'Grade 4'].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
          onChanged: (v) => setState(() => _grade = v ?? 'Grade 2'),
        ),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('🔒', style: TextStyle(fontSize: 56), textAlign: TextAlign.center),
        const Text('Create a parent PIN', style: AppText.heading, textAlign: TextAlign.center),
        const SizedBox(height: 6),
        const Text('The PIN protects the parent dashboard and settings. Keep it secret from your child.', style: AppText.small, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        TextField(
          controller: _pin,
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          decoration: const InputDecoration(labelText: 'PIN (4–6 digits)'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _pin2,
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          decoration: const InputDecoration(labelText: 'Repeat PIN'),
        ),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Center(child: BuddyOwl(mood: BuddyMood.idle, size: 120)),
        SwitchListTile(
          value: _marathi,
          onChanged: (v) => setState(() => _marathi = v),
          title: const Text('Marathi help', style: AppText.body),
          subtitle: const MarathiText('मराठीतून स्पष्टीकरण दाखवा', align: TextAlign.start, size: 15),
        ),
        SwitchListTile(
          value: _mic,
          onChanged: (v) => setState(() => _mic = v),
          title: const Text('Speaking practice with the microphone', style: AppText.body),
          subtitle: const Text(
              'The microphone listens only when your child taps the mic button. A red indicator shows while listening. Voice recordings are not saved by the app. Speech is converted to text by your phone\'s speech service.',
              style: AppText.small),
        ),
        const SizedBox(height: 8),
        const PastelCard(
          color: AppColors.sky,
          child: Text(
              'Live AI teacher is off by default. Everything else works offline. A parent can connect the AI teacher later in Parent settings.',
              style: AppText.small),
        ),
      ]),
    ];
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                pages.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == _step ? 28 : 10,
                  height: 10,
                  decoration: BoxDecoration(color: i <= _step ? AppColors.purple : AppColors.lavender, borderRadius: BorderRadius.circular(5)),
                ),
              ),
            ),
          ),
          Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: pages[_step])),
          if (_error != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: FeedbackBanner(FeedbackKind.tryAgain, _error!)),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Row(children: [
              if (_step > 0) Expanded(child: OutlinedButton(onPressed: () => setState(() => _step--), child: const Text('Back'))),
              if (_step > 0) const SizedBox(width: 12),
              Expanded(flex: 2, child: FilledButton(onPressed: _next, child: Text(_step == 3 ? 'Start learning!' : 'Next'))),
            ]),
          ),
        ]),
      ),
    );
  }
}
