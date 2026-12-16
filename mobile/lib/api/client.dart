import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../app_state.dart';
import '../l10n.dart';
import 'json.dart';
import 'models.dart';

/// Ошибка запроса с текстом, который можно показать пользователю.
class ApiException implements Exception {
  const ApiException(this.status, this.message);

  final int? status;
  final String message;

  @override
  String toString() => message;
}

/// Сервер недоступен: ответ сохранён на телефоне и уйдёт на сервер после подключения.
class OfflineQueued extends ApiException {
  const OfflineQueued(String message) : super(null, message);
}

/// Клиент API: адрес сервера, токены, язык (X-Lang) и автоматический refresh при 401.
class ApiClient {
  ApiClient(this._state);

  final AppState _state;
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
  Future<bool>? _refreshing;

  S get _s => S(_state.lang);

  /// Для тестов: подменить сетевой слой.
  @visibleForTesting
  set httpClientAdapter(HttpClientAdapter adapter) => _dio.httpClientAdapter = adapter;

  // ---------- Сервер ----------

  /// Проверяет, что по адресу отвечает бэкенд Donish (GET /api/health).
  Future<void> checkServer(String baseUrl) async {
    try {
      final res = await _dio.get<dynamic>(
        '$baseUrl/api/health',
        options: Options(receiveTimeout: const Duration(seconds: 8), sendTimeout: const Duration(seconds: 8)),
      );
      final data = res.data;
      if (data is! Map || data['status'] != 'ok') throw ApiException(res.statusCode, _s['server_not_donish']);
    } on DioException catch (e) {
      if (e.response != null && e.response!.statusCode == 404) throw ApiException(404, _s['server_not_donish']);
      throw ApiException(e.response?.statusCode, _message(e, baseUrl));
    }
  }

  // ---------- Вход ----------

  Future<Json> login(String username, String password) async =>
      await send('POST', '/api/auth/login', body: {'username': username, 'password': password}, auth: false)
          as Json;

  Future<void> register({
    required String username,
    required String password,
    required String firstName,
    required String lastName,
  }) async {
    await send(
      'POST',
      '/api/auth/register',
      body: {'username': username, 'password': password, 'first_name': firstName, 'last_name': lastName},
      auth: false,
    );
  }

  Future<void> logout(String refreshToken) async {
    await send('POST', '/api/auth/logout', body: {'refresh_token': refreshToken}, auth: false);
  }

  Future<User> me() async => User.fromJson(await send('GET', '/api/users/me') as Json);

  /// Первый вход: класс, предметы и цель. Пустые значения — шаг пропущен.
  Future<User> saveOnboarding({int? grade, List<int> subjectIds = const [], String? goal}) async => User.fromJson(
        await send('PUT', '/api/users/me/onboarding', body: {'grade': grade, 'subject_ids': subjectIds, 'goal': goal})
            as Json,
      );

  /// Лёгкая задача для новичка; null — предложить нечего. [skip] — «другая задача».
  Future<Task?> starterTask({int? skip}) async {
    final data = await send('GET', '/api/users/me/starter-task', query: {'skip': skip});
    return data is Json ? Task.fromJson(data) : null;
  }

  // ---------- Задачи ----------

  Future<List<Subject>> subjects() async => _list(await send('GET', '/api/subjects'), Subject.fromJson);

  Future<List<Topic>> topics(int subjectId) async =>
      _list(await send('GET', '/api/themes', query: {'subject_id': subjectId}), Topic.fromJson);

  Future<List<Task>> tasks({
    int? topicId,
    int? subjectId,
    int? sourceId,
    int? authorId,
    String? search,
    String? progress,
  }) async =>
      _list(
        await send('GET', '/api/tasks', query: {
          'theme_id': topicId,
          'subject_id': subjectId,
          'source_id': sourceId,
          'author_id': authorId,
          'search': search,
          'progress': progress,
          'limit': 1000,
        }),
        Task.fromJson,
      );

  Future<Task> task(int id) async => Task.fromJson(await send('GET', '/api/tasks/$id') as Json);

  Future<TaskHelp> taskHelp(int id) async => TaskHelp.fromJson(await send('GET', '/api/tasks/$id/help') as Json);

  /// Открыть следующую подсказку (снижает очки за задачу).
  Future<TaskHelp> openHint(int taskId) async =>
      TaskHelp.fromJson(await send('POST', '/api/tasks/$taskId/hints') as Json);

  // ---------- Решения ----------

  Future<List<Attempt>> attempts({int? taskId, int limit = 100}) async => _list(
        await send('GET', '/api/attempts', query: {'scope': 'mine', if (taskId != null) 'task_id': taskId, 'limit': limit}),
        Attempt.fromJson,
      );

  /// Отправить ответ. Если сервер недоступен, текстовый ответ ставится в очередь ([OfflineQueued]).
  Future<Attempt> submit(int taskId, String answer, String? imagePath, {bool queueIfOffline = true}) async {
    try {
      final data = await send(
        'POST',
        '/api/attempts',
        form: () async => FormData.fromMap({
          'task_id': '$taskId',
          'answer': answer,
          if (imagePath != null) 'image': await MultipartFile.fromFile(imagePath, filename: imagePath.split('/').last),
        }),
      );
      return Attempt.fromJson(data as Json);
    } on ApiException catch (e) {
      if (!queueIfOffline || e.status != null || !_state.isOffline) rethrow;
      // Фото не храним: файл из галереи или камеры может исчезнуть до подключения.
      if (imagePath != null) throw ApiException(null, _s['offline_photo']);
      await _state.offline.enqueue(taskId, answer);
      _state.queueChanged();
      throw OfflineQueued(_s['offline_queued']);
    }
  }

  /// Открыть подсказку к неверному ответу (снижает очки, как обычная подсказка).
  Future<Attempt> openMistakeHint(int attemptId) async =>
      Attempt.fromJson(await send('POST', '/api/attempts/$attemptId/hint') as Json);

  // ---------- Общие запросы (JSON-обёртка J) ----------

  Future<J> getJ(String path, [Map<String, dynamic>? query]) async => J(await send('GET', path, query: query) as Json);

  Future<List<J>> getList(String path, [Map<String, dynamic>? query]) async =>
      jList(await send('GET', path, query: _clean(query)));

  Future<J?> postJ(String path, [Object? body, Map<String, dynamic>? query]) async =>
      _maybeJ(await send('POST', path, body: body, query: query));

  Future<J?> putJ(String path, [Object? body]) async => _maybeJ(await send('PUT', path, body: body));

  Future<J?> patchJ(String path, [Object? body]) async => _maybeJ(await send('PATCH', path, body: body));

  Future<void> delete(String path) async => send('DELETE', path);

  /// multipart/form-data: строки как есть, [files] — поле → путь к файлу.
  Future<J?> upload(String method, String path, {Map<String, String> fields = const {}, Map<String, String> files = const {}}) async =>
      _maybeJ(
        await send(
          method,
          path,
          form: () async => FormData.fromMap({
            ...fields,
            for (final entry in files.entries)
              entry.key: await MultipartFile.fromFile(entry.value, filename: entry.value.split('/').last),
          }),
        ),
      );

  J? _maybeJ(dynamic data) => data is Map ? J(data.cast<String, dynamic>()) : null;

  Map<String, dynamic>? _clean(Map<String, dynamic>? query) =>
      query == null ? null : {for (final e in query.entries) if (e.value != null && e.value != '') e.key: e.value};

  // ---------- Внутреннее ----------

  List<T> _list<T>(dynamic data, T Function(Json) fromJson) => [for (final item in data as List) fromJson(item as Json)];

  Future<dynamic> send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
    Future<FormData> Function()? form,
    bool auth = true,
    bool retry = true,
  }) async {
    final base = _state.baseUrl;
    if (base == null) throw ApiException(null, _s['no_connection']);
    final token = _state.accessToken;
    final cacheKey = method == 'GET' && auth ? _cacheKey(path, query) : null;
    try {
      final res = await _dio.request<dynamic>(
        '$base$path',
        data: form != null ? await form() : body,
        queryParameters: _clean(query),
        options: Options(
          method: method,
          headers: {
            'X-Lang': _state.lang,
            if (auth && token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );
      _state.reportReachable(true);
      if (cacheKey != null) await _state.offline.write(cacheKey, res.data);
      return res.data;
    } on DioException catch (e) {
      if (e.response == null && e.type != DioExceptionType.cancel) {
        _state.reportReachable(false);
        // Без связи отдаём то, что сервер прислал в прошлый раз.
        if (cacheKey != null && _state.offline.has(cacheKey)) return _state.offline.read(cacheKey);
      }
      final status = e.response?.statusCode;
      if (status == 401 && auth && retry && _state.refreshToken != null) {
        if (await _refresh()) {
          return send(method, path, query: query, body: body, form: form, auth: auth, retry: false);
        }
        await _state.forceLogout();
      }
      throw ApiException(status, _message(e, base));
    }
  }

  /// Ключ кэша: язык влияет на содержимое (условия задач), поэтому входит в ключ.
  String _cacheKey(String path, Map<String, dynamic>? query) {
    final params = _clean(query)?.entries.toList() ?? [];
    params.sort((a, b) => a.key.compareTo(b.key));
    return '${_state.lang}|$path?${params.map((e) => '${e.key}=${e.value}').join('&')}';
  }

  /// Один refresh на все одновременные запросы, получившие 401.
  Future<bool> _refresh() => _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<bool> _doRefresh() async {
    final refresh = _state.refreshToken;
    if (refresh == null) return false;
    try {
      final data = await send('POST', '/api/auth/refresh', body: {'refresh_token': refresh}, auth: false);
      await _state.saveTokens(data as Json);
      return true;
    } on ApiException {
      return false;
    }
  }

  String _message(DioException e, String base) {
    final response = e.response;
    if (response == null) return _s.f('server_unreachable', [base]);
    final data = response.data;
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      if (detail is List && detail.isNotEmpty) {
        return detail.map((d) => d is Map ? '${d['msg'] ?? ''}' : '$d').where((m) => m.isNotEmpty).join('\n');
      }
    }
    return 'HTTP ${response.statusCode}';
  }
}
