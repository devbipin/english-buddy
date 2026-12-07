import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/providers.dart';
import 'core/services/ai/teacher_models.dart';
import 'features/ai_teacher/ai_teacher_screens.dart';
import 'features/games/games_screens.dart';
import 'features/grammar/grammar_screens.dart';
import 'features/home/home_screen.dart';
import 'features/home/shell.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/parent_dashboard/parent_screens.dart';
import 'features/phonics/phonics_screens.dart';
import 'features/profile/profile_screen.dart';
import 'features/progress/progress_screens.dart';
import 'features/reading/reading_screens.dart';
import 'features/rewards/rewards_screens.dart';
import 'features/speaking/speaking_screens.dart';
import 'features/translate/translate_screen.dart';
import 'features/vocabulary/vocabulary_screens.dart';
import 'features/writing/writing_screens.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

class _OnboardedListenable extends ChangeNotifier {
  void ping() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _OnboardedListenable();
  ref.listen(settingsProvider.select((s) => s.onboarded), (_, _) => refresh.ping());
  ref.onDispose(refresh.dispose);

  GoRoute page(String path, Widget Function(GoRouterState s) b) =>
      GoRoute(path: path, parentNavigatorKey: rootNavigatorKey, builder: (_, s) => b(s));

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final onboarded = ref.read(settingsProvider).onboarded;
      final atOnboarding = state.matchedLocation == '/onboarding';
      if (!onboarded && !atOnboarding) return '/onboarding';
      if (onboarded && atOnboarding) return '/home';
      return null;
    },
    errorBuilder: (_, _) => const Scaffold(body: Center(child: Text('Page not found'))),
    routes: [
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/learn', builder: (_, _) => const LearnScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/teacher', builder: (_, _) => const AiTeacherHomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/rewards', builder: (_, _) => const RewardsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen())]),
        ],
      ),
      // Lesson screens open full-screen (no bottom bar) so the child can focus.
      page('/teacher/session/:mode', (s) => ClassroomScreen(
          mode: SessionMode.values.firstWhere((m) => m.name == s.pathParameters['mode'], orElse: () => SessionMode.teachEnglish))),
      page('/learn/vocabulary', (_) => const VocabularyHomeScreen()),
      page('/learn/vocabulary/review', (_) => const ReviewScreen()),
      page('/learn/vocabulary/favorites', (_) => const FavoritesScreen()),
      page('/learn/vocabulary/topic/:cat', (s) => CategoryWordsScreen(categoryId: s.pathParameters['cat']!)),
      page('/learn/vocabulary/topic/:cat/card/:i', (s) => CategoryCardsRoute(categoryId: s.pathParameters['cat']!, index: int.tryParse(s.pathParameters['i']!) ?? 0)),
      page('/learn/vocabulary/activity/:type', (s) => VocabActivityScreen(type: s.pathParameters['type']!, topic: s.uri.queryParameters['topic'])),
      page('/learn/phonics', (_) => const PhonicsHomeScreen()),
      page('/learn/phonics/:level', (s) => PhonicsLevelScreen(level: int.tryParse(s.pathParameters['level']!) ?? 1)),
      page('/learn/reading', (_) => const ReadingHomeScreen()),
      page('/learn/reading/:id', (s) => StoryScreen(storyId: s.pathParameters['id']!)),
      page('/learn/speaking', (_) => const SpeakingHomeScreen()),
      page('/learn/speaking/scenario/:id', (s) => ScenarioScreen(id: s.pathParameters['id']!)),
      page('/learn/speaking/repeat', (_) => const RepeatSentencesScreen()),
      page('/learn/speaking/mr2en', (_) => const MarathiToEnglishScreen()),
      page('/learn/speaking/build', (_) => const BuildSentenceScreen()),
      page('/learn/translate', (_) => const TranslateScreen()),
      page('/learn/writing', (_) => const WritingHomeScreen()),
      page('/learn/writing/trace/:mode', (s) => TracingScreen(mode: s.pathParameters['mode']!)),
      page('/learn/writing/free', (_) => const FreeWritingScreen()),
      page('/learn/writing/blanks', (_) => const FillBlanksScreen()),
      page('/learn/writing/rearrange', (_) => const RearrangeWordsScreen()),
      page('/learn/writing/:type', (s) => TypedWritingScreen(type: s.pathParameters['type']!)),
      page('/learn/grammar', (_) => const GrammarHomeScreen()),
      page('/learn/grammar/:id', (s) => GrammarLessonScreen(id: s.pathParameters['id']!)),
      page('/games', (_) => const GamesHomeScreen()),
      page('/games/:id', (s) => GameScreen(id: s.pathParameters['id']!)),
      page('/daily', (_) => const DailyChallengeScreen()),
      page('/progress', (_) => const MyProgressScreen()),
      page('/parent', (_) => const ParentGateScreen()),
      page('/parent/dashboard', (_) => const ParentDashboardScreen()),
    ],
  );
});
