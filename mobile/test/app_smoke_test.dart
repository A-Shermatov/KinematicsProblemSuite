import 'package:donish/app_state.dart';
import 'package:donish/main.dart';
import 'package:donish/screens/manage_tasks.dart';
import 'package:donish/theme.dart';
import 'package:donish/widgets/markdown_field.dart';
import 'package:donish/widgets/rich_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final state = await AppState.load();
  state.ready = true;
  return state;
}

Widget _wrap(AppState state, Widget child, Brightness brightness) => AppScope(
      state: state,
      child: MaterialApp(theme: buildTheme(brightness), home: Scaffold(body: SingleChildScrollView(child: child))),
    );

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('первый запуск — экран адреса сервера ($brightness)', (tester) async {
      final state = await _state({'theme_mode': brightness == Brightness.dark ? 'dark' : 'light'});
      await tester.pumpWidget(DonishApp(state: state));
      await tester.pump();
      expect(find.text('Donish'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('сервер задан, не вошли — экран входа ($brightness)', (tester) async {
      final state = await _state({'server_url': 'http://192.168.1.25:8000', 'lang': 'tg'});
      await tester.pumpWidget(DonishApp(state: state));
      await tester.pump();
      expect(find.text('Ворид шудан'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('условие с формулами и списками рисуется ($brightness)', (tester) async {
      final state = await _state({'server_url': 'http://localhost:8000'});
      await tester.pumpWidget(
        _wrap(
          state,
          const RichContent('# Задача\nТело движется со скоростью \$v_0 = 5\$ м/с.\n\n\$\$s = v_0 t + \\frac{at^2}{2}\$\$\n- **дано**\n- *найти*'),
          brightness,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('редактор формул и справочник ($brightness)', (tester) async {
      final state = await _state({'server_url': 'http://localhost:8000'});
      final controller = TextEditingController(text: 'Скорость ');
      await tester.pumpWidget(_wrap(state, MarkdownField(controller: controller, label: 'Условие'), brightness));
      await tester.tap(find.text('ƒx'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Math).first);
      await tester.pumpAndSettle();
      expect(controller.text.contains(r'$'), isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  test('вставка LaTeX: вне формулы оборачивается в \$…\$, курсор внутри скобок', () {
    final controller = TextEditingController(text: 'v = ');
    controller.selection = const TextSelection.collapsed(offset: 4);
    insertLatex(controller, r'\frac{}{}');
    expect(controller.text, r'v = $\frac{}{}$');
    expect(controller.selection.baseOffset, 'v = \$\\frac{'.length);
    final inside = TextEditingController(text: r'$a + $');
    inside.selection = const TextSelection.collapsed(offset: 5);
    insertLatex(inside, r'\alpha');
    expect(inside.text, r'$a + \alpha$');
    final after = TextEditingController(text: r'$\alpha$');
    after.selection = const TextSelection.collapsed(offset: 8);
    insertLatex(after, r'\beta');
    expect(after.text, r'$\alpha\beta$');
  });

  test('редактор задачи доступен как экран', () {
    expect(const TaskEditorScreen(), isA<StatefulWidget>());
  });
}
