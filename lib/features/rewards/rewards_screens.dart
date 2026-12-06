import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/repositories/rewards_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/buddy_owl.dart';
import '../../shared/widgets/common.dart';

final _badgesProvider = FutureProvider<Map<String, DateTime>>((ref) {
  ref.watch(progressTickProvider);
  return ref.watch(rewardsRepoProvider).badges();
});
final _stickersProvider = FutureProvider<List<String>>((ref) {
  ref.watch(progressTickProvider);
  return ref.watch(rewardsRepoProvider).stickers();
});

class RewardsScreen extends ConsumerWidget {
  const RewardsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stars = ref.watch(starsProvider).value ?? 0;
    final badges = ref.watch(_badgesProvider).value ?? const {};
    final stickers = ref.watch(_stickersProvider).value ?? const [];
    final nextSticker = 10 - stars % 10;
    return Scaffold(
      appBar: AppBar(title: const Text('My Rewards')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        PastelCard(
          color: AppColors.yellow,
          child: Row(children: [
            const BuddyOwl(mood: BuddyMood.celebrating, size: 90),
            const SizedBox(width: 8),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('⭐ $stars stars', style: AppText.title),
              Text(stickers.length >= stickerSet.length ? 'You collected every sticker!' : '$nextSticker more stars for a new sticker!', style: AppText.body),
            ])),
          ]),
        ),
        const SizedBox(height: 16),
        const Text('Badges', style: AppText.heading),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.85,
          children: [
            for (final b in Achievements.all)
              PastelCard(
                color: badges.containsKey(b.id) ? AppColors.mint : const Color(0xFFF1F1F1),
                padding: const EdgeInsets.all(8),
                semanticLabel: '${b.title}: ${badges.containsKey(b.id) ? 'earned' : b.description}',
                onTap: badges.containsKey(b.id) ? () => _certificate(context, ref, b, badges[b.id]!) : null,
                child: ExcludeSemantics(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Opacity(opacity: badges.containsKey(b.id) ? 1 : 0.35, child: Text(b.emoji, style: const TextStyle(fontSize: 34))),
                    Flexible(child: Text(b.title, style: AppText.small.copyWith(color: AppColors.text, fontWeight: FontWeight.w800), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis)),
                    if (!badges.containsKey(b.id)) Flexible(child: Text(b.description, style: AppText.small.copyWith(fontSize: 11), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis)),
                  ]),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        const Text('Tap an earned badge to see your certificate.', style: AppText.small, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        const Text('Sticker collection', style: AppText.heading),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final st in stickerSet)
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: stickers.contains(st) ? Colors.white : const Color(0xFFEDEDED), borderRadius: BorderRadius.circular(16)),
              child: Text(stickers.contains(st) ? st : '?', style: TextStyle(fontSize: 30, color: AppColors.textSoft.withValues(alpha: .5))),
            ),
        ]),
      ]),
    );
  }

  void _certificate(BuildContext context, WidgetRef ref, Achievement b, DateTime when) {
    final name = ref.read(settingsProvider).childName;
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: AppColors.gold, width: 4)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Certificate of Achievement', style: AppText.heading, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(b.emoji, style: const TextStyle(fontSize: 56)),
            const Text('This is to certify that', style: AppText.small),
            Text(name, style: AppText.title.copyWith(color: AppColors.purple)),
            Text('is a ${b.title}!', style: AppText.heading, textAlign: TextAlign.center),
            Text(b.description, style: AppText.body, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text('${when.day}/${when.month}/${when.year} · English Buddy 🦉', style: AppText.small),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          ]),
        ),
      ),
    );
  }
}
