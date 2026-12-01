import 'package:flutter/material.dart';

import 'app_state.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'screens/server_setup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();
  runApp(DonishApp(state: state));
  await state.restoreSession();
}

class DonishApp extends StatelessWidget {
  const DonishApp({super.key, required this.state});

  final AppState state;

  static const _seed = Color(0xFF4F46E5);

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'Donish',
        navigatorKey: state.navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: _seed, useMaterial3: true),
        darkTheme: ThemeData(colorSchemeSeed: _seed, brightness: Brightness.dark, useMaterial3: true),
        home: const _RootGate(),
      ),
    );
  }
}

/// Сервер не задан → настройка сервера; не вошли → вход; иначе — главный экран.
class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (!state.ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (state.baseUrl == null) return const ServerSetupScreen();
    if (state.user == null) return const LoginScreen();
    // Смена языка — заново загружаем экраны, чтобы задачи пришли на новом языке.
    return HomeScreen(key: ValueKey(state.lang));
  }
}
