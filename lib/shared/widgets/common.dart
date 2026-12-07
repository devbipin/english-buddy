import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/content_models.dart';
import '../../core/providers.dart';
import '../../core/repositories/rewards_repository.dart';
import '../../core/services/speech_service.dart';
import '../../core/services/tts_service.dart';
import '../../core/theme/app_theme.dart';
import 'buddy_owl.dart';

/// Rounded pastel card with a soft shadow.
class PastelCard extends StatelessWidget {
  final Widget child;
  final Color color;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final String? semanticLabel;
  const PastelCard({super.key, required this.child, this.color = Colors.white, this.onTap, this.padding = const EdgeInsets.all(16), this.semanticLabel});

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.white, 0.45)!],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: AppColors.text.withValues(alpha: 0.07), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return semanticLabel == null ? card : Semantics(button: onTap != null, label: semanticLabel, child: card);
  }
}

/// Large illustrated module card.
class ModuleCard extends StatelessWidget {
  final String emoji, title;
  final String? subtitle;
  final Color color;
  final VoidCallback onTap;
  const ModuleCard({super.key, required this.emoji, required this.title, this.subtitle, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => PastelCard(
        color: color,
        onTap: onTap,
        semanticLabel: title,
        padding: const EdgeInsets.all(10),
        child: LayoutBuilder(builder: (context, c) {
          final bounded = c.maxHeight.isFinite;
          Widget fit(Widget w, int flex) => bounded ? Flexible(flex: flex, child: w) : w;
          return Column(
            mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              fit(FittedBox(child: ExcludeSemantics(child: Text(emoji, style: const TextStyle(fontSize: 44)))), 3),
              const SizedBox(height: 4),
              fit(
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(title, textAlign: TextAlign.center, maxLines: 2, style: AppText.heading.copyWith(fontSize: 17)),
                  ),
                ),
                2,
              ),
              if (subtitle != null)
                fit(
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 160),
                      child: Text(subtitle!, textAlign: TextAlign.center, style: AppText.small, maxLines: 2),
                    ),
                  ),
                  1,
                ),
            ],
          );
        }),
      );
}

/// Illustration for a word. Uses the device's colour emoji set; words without a matching
/// picture get a friendly letter tile (never a broken image).
class WordPicture extends StatelessWidget {
  final String emoji;
  final String word;
  final double size;
  final Color? color;
  const WordPicture({super.key, required this.emoji, required this.word, this.size = 120, this.color});

  factory WordPicture.word(VocabWord w, {double size = 120, Color? color}) =>
      WordPicture(emoji: w.emoji, word: w.word, size: size, color: color);

  @override
  Widget build(BuildContext context) {
    final bg = color ?? AppColors.pastel(word.hashCode.abs());
    return Semantics(
      label: 'Picture of $word',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: size * 0.04),
          boxShadow: [BoxShadow(color: AppColors.text.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        alignment: Alignment.center,
        child: ExcludeSemantics(
          child: emoji.isNotEmpty
              ? Text(emoji, style: TextStyle(fontSize: size * 0.5))
              : Text(word.isEmpty ? '?' : word[0].toUpperCase(),
                  style: TextStyle(fontSize: size * 0.48, fontWeight: FontWeight.w800, color: AppColors.purple)),
        ),
      ),
    );
  }
}

class MarathiText extends StatelessWidget {
  final String text;
  final double size;
  final TextAlign align;
  const MarathiText(this.text, {super.key, this.size = 18, this.align = TextAlign.center});
  @override
  Widget build(BuildContext context) => Text(text, textAlign: align, style: AppText.marathi.copyWith(fontSize: size), locale: const Locale('mr', 'IN'));
}

/// Speaker button that reads text aloud with the configured voice.
class SpeakButton extends ConsumerWidget {
  final String text;
  final VoiceLang lang;
  final bool slow;
  final String? label;
  final double size;
  const SpeakButton({super.key, required this.text, this.lang = VoiceLang.english, this.slow = false, this.label, this.size = 28});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icon = slow ? Icons.slow_motion_video_rounded : Icons.volume_up_rounded;
    final tip = label ?? (lang == VoiceLang.marathi ? 'Hear in Marathi' : (slow ? 'Hear slowly' : 'Listen'));
    Future<void> go() async {
      final tts = ref.read(ttsProvider);
      if (lang == VoiceLang.marathi) {
        final st = await tts.checkVoices();
        if (!st.marathi && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Marathi voice is not installed on this phone. Please read the Marathi text. A parent can add it in Android Settings › Text-to-speech.')));
          return;
        }
      }
      await tts.speak(text, lang: lang, slow: slow);
    }

    return label == null
        ? IconButton.filledTonal(
            tooltip: tip,
            iconSize: size,
            constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
            onPressed: go,
            icon: Icon(icon),
          )
        : FilledButton.tonalIcon(onPressed: go, icon: Icon(icon), label: Text(label!));
  }
}

class StarCount extends ConsumerWidget {
  const StarCount({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stars = ref.watch(starsProvider).value ?? 0;
    return Semantics(
      label: '$stars stars',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: AppColors.yellow, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const ExcludeSemantics(child: Text('⭐', style: TextStyle(fontSize: 18))),
          const SizedBox(width: 4),
          ExcludeSemantics(child: Text('$stars', style: AppText.heading.copyWith(fontSize: 17))),
        ]),
      ),
    );
  }
}

enum FeedbackKind { correct, almost, tryAgain, info }

class FeedbackBanner extends StatelessWidget {
  final FeedbackKind kind;
  final String text;
  const FeedbackBanner(this.kind, this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    final (bg, emoji) = switch (kind) {
      FeedbackKind.correct => (AppColors.mint, '🎉'),
      FeedbackKind.almost => (AppColors.yellow, '👍'),
      FeedbackKind.tryAgain => (AppColors.peach, '💪'),
      FeedbackKind.info => (AppColors.sky, '💡'),
    };
    return Semantics(
      liveRegion: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          ExcludeSemantics(child: Text(emoji, style: const TextStyle(fontSize: 28))),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.body)),
        ]),
      ),
    );
  }
}

/// Microphone button with a live waveform. Push-to-talk: tap to start, it stops by itself.
class MicButton extends ConsumerWidget {
  final VoidCallback? onPressed;
  final bool enabled;
  final double size;
  /// Caption under the button (and its screen-reader label), e.g. a Marathi prompt.
  final String label;
  const MicButton({super.key, required this.onPressed, this.enabled = true, this.size = 84, this.label = 'Tap to speak'});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speech = ref.watch(speechProvider);
    return ValueListenableBuilder<bool>(
      valueListenable: speech.listening,
      builder: (context, listening, _) => Column(mainAxisSize: MainAxisSize.min, children: [
        Semantics(
          button: true,
          enabled: enabled,
          label: listening ? 'Listening. Speak now' : (enabled ? label : 'Microphone off'),
          child: GestureDetector(
            onTap: enabled && !listening ? onPressed : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: !enabled ? Colors.grey.shade300 : (listening ? AppColors.pink : AppColors.purple),
                boxShadow: [
                  BoxShadow(
                    color: (listening ? AppColors.pink : AppColors.purple).withValues(alpha: 0.35),
                    blurRadius: listening ? 24 : 12,
                    spreadRadius: listening ? 6 : 0,
                  )
                ],
              ),
              child: Icon(listening ? Icons.graphic_eq_rounded : Icons.mic_rounded, color: Colors.white, size: size * 0.5),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 26,
          child: listening
              ? ValueListenableBuilder<double>(valueListenable: speech.level, builder: (_, l, _) => Waveform(level: l))
              : ExcludeSemantics(child: Text(enabled ? label : 'Microphone off', style: AppText.small.copyWith(fontFamilyFallback: const ['NotoSansDevanagari']))),
        ),
      ]),
    );
  }
}

class Waveform extends StatelessWidget {
  final double level;
  const Waveform({super.key, required this.level});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(9, (i) {
          final h = 6 + 20 * level * (0.5 + 0.5 * sin(i * 1.3 + level * 6).abs());
          return AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            width: 5,
            height: h,
            decoration: BoxDecoration(color: AppColors.pink, borderRadius: BorderRadius.circular(3)),
          );
        }),
      );
}

/// Friendly message when the mic cannot be used. Typing always works as a fallback.
String micStateMessage(MicState s) => switch (s) {
      MicState.denied => 'Microphone permission is off. You can type your answer instead. A parent can allow the microphone in phone settings.',
      MicState.disabledByParent => 'The microphone is turned off in the parent settings. You can type your answer.',
      MicState.unavailable => 'Speech recognition is not available on this phone. You can type your answer.',
      MicState.ready => '',
    };

class LoadingState extends StatelessWidget {
  final String text;
  const LoadingState({super.key, this.text = 'Loading…'});
  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const BuddyOwl(mood: BuddyMood.thinking, size: 110),
          const SizedBox(height: 12),
          Text(text, style: AppText.body),
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final String text;
  final Widget? action;
  const EmptyState({super.key, required this.text, this.action});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const BuddyOwl(mood: BuddyMood.encouraging, size: 110),
            const SizedBox(height: 12),
            Text(text, style: AppText.body, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
}

class ErrorState extends StatelessWidget {
  final String text;
  final VoidCallback? onRetry;
  const ErrorState({super.key, required this.text, this.onRetry});
  @override
  Widget build(BuildContext context) => EmptyState(
        text: text,
        action: onRetry == null ? null : FilledButton(onPressed: onRetry, child: const Text('Try again')),
      );
}

/// Celebration shown after a lesson. Shows newly earned badges too.
Future<void> showCelebration(BuildContext context, {required String title, String? message, int stars = 0, List<Achievement> badges = const []}) {
  return showDialog(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const BuddyOwl(mood: BuddyMood.celebrating, size: 130),
          Text(title, style: AppText.title, textAlign: TextAlign.center),
          if (message != null) ...[const SizedBox(height: 6), Text(message, style: AppText.body, textAlign: TextAlign.center)],
          if (stars > 0) ...[
            const SizedBox(height: 8),
            Text(List.filled(stars.clamp(1, 5), '⭐').join(' '), style: const TextStyle(fontSize: 30)),
          ],
          for (final b in badges) ...[
            const SizedBox(height: 10),
            PastelCard(
              color: AppColors.yellow,
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                Text(b.emoji, style: const TextStyle(fontSize: 30)),
                const SizedBox(width: 8),
                Expanded(child: Text('New badge: ${b.title}!', style: AppText.body)),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Yay!')),
        ]),
      ),
    ),
  );
}

/// Standard screen frame for learning modules.
class ModuleScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final Color? color;
  final List<Widget>? actions;
  const ModuleScaffold({super.key, required this.title, required this.body, this.color, this.actions});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: color ?? AppColors.cream,
        appBar: AppBar(
          backgroundColor: color ?? AppColors.cream,
          title: Text(title),
          actions: [...?actions, const Padding(padding: EdgeInsets.only(right: 12), child: Center(child: StarCount()))],
        ),
        body: SafeArea(child: body),
      );
}
