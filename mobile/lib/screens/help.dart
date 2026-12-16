import 'package:flutter/material.dart';

import '../app_state.dart';
import '../help_content.dart';
import '../theme.dart';
import '../widgets/rich_content.dart';

/// «Как это работает»: ответ с единицами, подсказки, разбор, классы, олимпиады и рейтинг.
/// Тексты те же, что на сайте (lib/help_content.dart генерируется из фронтенда).
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key, this.section});

  /// Раздел, к которому сразу прокрутить, например 'answer'.
  final String? section;

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final _keys = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    final section = widget.section;
    if (section != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _keys[section]?.currentContext;
        if (target != null) Scrollable.ensureVisible(target);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = helpPages[AppScope.of(context).lang] ?? helpPages['ru']!;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(page.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(page.intro, style: TextStyle(color: context.palette.muted)),
            const SizedBox(height: 12),
            for (final section in page.sections)
              Card(
                key: _keys.putIfAbsent(section.id, GlobalKey.new),
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${section.icon} ${section.title}', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      RichContent(section.body),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
