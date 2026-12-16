import 'package:flutter/material.dart';

import '../api/json.dart';
import '../l10n.dart';
import '../theme.dart';

/// «день / дня / дней» после числа: по-русски три формы, по-английски две, по-таджикски одна.
String daysWord(String lang, int n) {
  switch (lang) {
    case 'en':
      return n.abs() == 1 ? 'day' : 'days';
    case 'tg':
      return 'рӯз';
  }
  final mod10 = n.abs() % 10, mod100 = n.abs() % 100;
  if (mod10 == 1 && mod100 != 11) return 'день';
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return 'дня';
  return 'дней';
}

String daysCount(String lang, int n) => '$n ${daysWord(lang, n)}';

/// Ключ строки l10n: что сказать ученику про серию прямо сейчас.
String streakMessageKey(J streak) {
  if (streak.b('solved_today')) return 'streak_solved_today';
  if (streak.b('at_risk')) return 'streak_at_risk';
  return 'streak_start';
}

/// Серия дней подряд с решённой задачей (ответ GET /api/streak): число, последние 7 дней, заморозки.
class StreakCard extends StatelessWidget {
  const StreakCard({super.key, required this.streak, this.onSolve});

  final J streak;
  final VoidCallback? onSolve;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final current = streak.i('current');
    final atRisk = streak.b('at_risk');
    const flame = Color(0xFFF97316);
    const ice = Color(0xFF0EA5E9);
    return Card(
      shape: atRisk
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: flame, width: 1.5))
          : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Opacity(opacity: current > 0 ? 1 : 0.35, child: const Text('🔥', style: TextStyle(fontSize: 32))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        current > 0 ? s.f('streak_in_a_row', [daysCount(s.lang, current)]) : s['streak_none'],
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(s[streakMessageKey(streak)], style: TextStyle(color: p.muted, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final day in streak.l('week')) _Day(day: day, flame: flame, ice: ice),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '❄️ ${s.f('streak_freezes', [streak.i('freezes'), streak.i('max_freezes')])}'
              '${streak.i('best') > 0 ? ' · ${s.f('streak_best', [daysCount(s.lang, streak.i('best'))])}' : ''}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(s['streak_freeze_help'], style: TextStyle(color: p.muted, fontSize: 12)),
            if (onSolve != null && !streak.b('solved_today')) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: atRisk
                    ? FilledButton(onPressed: onSolve, child: Text(s['streak_solve']))
                    : OutlinedButton(onPressed: onSolve, child: Text(s['streak_solve'])),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.flame, required this.ice});

  final J day;
  final Color flame;
  final Color ice;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final status = day.s('status');
    final date = DateTime.tryParse(day.s('day'));
    final weekday = date == null ? '' : s['weekday_${date.weekday}'];
    final (Color bg, String icon, BoxBorder? border) = switch (status) {
      'solved' => (flame.withValues(alpha: 0.15), '🔥', null),
      'frozen' => (ice.withValues(alpha: 0.15), '❄️', null),
      'today' => (Colors.transparent, '', Border.all(color: flame, width: 2)),
      _ => (p.surface2, '', null),
    };
    return Semantics(
      label: '$weekday: ${s['streak_day_$status']}',
      child: Column(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: border),
            child: Text(icon, style: const TextStyle(fontSize: 16)),
          ),
          const SizedBox(height: 4),
          Text(weekday, style: TextStyle(color: p.muted, fontSize: 11)),
        ],
      ),
    );
  }
}
