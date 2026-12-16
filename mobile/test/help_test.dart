import 'package:donish/app_state.dart';
import 'package:donish/help_content.dart';
import 'package:donish/l10n.dart';
import 'package:donish/screens/help.dart';
import 'package:donish/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state(String lang) async {
  SharedPreferences.setMockInitialValues({'server_url': 'http://donish.test', 'lang': lang});
  final state = await AppState.load();
  state.ready = true;
  return state;
}

void main() {
  test('«Как это работает» есть на всех языках приложения с одинаковыми разделами', () {
    final ids = helpPages['ru']!.sections.map((s) => s.id).toList();
    expect(ids, contains('answer'));
    for (final lang in languages.keys) {
      final page = helpPages[lang];
      expect(page, isNotNull, reason: lang);
      expect(page!.sections.map((s) => s.id).toList(), ids, reason: lang);
    }
  });

  for (final lang in languages.keys) {
    testWidgets('экран «Как это работает» рисуется ($lang)', (tester) async {
      final state = await _state(lang);
      await tester.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(theme: buildTheme(Brightness.light), home: const HelpScreen(section: 'rating')),
      ));
      await tester.pumpAndSettle();
      expect(find.text(helpPages[lang]!.title), findsOneWidget);
      expect(find.text(S(lang)['how_it_works']), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
