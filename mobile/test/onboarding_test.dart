import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:donish/api/models.dart';
import 'package:donish/app_state.dart';
import 'package:donish/main.dart';
import 'package:donish/screens/onboarding.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Поддельный сервер: отдаёт список предметов, на остальное — пустой ответ.
class _FakeServer implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
      RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final Object body = options.uri.path == '/api/subjects'
        ? [
            {'id': 1, 'title': 'Физика', 'themes_count': 3},
            {'id': 2, 'title': 'Математика', 'themes_count': 2},
          ]
        : <Object>[];
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

Future<AppState> _state(User user, {String lang = 'ru'}) async {
  SharedPreferences.setMockInitialValues({'server_url': 'http://donish.test', 'lang': lang});
  final state = await AppState.load();
  state
    ..ready = true
    ..accessToken = 'token'
    ..user = user;
  state.api.httpClientAdapter = _FakeServer();
  return state;
}

User _user({String role = 'student', bool onboardingNeeded = true}) => User(
      id: 1,
      username: 'ali',
      firstName: 'Али',
      lastName: '',
      role: role,
      onboardingNeeded: onboardingNeeded,
    );

void main() {
  test('класс из названия школьного класса', () {
    expect(gradeFromTitle('9 «Б»'), 9);
    expect(gradeFromTitle('10-А, физика'), 10);
    expect(gradeFromTitle('Физика, 11 класс'), 11);
    expect(gradeFromTitle('7кл'), 7);
    expect(gradeFromTitle('Группа 2024'), isNull);
    expect(gradeFromTitle('5 «А»'), isNull);
    expect(gradeFromTitle(null), isNull);
  });

  test('пользователь с сервера: класс, цель, предметы', () {
    final user = User.fromJson({
      'id': 3,
      'username': 'ali',
      'first_name': 'Али',
      'last_name': '',
      'role': 'student',
      'grade': 8,
      'goal': 'olympiad',
      'subject_ids': [1, 2],
      'onboarding_needed': false,
    });
    expect(user.grade, 8);
    expect(user.goal, 'olympiad');
    expect(user.subjectIds, [1, 2]);
    expect(user.onboardingNeeded, isFalse);
    expect(User.fromJson({'id': 1, 'role': 'student'}).onboardingNeeded, isFalse);
  });

  testWidgets('новичок видит знакомство: шаг с выбором класса', (tester) async {
    await tester.pumpWidget(DonishApp(state: await _state(_user())));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('В каком вы классе?'), findsOneWidget);
    expect(find.text('Шаг 1 из 3'), findsOneWidget);

    // «Дальше» доступно только после выбора класса.
    FilledButton next() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Дальше'));
    expect(next().onPressed, isNull);
    await tester.tap(find.text('9'));
    await tester.pumpAndSettle();
    expect(next().onPressed, isNotNull);

    // Шаг 2: предметы пришли с сервера.
    await tester.tap(find.widgetWithText(FilledButton, 'Дальше'));
    await tester.pumpAndSettle();
    expect(find.text('Шаг 2 из 3'), findsOneWidget);
    expect(find.text('Физика'), findsOneWidget);
    expect(find.text('Математика'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('знакомство на таджикском', (tester) async {
    await tester.pumpWidget(DonishApp(state: await _state(_user(), lang: 'tg')));
    await tester.pumpAndSettle();
    expect(find.text('Шумо дар синфи чандум мехонед?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('учителю и прошедшему знакомство — сразу главный экран', (tester) async {
    await tester.pumpWidget(DonishApp(state: await _state(_user(role: 'teacher'))));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsNothing);
    await tester.pumpWidget(DonishApp(state: await _state(_user(onboardingNeeded: false))));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsNothing);
  });
}
