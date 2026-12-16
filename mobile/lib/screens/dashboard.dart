import 'package:flutter/material.dart';

import '../api/json.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/streak_card.dart';
import 'catalog.dart';
import 'classes.dart';
import 'collections.dart';
import 'olympiads.dart';
import 'profile.dart';
import 'rating.dart';
import 'teachers.dart';

/// Главная: приветствие, мои показатели, олимпиады, быстрые разделы.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<(J, List<J>, List<J>, J?)> _future = _load();

  Future<(J, List<J>, List<J>, J?)> _load() async {
    final api = AppScope.read(context).api;
    final student = AppScope.read(context).user?.isStudent ?? false;
    final results = await Future.wait<Object>([
      api.getJ('/api/stats/me'),
      api.getList('/api/olympiads'),
      // Ученику — открытые домашние задания; ошибка здесь не должна ломать главную.
      if (student) api.getList('/api/homeworks').catchError((Object _) => <J>[]),
    ]);
    // Серия дней: старый сервер без /api/streak или ошибка — просто не показываем карточку.
    final J? streak = student ? await api.getJ('/api/streak').then<J?>((s) => s).catchError((Object _) => null) : null;
    final olympiads = (results[1] as List<J>).where((o) => o.s('phase') == 'running' || o.s('phase') == 'upcoming').toList()
      ..sort((a, b) => a.s('starts_at').compareTo(b.s('starts_at')));
    final now = DateTime.now();
    final homeworks = results.length > 2
        ? (results[2] as List<J>)
            .where((h) => (h.t('due_at')?.isAfter(now) ?? false) && h.i('solved_count') < h.i('tasks_count'))
            .toList()
        : <J>[];
    return (results[0] as J, olympiads, homeworks, streak);
  }

  Future<void> _reload() async {
    final next = _load();
    setState(() => _future = next);
    await next;
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final user = AppScope.of(context).user!;
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(9)),
              child: Text('D', style: TextStyle(color: Theme.of(context).colorScheme.onPrimary, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 10),
            const Text('Donish'),
          ],
        ),
        actions: const [ThemeToggleButton(), SizedBox(width: 8)],
      ),
      body: FutureBuilder<(J, List<J>, List<J>, J?)>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) return ErrorView(message: '${snapshot.error}', onRetry: _reload);
          if (!snapshot.hasData) return const LoadingView();
          final (stats, olympiads, homeworks, streak) = snapshot.data!;
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Text(s.f('hello', [user.firstName]), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(s['hello_sub'], style: TextStyle(color: p.muted)),
                const SizedBox(height: 16),
                if (streak != null) ...[
                  StreakCard(
                    streak: streak,
                    onSolve: () async {
                      await push<void>(context, const PracticeScreen());
                      if (mounted) await _reload();
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                if (homeworks.isNotEmpty) ...[
                  SectionTitle(s['homeworks'], action: s['classes'], onAction: () => push<void>(context, const ClassesScreen())),
                  for (final hw in homeworks.take(3)) ...[HomeworkCard(homework: hw, onReturn: _reload), const SizedBox(height: 8)],
                  const SizedBox(height: 8),
                ],
                _StatsGrid(stats: stats, isStudent: user.isStudent),
                if (olympiads.isNotEmpty) ...[
                  SectionTitle(s['olympiads_soon']),
                  SizedBox(
                    height: 150,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: olympiads.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, i) => SizedBox(width: 260, child: OlympiadCard(olympiad: olympiads[i], compact: true)),
                    ),
                  ),
                ],
                SectionTitle(s['sections']),
                _QuickGrid(isStudent: user.isStudent),
                if (user.isStudent && stats.l('by_theme').isNotEmpty) ...[
                  SectionTitle(s['progress_by_theme']),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          for (final theme in stats.l('by_theme').take(8)) _ThemeProgress(theme: theme),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats, required this.isStudent});

  final J stats;
  final bool isStudent;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final tiles = isStudent
        ? [
            StatTile(icon: Icons.task_alt_rounded, value: '${stats.i('solved_tasks')}', label: s['stat_solved'], color: p.success),
            StatTile(icon: Icons.send_rounded, value: '${stats.i('attempts')}', label: s['stat_attempts']),
            StatTile(
              icon: Icons.percent_rounded,
              value: stats.i('attempts') == 0 ? '—' : '${(100 * stats.i('correct') / stats.i('attempts')).round()}%',
              label: s['stat_accuracy'],
              color: p.warning,
            ),
            StatTile(icon: Icons.hourglass_top_rounded, value: '${stats.i('pending')}', label: s['stat_pending'], color: p.muted),
          ]
        : [
            StatTile(icon: Icons.library_books_rounded, value: '${stats.i('tasks')}', label: s['stat_my_tasks']),
            StatTile(icon: Icons.groups_rounded, value: '${stats.i('students')}', label: s['stat_students'], color: p.success),
            StatTile(icon: Icons.send_rounded, value: '${stats.i('attempts')}', label: s['stat_attempts_on_mine'], color: p.warning),
            StatTile(icon: Icons.rate_review_rounded, value: '${stats.i('pending')}', label: s['stat_to_check'], color: p.danger),
          ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.45,
      children: tiles,
    );
  }
}

class _QuickGrid extends StatelessWidget {
  const _QuickGrid({required this.isStudent});

  final bool isStudent;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final items = [
      (Icons.groups_rounded, s['classes'], p.primary, () => push(context, const ClassesScreen())),
      if (isStudent) (Icons.fitness_center_rounded, s['practice'], p.primary, () => push(context, const PracticeScreen())),
      (Icons.collections_bookmark_rounded, s['collections'], p.success, () => push(context, const CollectionsScreen())),
      (Icons.school_rounded, s['teachers'], p.warning, () => push(context, const TeachersScreen())),
      (Icons.history_rounded, s['my_solutions'], p.danger, () => push(context, const AttemptsScreen())),
      (Icons.archive_rounded, s['olympiad_archive'], p.muted, () => push(context, const OlympiadArchiveScreen())),
      if (!isStudent) (Icons.leaderboard_rounded, s['tab_rating'], p.success, () => push(context, const RatingScreen())),
      (Icons.source_rounded, s['sources'], p.primary, () => push(context, const SourcesScreen())),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.05,
      children: [
        for (final (icon, label, color, onTap) in items)
          AppCard(
            onTap: onTap,
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                  child: Icon(icon, color: color),
                ),
                const SizedBox(height: 8),
                Text(label, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
      ],
    );
  }
}

class _ThemeProgress extends StatelessWidget {
  const _ThemeProgress({required this.theme});

  final J theme;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final total = theme.i('total_tasks');
    final solved = theme.i('solved_tasks');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(theme.s('theme_title'), maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text('$solved / $total', style: TextStyle(color: p.muted, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : solved / total,
              minHeight: 6,
              backgroundColor: p.surface2,
              color: p.success,
            ),
          ),
        ],
      ),
    );
  }
}
