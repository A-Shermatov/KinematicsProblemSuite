import 'package:flutter/material.dart';

import 'app_state.dart';
import 'screens/login.dart';
import 'screens/onboarding.dart';
import 'screens/server_setup.dart';
import 'screens/shell.dart';
import 'theme.dart';
import 'widgets/offline_banner.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();
  runApp(DonishApp(state: state));
  await state.restoreSession();
}

class DonishApp extends StatelessWidget {
  const DonishApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'Donish',
          navigatorKey: state.navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: state.themeMode,
          builder: (context, child) => OfflineFrame(child: child ?? const SizedBox.shrink()),
          home: const _RootGate(),
        ),
      ),
    );
  }
}

/// Сервер не задан → настройка сервера; не вошли → вход; новичок → знакомство; иначе — главный экран.
class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (!state.ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (state.baseUrl == null) return const ServerSetupScreen();
    if (state.user == null) return const LoginScreen();
    // Новичок сначала знакомится с платформой, иначе попал бы в пустой кабинет.
    if (state.user!.isStudent && state.user!.onboardingNeeded) return const OnboardingScreen();
    // Смена языка или роли — заново загружаем экраны, чтобы данные пришли на новом языке.
    return HomeShell(key: ValueKey('${state.lang}-${state.user!.id}-${state.user!.role}'));
  }
}
