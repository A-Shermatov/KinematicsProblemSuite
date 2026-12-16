import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n.dart';
import 'admin.dart';
import 'catalog.dart';
import 'dashboard.dart';
import 'grading.dart';
import 'olympiads.dart';
import 'profile.dart';
import 'rating.dart';

/// Вкладка нижней навигации.
class ShellTab {
  const ShellTab(this.labelKey, this.icon, this.selectedIcon, this.builder);

  final String labelKey;
  final IconData icon;
  final IconData selectedIcon;
  final WidgetBuilder builder;
}

/// Набор вкладок зависит от роли: ученик, учитель, администратор.
List<ShellTab> tabsForRole(String role) {
  const home = ShellTab('tab_home', Icons.home_outlined, Icons.home_rounded, _dashboard);
  const tasks = ShellTab('tab_tasks', Icons.menu_book_outlined, Icons.menu_book_rounded, _catalog);
  const olympiads = ShellTab('nav_olympiads', Icons.emoji_events_outlined, Icons.emoji_events_rounded, _olympiads);
  const rating = ShellTab('tab_rating', Icons.leaderboard_outlined, Icons.leaderboard_rounded, _rating);
  const profile = ShellTab('tab_profile', Icons.person_outline_rounded, Icons.person_rounded, _profile);
  const grading = ShellTab('tab_grading', Icons.rate_review_outlined, Icons.rate_review_rounded, _grading);
  const overview = ShellTab('tab_overview', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, _adminDashboard);
  const moderation = ShellTab('moderation', Icons.verified_user_outlined, Icons.verified_user_rounded, _moderation);
  const users = ShellTab('users', Icons.group_outlined, Icons.group_rounded, _users);
  return switch (role) {
    'admin' => const [overview, moderation, users, olympiads, profile],
    'teacher' => const [home, tasks, olympiads, grading, profile],
    _ => const [home, tasks, olympiads, rating, profile],
  };
}

Widget _dashboard(BuildContext context) => const DashboardScreen();
Widget _catalog(BuildContext context) => const SubjectsScreen();
Widget _olympiads(BuildContext context) => const OlympiadsScreen();
Widget _rating(BuildContext context) => const RatingScreen();
Widget _profile(BuildContext context) => const ProfileScreen();
Widget _grading(BuildContext context) => const GradingScreen();
Widget _adminDashboard(BuildContext context) => const AdminDashboardScreen();
Widget _moderation(BuildContext context) => const ModerationScreen();
Widget _users(BuildContext context) => const UsersScreen();

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// Вкладки создаются при первом открытии и дальше сохраняют состояние.
  final _built = <int>{0};

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final tabs = tabsForRole(AppScope.of(context).user?.role ?? 'student');
    final index = _index.clamp(0, tabs.length - 1);
    return Scaffold(
      body: IndexedStack(
        index: index,
        children: [
          for (var i = 0; i < tabs.length; i++)
            _built.contains(i) ? Builder(builder: tabs[i].builder) : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (i) => setState(() {
          _index = i;
          _built.add(i);
        }),
        destinations: [
          for (final tab in tabs)
            NavigationDestination(icon: Icon(tab.icon), selectedIcon: Icon(tab.selectedIcon), label: s[tab.labelKey]),
        ],
      ),
    );
  }
}
