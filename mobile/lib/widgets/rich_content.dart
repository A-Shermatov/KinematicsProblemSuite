import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import '../app_state.dart';
import 'rich_parser.dart';

/// Показывает текст задачи: Markdown, формулы и картинки с сервера.
class RichContent extends StatelessWidget {
  const RichContent(this.source, {super.key, this.style});

  final String source;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyLarge ?? const TextStyle(fontSize: 16);
    final blocks = parseBlocks(source);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < blocks.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == blocks.length - 1 ? 0 : 8),
            child: _block(context, blocks[i], base),
          ),
      ],
    );
  }

  Widget _block(BuildContext context, RichBlock block, TextStyle base) {
    return switch (block) {
      ParagraphBlock(:final text) => Text.rich(TextSpan(children: _spans(context, text, base))),
      HeadingBlock(:final level, :final text) => Text.rich(
          TextSpan(
            children: _spans(
              context,
              text,
              base.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: (base.fontSize ?? 16) * (level <= 1 ? 1.3 : (level == 2 ? 1.18 : 1.08)),
              ),
            ),
          ),
        ),
      ListItemBlock(:final marker, :final text) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 24, child: Text(marker, style: base)),
            Expanded(child: Text.rich(TextSpan(children: _spans(context, text, base)))),
          ],
        ),
      MathBlock(:final tex) => Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Math.tex(
              tex,
              mathStyle: MathStyle.display,
              textStyle: base,
              onErrorFallback: (_) => Text('\$\$$tex\$\$', style: base),
            ),
          ),
        ),
      ImageBlock(:final url) => NetImage(url),
    };
  }

  List<InlineSpan> _spans(BuildContext context, String text, TextStyle base) {
    final scheme = Theme.of(context).colorScheme;
    return [
      for (final token in parseInline(text))
        switch (token.kind) {
          InlineKind.text => TextSpan(
              text: token.text,
              style: base.copyWith(
                fontWeight: token.bold ? FontWeight.w700 : null,
                fontStyle: token.italic ? FontStyle.italic : null,
              ),
            ),
          InlineKind.math => WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Math.tex(
                token.text,
                mathStyle: MathStyle.text,
                textStyle: base,
                onErrorFallback: (_) => Text('\$${token.text}\$', style: base),
              ),
            ),
          InlineKind.code => TextSpan(
              text: token.text,
              style: base.copyWith(fontFamily: 'monospace', backgroundColor: scheme.surfaceContainerHighest),
            ),
          InlineKind.image => WidgetSpan(child: NetImage(token.url ?? '')),
        },
    ];
  }
}

/// Картинка с сервера (относительные пути /uploads/… дополняются адресом сервера).
class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.height});

  final String url;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final resolved = AppScope.read(context).resolveUrl(url);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        resolved,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stack) => const Padding(
          padding: EdgeInsets.all(8),
          child: Icon(Icons.broken_image_outlined),
        ),
      ),
    );
  }
}
