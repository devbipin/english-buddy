import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class AppShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const AppShell({super.key, required this.shell});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: shell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.menu_book_rounded), label: 'Learn'),
            NavigationDestination(icon: Text('🦉', style: TextStyle(fontSize: 24)), label: 'AI Teacher'),
            NavigationDestination(icon: Icon(Icons.emoji_events_rounded), label: 'Rewards'),
            NavigationDestination(icon: Icon(Icons.face_rounded), label: 'Profile'),
          ],
        ),
      );
}
