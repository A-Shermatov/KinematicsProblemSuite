import 'package:donish/api/json.dart';
import 'package:donish/app_state.dart';
import 'package:donish/widgets/streak_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

J _streak({int current = 0, bool solvedToday = false, bool atRisk = false, int freezes = 1, int best = 0}) => J({
      'current': current,
      'best': best,
      'freezes': freezes,
      'max_freezes': 2,
      'solved_today': solvedToday,
      'at_risk': atRisk,
      'next_freeze_in': 7 - current % 7,
      'week': [
        for (var i = 0; i < 7; i++)
          {
            'day': '2026-11-${14 + i}',
            'status': i == 6 ? (solvedToday ? 'solved' : 'today') : (i == 4 ? 'frozen' : (i >= 2 ? 'solved' : 'missed')),
          },
      ],
    });

Future<void> _pump(WidgetTester tester, J streak, {String lang = 'ru', VoidCallback? onSolve}) async {
  SharedPreferences.setMockInitialValues({'server_url': 'http://donish.test', 'lang': lang});
  final state = await AppState.load();
  await tester.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: StreakCard(streak: streak, onSolve: onSolve)))),
  ));
}

void main() {
  test('число дней с правильной формой слова', () {
    expect([1, 2, 5, 11, 21, 22, 112].map((n) => daysCount('ru', n)).toList(),
        ['1 день', '2 дня', '5 дней', '11 дней', '21 день', '22 дня', '112 дней']);
    expect([daysCount('en', 1), daysCount('en', 3), daysCount('tg', 3)], ['1 day', '3 days', '3 рӯз']);
  });

  test('сообщение зависит от того, решал ли ученик сегодня', () {
    expect(streakMessageKey(_streak()), 'streak_start');
    expect(streakMessageKey(_streak(current: 3, atRisk: true)), 'streak_at_risk');
    expect(streakMessageKey(_streak(current: 4, solvedToday: true)), 'streak_solved_today');
  });

  testWidgets('серия под угрозой: число, неделя, заморозки и кнопка', (tester) async {
    var tapped = false;
    await _pump(tester, _streak(current: 4, atRisk: true, best: 9), onSolve: () => tapped = true);
    expect(find.text('4 дня подряд'), findsOneWidget);
    expect(find.textContaining('до полуночи'), findsOneWidget);
    expect(find.textContaining('Заморозки: 1 из 2'), findsOneWidget);
    expect(find.textContaining('лучшая серия: 9 дней'), findsOneWidget);
    expect(find.text('❄️'), findsOneWidget);
    expect(find.text('сб'), findsOneWidget); // 2026-11-14 — суббота
    await tester.tap(find.text('Решить задачу'));
    expect(tapped, isTrue);
  });

  testWidgets('сегодня уже решено — кнопки нет; английский язык', (tester) async {
    await _pump(tester, _streak(current: 5, solvedToday: true), lang: 'en', onSolve: () {});
    expect(find.text('5 days in a row'), findsOneWidget);
    expect(find.text('Solve a task'), findsNothing);
  });
}
