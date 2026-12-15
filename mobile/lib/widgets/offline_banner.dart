import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';

/// Полоса «Нет связи с сервером» над всеми экранами, пока сервер недоступен.
class OfflineFrame extends StatelessWidget {
  const OfflineFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (!state.isOffline || state.user == null) return child;
    return Column(
      children: [
        const OfflineBanner(),
        // Полоса уже заняла место под строкой состояния — экранам ниже отступ сверху не нужен.
        Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
      ],
    );
  }
}

class OfflineBanner extends StatefulWidget {
  const OfflineBanner({super.key});

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<OfflineBanner> {
  bool _checking = false;

  Future<void> _retry() async {
    setState(() => _checking = true);
    await AppScope.read(context).retryConnection();
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final pending = AppScope.of(context).offline.queue.length;
    return Material(
      color: p.warningSoft,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
          child: Row(
            children: [
              Icon(Icons.cloud_off_rounded, color: p.warning, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['offline_title'], style: TextStyle(fontWeight: FontWeight.w700, color: p.fg)),
                    Text(
                      pending > 0 ? s.f('offline_pending', [pending]) : s['offline_text'],
                      style: TextStyle(fontSize: 12, color: p.muted),
                    ),
                  ],
                ),
              ),
              _checking
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : TextButton(onPressed: _retry, child: Text(s['retry'])),
            ],
          ),
        ),
      ),
    );
  }
}
