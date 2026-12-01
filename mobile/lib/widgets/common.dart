import 'package:flutter/material.dart';

import '../l10n.dart';

/// Загружает данные, показывает индикатор или ошибку с кнопкой «Повторить».
class AsyncView<T> extends StatefulWidget {
  const AsyncView({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  T? _data;
  Object? _error;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      final data = await widget.load();
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
        _loaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loaded = true;
      });
    }
  }

  Future<void> _retry() async {
    setState(() {
      _loaded = false;
      _error = null;
    });
    await _fetch();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const LoadingView();
    if (_error != null && _data == null) return ErrorView(message: '$_error', onRetry: _retry);
    if (_error != null) {
      // Обновление не удалось, но старые данные есть — показываем их и сообщаем об ошибке.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _error == null) return;
        showError(context, _error!);
        _error = null;
      });
    }
    return widget.builder(context, _data as T, _fetch);
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator());
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.tonal(onPressed: onRetry, child: Text(S.of(context)['retry'])),
          ],
        ),
      ),
    );
  }
}

/// Пустой список, который всё равно можно потянуть вниз для обновления.
class EmptyList extends StatelessWidget {
  const EmptyList({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 120),
        Center(child: Text(S.of(context)['empty'], style: TextStyle(color: Theme.of(context).hintColor))),
      ],
    );
  }
}

class DifficultyBadge extends StatelessWidget {
  const DifficultyBadge(this.difficulty, {super.key});

  final int difficulty;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(999)),
      child: Text(
        '★ $difficulty',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSecondaryContainer),
      ),
    );
  }
}

/// Цвет, значок и подпись статуса решения.
({Color color, IconData icon, String label}) attemptStatusStyle(BuildContext context, String status) {
  final s = S.of(context);
  final scheme = Theme.of(context).colorScheme;
  return switch (status) {
    'correct' => (color: Colors.green.shade600, icon: Icons.check_circle, label: s['st_correct']),
    'incorrect' => (color: scheme.error, icon: Icons.cancel, label: s['st_incorrect']),
    'pending' => (color: Colors.orange.shade700, icon: Icons.hourglass_top, label: s['st_pending']),
    _ => (color: scheme.primary, icon: Icons.grading, label: s['st_graded']),
  };
}

String formatDateTime(DateTime value) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(value.day)}.${two(value.month)}.${value.year} ${two(value.hour)}:${two(value.minute)}';
}

void showError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
}
