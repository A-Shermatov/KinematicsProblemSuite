import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:donish/api/client.dart';
import 'package:donish/api/models.dart';
import 'package:donish/app_state.dart';
import 'package:donish/offline.dart';
import 'package:donish/widgets/offline_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Поддельный сервер: отвечает, пока [online], иначе — как будто сети нет.
class _FakeServer implements HttpClientAdapter {
  bool online = true;
  final submitted = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (!online) throw DioException.connectionError(requestOptions: options, reason: 'нет сети');
    Object body;
    final path = options.uri.path;
    if (path == '/api/health') {
      body = {'status': 'ok'};
    } else if (path == '/api/attempts' && options.method == 'POST') {
      final form = utf8.decode(await requestStream!.expand((chunk) => chunk).toList());
      final answer = RegExp(r'name="answer"\r\n\r\n([^\r]*)').firstMatch(form)?.group(1) ?? '';
      submitted.add(answer);
      body = {'id': submitted.length, 'task_id': 7, 'answer': answer, 'status': 'correct', 'created_at': '2026-12-15T10:00:00Z'};
    } else if (path == '/api/tasks/7') {
      body = {'id': 7, 'title': 'Поезд', 'condition': 'Найдите скорость', 'query': options.uri.query};
    } else {
      return ResponseBody.fromString('{"detail":"Не найдено"}', 404, headers: _json);
    }
    return ResponseBody.fromString(jsonEncode(body), 200, headers: _json);
  }

  static const _json = {
    Headers.contentTypeHeader: ['application/json'],
  };

  @override
  void close({bool force = false}) {}
}

Future<(AppState, _FakeServer)> _setup() async {
  SharedPreferences.setMockInitialValues({'server_url': 'http://donish.test'});
  final state = await AppState.load();
  state
    ..ready = true
    ..accessToken = 'token'
    ..user = User.fromJson({'id': 1, 'username': 'alice', 'first_name': 'Алиса', 'last_name': 'Ким', 'role': 'student'});
  final server = _FakeServer();
  state.api.httpClientAdapter = server;
  return (state, server);
}

void main() {
  test('без связи открытая задача берётся из кэша, а включается офлайн-режим', () async {
    final (state, server) = await _setup();
    final online = await state.api.getJ('/api/tasks/7');
    expect(online.s('title'), 'Поезд');
    expect(state.isOffline, isFalse);

    server.online = false;
    final cached = await state.api.getJ('/api/tasks/7');
    expect(cached.s('title'), 'Поезд');
    expect(state.isOffline, isTrue);

    // То, что ни разу не открывали, без связи взять неоткуда.
    await expectLater(state.api.getJ('/api/tasks/8'), throwsA(isA<ApiException>()));

    server.online = true;
    expect(await state.retryConnection(), isTrue);
    expect(state.isOffline, isFalse);
  });

  test('ответ без связи ставится в очередь и уходит на сервер после подключения', () async {
    final (state, server) = await _setup();
    server.online = false;
    await expectLater(state.api.getJ('/api/tasks/7'), throwsA(isA<ApiException>()));
    expect(state.isOffline, isTrue);

    await expectLater(state.api.submit(7, '12 м/с', null), throwsA(isA<OfflineQueued>()));
    await expectLater(state.api.submit(7, '15 м/с', null), throwsA(isA<OfflineQueued>()));
    expect(state.offline.pendingFor(7).map((a) => a.answer), ['12 м/с', '15 м/с']);
    expect(server.submitted, isEmpty);

    // Решение с фото в очередь не ставим: файл может пропасть до подключения.
    final photo = File('${Directory.systemTemp.createTempSync('donish').path}/photo.jpg')..writeAsBytesSync([1, 2, 3]);
    await expectLater(
      state.api.submit(7, '', photo.path),
      throwsA(isA<ApiException>().having((e) => e is OfflineQueued, 'в очереди', isFalse)),
    );

    server.online = true;
    await state.retryConnection();
    await state.flushQueue();
    expect(server.submitted, ['12 м/с', '15 м/с']);
    expect(state.offline.queue, isEmpty);
    expect(state.isOffline, isFalse);
  });

  test('кэш вытесняет самые старые ответы и не хранит слишком большие', () async {
    SharedPreferences.setMockInitialValues({});
    final store = OfflineStore(await SharedPreferences.getInstance());
    for (var i = 0; i <= OfflineStore.maxEntries; i++) {
      await store.write('k$i', {'i': i});
    }
    expect(store.has('k0'), isFalse);
    expect(store.read('k${OfflineStore.maxEntries}'), {'i': OfflineStore.maxEntries});

    await store.write('big', 'x' * (OfflineStore.maxEntryLength + 1));
    expect(store.has('big'), isFalse);

    await store.enqueue(3, 'ответ');
    await store.clear();
    expect(store.has('k${OfflineStore.maxEntries}'), isFalse);
    expect(store.queue, isEmpty);
  });

  testWidgets('плашка «Нет связи» видна только без связи и показывает очередь', (tester) async {
    final (state, server) = await _setup();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) => MaterialApp(
            builder: (context, child) => OfflineFrame(child: child!),
            home: const Scaffold(body: Text('Главная')),
          ),
        ),
      ),
    );
    expect(find.text('Нет связи с сервером'), findsNothing);

    await tester.runAsync(() async {
      server.online = false;
      await expectLater(state.api.submit(7, '12 м/с', null), throwsA(isA<OfflineQueued>()));
    });
    await tester.pump();
    expect(find.text('Нет связи с сервером'), findsOneWidget);
    expect(find.textContaining('Ждут отправки ответов: 1'), findsOneWidget);
    expect(find.text('Главная'), findsOneWidget);

    await tester.runAsync(() async {
      server.online = true;
      state.reportReachable(true);
      await state.flushQueue();
    });
    await tester.pump();
    expect(find.text('Нет связи с сервером'), findsNothing);
    expect(server.submitted, ['12 м/с']);
  });
}
