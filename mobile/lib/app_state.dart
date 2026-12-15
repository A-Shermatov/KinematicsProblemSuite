import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/client.dart';
import 'api/models.dart';
import 'offline.dart';

/// Состояние приложения: адрес сервера, язык, токены и текущий пользователь.
class AppState extends ChangeNotifier {
  AppState._(this._prefs);

  static const _serverKey = 'server_url';
  static const _langKey = 'lang';
  static const _themeKey = 'theme_mode';
  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  static const _secure = FlutterSecureStorage();

  final SharedPreferences _prefs;
  final navigatorKey = GlobalKey<NavigatorState>();
  late final ApiClient api = ApiClient(this);
  late final OfflineStore offline = OfflineStore(_prefs);

  String? baseUrl;
  String lang = 'ru';
  ThemeMode themeMode = ThemeMode.system;
  String? accessToken;
  String? refreshToken;
  User? user;

  /// false, пока восстанавливается сессия при запуске.
  bool ready = false;

  /// Сервер не отвечает: экраны показывают сохранённые данные, ответы копятся в очереди.
  bool isOffline = false;

  /// Как часто проверять, не появилась ли связь.
  static const retryInterval = Duration(seconds: 20);
  Timer? _retryTimer;
  Future<void>? _flushing;

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final state = AppState._(prefs)
      ..baseUrl = prefs.getString(_serverKey)
      ..lang = prefs.getString(_langKey) ?? 'ru'
      ..themeMode = ThemeMode.values.firstWhere(
        (mode) => mode.name == prefs.getString(_themeKey),
        orElse: () => ThemeMode.system,
      );
    return state;
  }

  /// Если токены сохранены — заходим без пароля.
  Future<void> restoreSession() async {
    try {
      accessToken = await _secure.read(key: _accessKey);
      refreshToken = await _secure.read(key: _refreshKey);
      if (baseUrl != null && refreshToken != null) user = await api.me();
    } catch (_) {
      // Сервер недоступен или токены устарели — покажем экран входа.
      user = null;
    }
    ready = true;
    notifyListeners();
  }

  /// Вызывается после каждого запроса: ответил ли сервер.
  void reportReachable(bool reachable) {
    if (reachable) {
      _retryTimer?.cancel();
      _retryTimer = null;
      if (isOffline) {
        isOffline = false;
        notifyListeners();
      }
      if (offline.queue.isNotEmpty) unawaited(flushQueue());
    } else {
      _retryTimer ??= Timer.periodic(retryInterval, (_) => unawaited(retryConnection()));
      if (!isOffline) {
        isOffline = true;
        notifyListeners();
      }
    }
  }

  /// В очереди появился ответ — обновить плашку и экран задачи.
  void queueChanged() => notifyListeners();

  /// Проверяет связь с сервером (кнопка «Повторить» и таймер в офлайне).
  Future<bool> retryConnection() async {
    final base = baseUrl;
    if (base == null) return false;
    try {
      await api.checkServer(base);
      reportReachable(true);
      return true;
    } on ApiException {
      return false;
    }
  }

  /// Отправляет ответы, накопленные без связи. Один проход за раз.
  Future<void> flushQueue() => _flushing ??= _flush().whenComplete(() => _flushing = null);

  Future<void> _flush() async {
    if (user == null) return;
    var changed = false;
    for (final item in offline.queue) {
      try {
        await api.submit(item.taskId, item.answer, null, queueIfOffline: false);
      } on ApiException catch (e) {
        // Нет связи — попробуем позже. Ошибку сервера (задачу удалили и т. п.) повторять бессмысленно.
        if (e.status == null) break;
      }
      await offline.remove(item.id);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// Абсолютный адрес картинки: сервер отдаёт пути вида /uploads/….
  String resolveUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    return '${baseUrl ?? ''}${url.startsWith('/') ? '' : '/'}$url';
  }

  Future<void> setServer(String url) async {
    baseUrl = url;
    await _prefs.setString(_serverKey, url);
    // Токены относятся к старому серверу.
    await _clearSession();
    _popToRoot();
    notifyListeners();
  }

  Future<void> setLang(String value) async {
    lang = value;
    await _prefs.setString(_langKey, value);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    await _prefs.setString(_themeKey, mode.name);
    notifyListeners();
  }

  /// Пользователь изменил профиль (имя, место, аватар).
  void updateUser(User value) {
    user = value;
    notifyListeners();
  }

  /// Ответ /auth/login или /auth/refresh: токены и пользователь.
  Future<void> saveTokens(Json pair) async {
    accessToken = pair['access_token'] as String?;
    refreshToken = pair['refresh_token'] as String?;
    final userJson = pair['user'];
    if (userJson is Json) user = User.fromJson(userJson);
    try {
      await _secure.write(key: _accessKey, value: accessToken);
      await _secure.write(key: _refreshKey, value: refreshToken);
    } catch (_) {
      // Без сохранения просто придётся войти заново после перезапуска.
    }
  }

  Future<void> signIn(Json pair) async {
    await saveTokens(pair);
    _popToRoot();
    notifyListeners();
  }

  Future<void> logout() async {
    final refresh = refreshToken;
    if (refresh != null) {
      try {
        await api.logout(refresh);
      } catch (_) {
        // Выходим локально, даже если сервер недоступен.
      }
    }
    await forceLogout();
  }

  /// Выход без запроса к серверу (например, refresh-токен истёк).
  Future<void> forceLogout() async {
    await _clearSession();
    _popToRoot();
    notifyListeners();
  }

  Future<void> _clearSession() async {
    accessToken = null;
    refreshToken = null;
    user = null;
    // Кэш и неотправленные ответы принадлежат прежнему аккаунту и серверу.
    _retryTimer?.cancel();
    _retryTimer = null;
    isOffline = false;
    await offline.clear();
    try {
      await _secure.delete(key: _accessKey);
      await _secure.delete(key: _refreshKey);
    } catch (_) {
      // Хранилище недоступно — токены и так забыты в памяти.
    }
  }

  void _popToRoot() => navigatorKey.currentState?.popUntil((route) => route.isFirst);
}

/// Даёт доступ к [AppState] из любого виджета и перестраивает его при изменениях.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  /// С подпиской на изменения — для build().
  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Без подписки — для обработчиков и initState().
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
