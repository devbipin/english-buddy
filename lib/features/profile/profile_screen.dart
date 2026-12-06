import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/buddy_owl.dart';
import '../../shared/widgets/common.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final sum = ref.watch(summaryProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        PastelCard(
          color: AppColors.mint,
          child: Column(children: [
            const BuddyOwl(mood: BuddyMood.encouraging, size: 120),
            Text(s.childName, style: AppText.title),
            Text(s.grade, style: AppText.body),
            if (sum != null) Text('Level ${sum.level} · ${sum.wordsLearned} words learned', style: AppText.small),
          ]),
        ),
        const SizedBox(height: 16),
        ModuleCard(emoji: '📈', title: 'My Progress', color: AppColors.sky, onTap: () => context.push('/progress')),
        const SizedBox(height: 12),
        ModuleCard(emoji: '💖', title: 'My favourite words', color: AppColors.peach, onTap: () => context.push('/learn/vocabulary/favorites')),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () => context.push('/parent'),
          icon: const Icon(Icons.lock_rounded),
          label: const Text('Parents: dashboard & settings'),
        ),
        const SizedBox(height: 8),
        const Text('English Buddy is an AI learning assistant, not a human teacher.', style: AppText.small, textAlign: TextAlign.center),
      ]),
    );
  }
}
