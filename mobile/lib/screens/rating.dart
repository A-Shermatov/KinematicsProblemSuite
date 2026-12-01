import 'package:flutter/material.dart';

import '../api/json.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'user.dart';

/// Рейтинг: участники, олимпиадники, школы, города.
class RatingScreen extends StatefulWidget {
  const RatingScreen({super.key});

  @override
  State<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends State<RatingScreen> {
  String _period = 'week';
  String _metric = 'points';

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s['tab_rating']),
          actions: const [ThemeToggleButton()],
          bottom: TabBar(
            isScrollable: true,
            tabs: [Tab(text: s['participants']), Tab(text: s['olympiad_players']), Tab(text: s['schools']), Tab(text: s['cities'])],
          ),
        ),
        body: Builder(
          builder: (context) {
            // Фильтры всегда в одной строке над списком, чтобы при смене вкладки ничего не прыгало.
            final controller = DefaultTabController.of(context);
            return AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                final tab = controller.index;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: IgnorePointer(
                              ignoring: tab == 1,
                              child: Opacity(
                                opacity: tab == 1 ? 0.4 : 1,
                                child: SegmentedButton<String>(
                                  showSelectedIcon: false,
                                  segments: [
                                    ButtonSegment(value: 'week', label: Text(s['week'])),
                                    ButtonSegment(value: 'month', label: Text(s['month'])),
                                    ButtonSegment(value: 'all', label: Text(s['all_time'])),
                                  ],
                                  selected: {_period},
                                  onSelectionChanged: (value) => setState(() => _period = value.first),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IgnorePointer(
                            ignoring: tab != 0,
                            child: Opacity(
                              opacity: tab != 0 ? 0.4 : 1,
                              child: IconButton.outlined(
                                tooltip: _metric == 'points' ? s['by_points'] : s['by_solved'],
                                icon: Icon(_metric == 'points' ? Icons.bolt_rounded : Icons.task_alt_rounded),
                                onPressed: () => setState(() => _metric = _metric == 'points' ? 'solved' : 'points'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: controller,
                        children: [
                          _UsersList(key: ValueKey('u$_period$_metric'), period: _period, metric: _metric),
                          const _OlympiadPlayers(),
                          _PlacesList(key: ValueKey('s$_period'), path: '/api/stats/leaderboard/schools', period: _period, schools: true),
                          _PlacesList(key: ValueKey('c$_period'), path: '/api/stats/leaderboard/cities', period: _period, schools: false),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _RankBadge extends StatelessWidget {
  const _RankBadge(this.rank);

  final int rank;

  @override
  Widget build(BuildContext context) {
    final medal = switch (rank) { 1 => Palette.gold, 2 => Palette.silver, 3 => Palette.bronze, _ => null };
    final p = context.palette;
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: medal?.withValues(alpha: 0.18) ?? p.surface2,
        shape: BoxShape.circle,
      ),
      child: Text('$rank', style: TextStyle(fontWeight: FontWeight.w800, color: medal ?? p.muted, fontSize: 13)),
    );
  }
}

class _UsersList extends StatelessWidget {
  const _UsersList({super.key, required this.period, required this.metric});

  final String period;
  final String metric;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    final me = AppScope.of(context).user?.id;
    return AsyncView<List<J>>(
      load: () => api.getList('/api/stats/leaderboard', {'period': period, 'metric': metric, 'limit': 100}),
      builder: (context, rows, reload) => RefreshIndicator(
        onRefresh: reload,
        child: rows.isEmpty
            ? const EmptyList()
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: rows.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final row = rows[i];
                  final title = row.oN('title');
                  return AppCard(
                    color: row.i('user_id') == me ? p.primarySoft : null,
                    padding: const EdgeInsets.all(12),
                    onTap: () => push(context, UserScreen(userId: row.i('user_id'))),
                    child: Row(
                      children: [
                        _RankBadge(row.i('rank')),
                        const SizedBox(width: 10),
                        UserAvatar(name: row.s('name'), url: row.sN('avatar_url')),
                        const SizedBox(width: 10),
                        Expanded(child: _UserText(row: row, extra: title == null ? null : '${title.s('icon')} ${title.s('name')}')),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              metric == 'points' ? '${row.i('points')}' : '${row.i('solved_tasks')}',
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: p.primary),
                            ),
                            Text(
                              metric == 'points' ? s.f('tasks_count', [row.i('solved_tasks')]) : s.f('points_short', [row.i('points')]),
                              style: TextStyle(color: p.muted, fontSize: 11),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// ФИО + флаг, @логин, школа и город (дефис, если чего-то нет).
class _UserText extends StatelessWidget {
  const _UserText({required this.row, this.extra});

  final J row;
  final String? extra;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final teacher = row.s('role') == 'teacher';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${row.s('name')} ${flagEmoji(row.sN('country_code'))}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        Text(
          ['@${row.s('username')}', if (teacher) s['role_teacher'].toLowerCase(), if (extra != null) extra!].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: p.muted, fontSize: 12),
        ),
        Text(
          '${row.sN('school') ?? '—'}, ${row.sN('city') ?? '—'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: p.muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _OlympiadPlayers extends StatelessWidget {
  const _OlympiadPlayers();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final api = AppScope.read(context).api;
    return AsyncView<List<J>>(
      load: () => api.getList('/api/stats/leaderboard/olympiads', {'limit': 100}),
      builder: (context, rows, reload) => RefreshIndicator(
        onRefresh: reload,
        child: rows.isEmpty
            ? const EmptyList()
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: rows.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final row = rows[i];
                  final title = row.oN('title');
                  return AppCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => push(context, UserScreen(userId: row.i('user_id'))),
                    child: Row(
                      children: [
                        _RankBadge(row.i('rank')),
                        const SizedBox(width: 10),
                        UserAvatar(name: row.s('name'), url: row.sN('avatar_url')),
                        const SizedBox(width: 10),
                        Expanded(child: _UserText(row: row, extra: title == null ? null : '${title.s('icon')} ${title.s('name')}')),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('${row.i('rating')}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: p.primary)),
                            Text(
                              '🥇${row.i('gold')} 🥈${row.i('silver')} 🥉${row.i('bronze')}',
                              style: TextStyle(color: p.muted, fontSize: 11),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _PlacesList extends StatelessWidget {
  const _PlacesList({super.key, required this.path, required this.period, required this.schools});

  final String path;
  final String period;
  final bool schools;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    return AsyncView<List<J>>(
      load: () => api.getList(path, {'period': period}),
      builder: (context, rows, reload) => RefreshIndicator(
        onRefresh: reload,
        child: rows.isEmpty
            ? const EmptyList()
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: rows.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final row = rows[i];
                  final subtitle = schools
                      ? [row.sN('city'), s.f('students_count', [row.i('students')])].whereType<String>().join(' · ')
                      : s.f('students_schools', [row.i('students'), row.i('schools')]);
                  return AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        _RankBadge(row.i('rank')),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(schools ? row.s('school') : row.s('city'), style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(subtitle, style: TextStyle(color: p.muted, fontSize: 12)),
                            ],
                          ),
                        ),
                        Text('${row.i('points')}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: p.primary)),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
