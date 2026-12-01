import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../widgets/common.dart';
import 'catalog.dart';
import 'server_setup.dart';
import 'task.dart';

/// Главный экран: задачи, мои решения, профиль.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  /// Список решений перезагружается при каждом переходе на вкладку.
  int _attemptsVersion = 0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          const SubjectsScreen(),
          AttemptsScreen(key: ValueKey(_attemptsVersion)),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() {
          if (index == 1 && _tab != 1) _attemptsVersion++;
          _tab = index;
        }),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.menu_book_outlined), selectedIcon: const Icon(Icons.menu_book), label: s['tab_tasks']),
          NavigationDestination(icon: const Icon(Icons.history), label: s['tab_attempts']),
          NavigationDestination(icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s['tab_profile']),
        ],
      ),
    );
  }
}

class AttemptsScreen extends StatelessWidget {
  const AttemptsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(title: Text(s['tab_attempts'])),
      body: AsyncView<List<Attempt>>(
        load: () => api.attempts(),
        builder: (context, attempts, reload) => RefreshIndicator(
          onRefresh: reload,
          child: attempts.isEmpty
              ? const EmptyList()
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: attempts.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final attempt = attempts[i];
                    final style = attemptStatusStyle(context, attempt.status);
                    return ListTile(
                      leading: Icon(style.icon, color: style.color),
                      title: Text(attempt.taskTitle),
                      subtitle: Text('${attempt.themeTitle} · ${formatDateTime(attempt.createdAt)}'),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => TaskScreen(taskId: attempt.taskId, title: attempt.taskTitle),
                          ),
                        );
                        await reload();
                      },
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final state = AppScope.of(context);
    final user = state.user;
    final theme = Theme.of(context);
    if (user == null) return const SizedBox.shrink();
    final initials = [user.firstName, user.lastName].where((p) => p.isNotEmpty).map((p) => p[0]).join().toUpperCase();
    final place = [user.school, user.city ?? user.regionName].whereType<String>().where((p) => p.isNotEmpty).join(', ');
    final role = switch (user.role) {
      'admin' => s['role_admin'],
      'teacher' => s['role_teacher'],
      _ => s['role_student'],
    };

    return Scaffold(
      appBar: AppBar(title: Text(s['tab_profile'])),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 32,
                child: Text(initials.isEmpty ? '?' : initials, style: theme.textTheme.titleLarge),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.fullName, style: theme.textTheme.titleLarge),
                    Text('@${user.username} · $role', style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor)),
                    if (place.isNotEmpty) Text(place, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          if (user.isAdmin) ...[
            const SizedBox(height: 16),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(leading: const Icon(Icons.admin_panel_settings_outlined), title: Text(s['admin_web'])),
            ),
          ],
          const SizedBox(height: 24),
          Text(s['language'], style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              for (final entry in languages.entries) ButtonSegment(value: entry.key, label: Text(entry.value)),
            ],
            selected: {state.lang},
            onSelectionChanged: (value) => state.setLang(value.first),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.dns_outlined),
            title: Text(s['server']),
            subtitle: Text(state.baseUrl ?? ''),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ServerSetupScreen(initial: false)),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.tonalIcon(
            onPressed: state.logout,
            icon: const Icon(Icons.logout),
            label: Text(s['logout']),
          ),
        ],
      ),
    );
  }
}
