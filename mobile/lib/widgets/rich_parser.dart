// Разбор упрощённого Markdown с формулами LaTeX для условий, подсказок и разборов.
// Поддерживается то, что встречается в задачах: абзацы, заголовки, списки, картинки,
// **жирный**, *курсив*, `код`, формулы $…$ и $$…$$.

sealed class RichBlock {
  const RichBlock();
}

class ParagraphBlock extends RichBlock {
  const ParagraphBlock(this.text);
  final String text;
}

class HeadingBlock extends RichBlock {
  const HeadingBlock(this.level, this.text);
  final int level;
  final String text;
}

class ListItemBlock extends RichBlock {
  const ListItemBlock(this.marker, this.text);
  final String marker;
  final String text;
}

class MathBlock extends RichBlock {
  const MathBlock(this.tex);
  final String tex;
}

class ImageBlock extends RichBlock {
  const ImageBlock(this.url, this.alt);
  final String url;
  final String alt;
}

// $$…$$ — блочная формула, только если не «склеена» с текстом: $a$$b$ — это две строчные.
final _displayMath = RegExp(r'(?:^|(?<=\s))\$\$([\s\S]+?)\$\$(?=\s|$)');
final _heading = RegExp(r'^(#{1,6})\s+(.*)$');
final _bullet = RegExp(r'^\s*[-*+]\s+(.*)$');
final _ordered = RegExp(r'^\s*(\d+)[.)]\s+(.*)$');
final _imageLine = RegExp(r'^!\[([^\]]*)\]\(([^)\s]+)(?:\s+"[^"]*")?\)$');
final _inlineImage = RegExp(r'!\[([^\]]*)\]\(([^)\s]+)(?:\s+"[^"]*")?\)');

List<RichBlock> parseBlocks(String source) {
  final blocks = <RichBlock>[];
  final text = source.replaceAll('\r\n', '\n');
  var last = 0;
  for (final match in _displayMath.allMatches(text)) {
    _parseLines(text.substring(last, match.start), blocks);
    final tex = match.group(1)!.trim();
    if (tex.isNotEmpty) blocks.add(MathBlock(tex));
    last = match.end;
  }
  _parseLines(text.substring(last), blocks);
  return blocks;
}

void _parseLines(String text, List<RichBlock> out) {
  final paragraph = <String>[];
  void flush() {
    if (paragraph.isEmpty) return;
    out.add(ParagraphBlock(paragraph.join('\n')));
    paragraph.clear();
  }

  for (final raw in text.split('\n')) {
    final line = raw.trimRight();
    final trimmed = line.trim();
    if (trimmed.isEmpty) {
      flush();
      continue;
    }
    final heading = _heading.firstMatch(trimmed);
    if (heading != null) {
      flush();
      out.add(HeadingBlock(heading.group(1)!.length, heading.group(2)!.trim()));
      continue;
    }
    final image = _imageLine.firstMatch(trimmed);
    if (image != null) {
      flush();
      out.add(ImageBlock(image.group(2)!, image.group(1)!));
      continue;
    }
    final bullet = _bullet.firstMatch(line);
    if (bullet != null) {
      flush();
      out.add(ListItemBlock('•', bullet.group(1)!.trim()));
      continue;
    }
    final ordered = _ordered.firstMatch(line);
    if (ordered != null) {
      flush();
      out.add(ListItemBlock('${ordered.group(1)}.', ordered.group(2)!.trim()));
      continue;
    }
    paragraph.add(trimmed);
  }
  flush();
}

enum InlineKind { text, math, code, image }

class InlineToken {
  const InlineToken(this.kind, this.text, {this.bold = false, this.italic = false, this.url});

  final InlineKind kind;
  final String text;
  final bool bold;
  final bool italic;
  final String? url;

  @override
  String toString() => '${kind.name}:$text${bold ? '+b' : ''}${italic ? '+i' : ''}';
}

List<InlineToken> parseInline(String source) {
  final out = <InlineToken>[];
  final buffer = StringBuffer();
  var bold = false;
  var italic = false;

  void flush() {
    if (buffer.isEmpty) return;
    out.add(InlineToken(InlineKind.text, buffer.toString(), bold: bold, italic: italic));
    buffer.clear();
  }

  var i = 0;
  while (i < source.length) {
    final c = source[i];
    final next = i + 1 < source.length ? source[i + 1] : '';

    if (c == r'\' && r'$*`\'.contains(next) && next.isNotEmpty) {
      buffer.write(next);
      i += 2;
      continue;
    }
    if (c == r'$') {
      final end = _closing(source, i + 1, r'$');
      if (end > i + 1) {
        flush();
        out.add(InlineToken(InlineKind.math, source.substring(i + 1, end).trim(), bold: bold, italic: italic));
        i = end + 1;
        continue;
      }
    }
    if (c == '`') {
      final end = source.indexOf('`', i + 1);
      if (end > i + 1) {
        flush();
        out.add(InlineToken(InlineKind.code, source.substring(i + 1, end)));
        i = end + 1;
        continue;
      }
    }
    if (c == '!' && next == '[') {
      final match = _inlineImage.matchAsPrefix(source, i);
      if (match != null) {
        flush();
        out.add(InlineToken(InlineKind.image, match.group(1)!, url: match.group(2)));
        i = match.end;
        continue;
      }
    }
    if (c == '*' && next == '*') {
      flush();
      bold = !bold;
      i += 2;
      continue;
    }
    // Одиночная звёздочка открывает курсив, только если за ней не пробел («2 * 3» — это умножение).
    if (c == '*' && (italic || (next.isNotEmpty && next != ' '))) {
      flush();
      italic = !italic;
      i += 1;
      continue;
    }
    buffer.write(c);
    i += 1;
  }
  flush();
  return out;
}

int _closing(String source, int from, String char) {
  for (var j = from; j < source.length; j++) {
    if (source[j] == r'\') {
      j++;
      continue;
    }
    if (source[j] == char) return j;
  }
  return -1;
}
