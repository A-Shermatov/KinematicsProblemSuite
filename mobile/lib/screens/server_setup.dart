import 'package:flutter/material.dart';

import '../api/client.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../server_url.dart';

/// Первый экран: адрес бэкенда (например, http://192.168.1.25:8000 или https://api.donish.tj).
class ServerSetupScreen extends StatefulWidget {
  const ServerSetupScreen({super.key, this.initial = true});

  /// true — показан при первом запуске (без кнопки «назад»).
  final bool initial;

  @override
  State<ServerSetupScreen> createState() => _ServerSetupScreenState();
}

class _ServerSetupScreenState extends State<ServerSetupScreen> {
  static const _examples = ['http://192.168.1.25:8000', 'https://api.donish.tj'];

  late final TextEditingController _url = TextEditingController(text: AppScope.read(context).baseUrl ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final state = AppScope.read(context);
    final s = S(state.lang);
    final url = normalizeServerUrl(_url.text);
    if (url == null) {
      setState(() => _error = s['server_invalid']);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await state.api.checkServer(url);
      await state.setServer(url);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: widget.initial ? null : AppBar(title: Text(s['server_title'])),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (widget.initial) ...[
              const SizedBox(height: 32),
              Text('Donish', style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
            ],
            Text(s['server_intro'], style: theme.textTheme.bodyLarge),
            const SizedBox(height: 20),
            TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _connect(),
              decoration: InputDecoration(
                labelText: s['server_title'],
                hintText: _examples.first,
                errorText: _error,
                errorMaxLines: 3,
                prefixIcon: const Icon(Icons.dns_outlined),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final example in _examples)
                  ActionChip(
                    label: Text(example),
                    onPressed: () => setState(() {
                      _url.text = example;
                      _error = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(s['server_help'], style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _connect,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(s['connect']),
            ),
          ],
        ),
      ),
    );
  }
}
