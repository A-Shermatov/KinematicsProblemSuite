import 'package:flutter/material.dart';

import '../api/json.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'olympiads.dart';

/// Профиль другого пользователя: место, достижения, рейтинг олимпиад и его история.
class UserScreen extends StatelessWidget {
  const UserScreen({super.key, required this.userId});

  final int userId;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(),
      body: AsyncView<(J, J)>(
        load: () async {
          final results = await Future.wait([api.getJ('/api/users/$userId'), api.getJ('/api/stats/achievements/$userId')]);
          return (results[0], results[1]);
        },
        builder: (context, data, reload) {
          final (user, achievements) = data;
          final p = context.palette;
          final name = [user.s('first_name'), user.s('last_name')].where((x) => x.isNotEmpty).join(' ');
          final place = [user.sN('school'), user.sN('city') ?? user.sN('region_name')].whereType<String>().join(', ');
          final title = achievements.oN('title');
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(child: UserAvatar(name: name, url: user.sN('avatar_url'), radius: 44)),
                const SizedBox(height: 12),
                Text(
                  '$name ${flagEmoji(user.sN('country_code'))}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text('@${user.s('username')}', textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
                if (place.isNotEmpty) Text(place, textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 13)),
                if (title != null) ...[
                  const SizedBox(height: 8),
                  Center(child: TitleBadge(icon: title.s('icon'), name: title.s('name'))),
                ],
                const SizedBox(height: 16),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.45,
                  children: [
                    StatTile(icon: Icons.task_alt_rounded, value: '${achievements.i('solved_tasks')}', label: s['stat_solved'], color: p.success),
                    StatTile(icon: Icons.bolt_rounded, value: '${achievements.i('points')}', label: s['points_label'], color: p.warning),
                    StatTile(
                      icon: Icons.trending_up_rounded,
                      value: achievements.iN('rating') == null ? '—' : '${achievements.i('rating')}',
                      label: s['olympiad_rating'],
                    ),
                    StatTile(
                      icon: Icons.emoji_events_rounded,
                      value: '${achievements.i('olympiad_prizes')}',
                      label: s.f('olympiads_prizes', [achievements.i('olympiads')]),
                      color: Palette.gold,
                    ),
                  ],
                ),
                if (achievements.l('history').isNotEmpty) ...[
                  SectionTitle(s['rating_history']),
                  for (final item in achievements.l('history').reversed) ...[
                    AppCard(
                      padding: const EdgeInsets.all(12),
                      onTap: () => push(context, OlympiadScreen(olympiadId: item.i('olympiad_id'))),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.s('title'), style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(
                                  s.f('place_of', [item.i('place'), item.i('participants')]),
                                  style: TextStyle(color: p.muted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          _Delta(oldValue: item.i('old_rating'), newValue: item.i('new_rating')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Delta extends StatelessWidget {
  const _Delta({required this.oldValue, required this.newValue});

  final int oldValue;
  final int newValue;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final delta = newValue - oldValue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text('$newValue', style: const TextStyle(fontWeight: FontWeight.w800)),
        Text(delta >= 0 ? '+$delta' : '$delta', style: TextStyle(color: delta >= 0 ? p.success : p.danger, fontSize: 12)),
      ],
    );
  }
}
