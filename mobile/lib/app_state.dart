import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/client.dart';
import 'api/models.dart';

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

  String? baseUrl;
  String lang = 'ru';
  ThemeMode themeMode = ThemeMode.system;
  String? accessToken;
  String? refreshToken;
  User? user;

  /// false, пока восстанавливается сессия при запуске.
  bool ready = false;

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
