import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import 'screens/categories_screen.dart';
import 'screens/exports_screen.dart';
import 'screens/home_screen.dart';
import 'screens/idea_screen.dart';
import 'screens/ideas_screen.dart';
import 'screens/library_screen.dart';
import 'screens/more_screens.dart';
import 'screens/player_screen.dart';
import 'screens/project_screen.dart';
import 'screens/projects_screen.dart';
import 'screens/settings_screen.dart';

GoRouter buildRouter() => GoRouter(
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _Shell(shell),
      branches: [
        for (final (path, screen) in const [
          ('/', HomeScreen()),
          ('/ideas', IdeasScreen()),
          ('/projects', ProjectsScreen()),
          ('/library', LibraryScreen()),
          ('/more', MoreScreen()),
        ])
          StatefulShellBranch(
            routes: [GoRoute(path: path, builder: (_, _) => screen)],
          ),
      ],
    ),
    GoRoute(path: '/categories', builder: (_, _) => const CategoriesScreen()),
    GoRoute(
      path: '/idea/:id',
      builder: (_, s) => IdeaScreen(s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/project/:id',
      builder: (_, s) => ProjectScreen(s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/player/:job',
      builder: (_, s) => PlayerScreen(s.pathParameters['job']!),
    ),
    GoRoute(path: '/exports', builder: (_, _) => const ExportsScreen()),
    GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
    GoRoute(path: '/diagnostics', builder: (_, _) => const DiagnosticsScreen()),
    GoRoute(path: '/modules', builder: (_, _) => const ModulesScreen()),
    GoRoute(path: '/help', builder: (_, _) => const HelpScreen()),
  ],
);

class _Shell extends StatelessWidget {
  const _Shell(this.shell);
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.home_outlined, Icons.home, 'navHome'),
      (Icons.lightbulb_outline, Icons.lightbulb, 'navIdeas'),
      (Icons.movie_outlined, Icons.movie, 'navProjects'),
      (Icons.photo_library_outlined, Icons.photo_library, 'navLibrary'),
      (Icons.menu, Icons.menu_open, 'navMore'),
    ];
    void go(int i) =>
        shell.goBranch(i, initialLocation: i == shell.currentIndex);
    if (MediaQuery.sizeOf(context).width >= 800) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: go,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final (icon, selected, key) in items)
                  NavigationRailDestination(
                    icon: Icon(icon),
                    selectedIcon: Icon(selected),
                    label: Text(context.tr(key)),
                  ),
              ],
            ),
            Expanded(child: shell),
          ],
        ),
      );
    }
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: go,
        destinations: [
          for (final (icon, selected, key) in items)
            NavigationDestination(
              icon: Icon(icon),
              selectedIcon: Icon(selected),
              label: context.tr(key),
            ),
        ],
      ),
    );
  }
}
