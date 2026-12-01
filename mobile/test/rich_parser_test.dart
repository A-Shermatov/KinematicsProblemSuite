import 'package:donish/server_url.dart';
import 'package:donish/widgets/rich_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseBlocks', () {
    test('абзацы, формулы, картинки, списки', () {
      final blocks = parseBlocks(
        '# Задача\n'
        'Тело движется со скоростью \$v = 5\$ м/с.\nВторая строка.\n\n'
        '\$\$s = vt\$\$\n'
        '![рисунок](/uploads/tasks/a.png)\n'
        '- первый\n'
        '2) второй',
      );
      expect(blocks[0], isA<HeadingBlock>());
      expect((blocks[1] as ParagraphBlock).text, 'Тело движется со скоростью \$v = 5\$ м/с.\nВторая строка.');
      expect((blocks[2] as MathBlock).tex, 's = vt');
      expect((blocks[3] as ImageBlock).url, '/uploads/tasks/a.png');
      expect((blocks[4] as ListItemBlock).marker, '•');
      expect((blocks[5] as ListItemBlock).marker, '2.');
    });
  });

  test('склеенные строчные формулы не становятся блочной', () {
    final blocks = parseBlocks(r'$\alpha$$\beta$$\gamma$');
    expect(blocks.single, isA<ParagraphBlock>());
    expect(parseInline((blocks.single as ParagraphBlock).text).where((t) => t.kind == InlineKind.math).length, 3);
    expect(parseBlocks('до\n\$\$x^2\$\$\nпосле')[1], isA<MathBlock>());
  });

  group('parseInline', () {
    test('формулы, жирный, курсив', () {
      final tokens = parseInline('Найдите **путь** \$s\$ за *время* t');
      expect(tokens.map((t) => t.toString()).toList(), [
        'text:Найдите ',
        'text:путь+b',
        'text: ',
        'math:s',
        'text: за ',
        'text:время+i',
        'text: t',
      ]);
    });

    test('звёздочка с пробелом — умножение, одиночный доллар — текст', () {
      expect(parseInline('2 * 3 = 6').single.text, '2 * 3 = 6');
      expect(parseInline('цена 5\$').single.text, 'цена 5\$');
      expect(parseInline(r'\$ не формула').single.text, r'$ не формула');
    });
  });

  group('normalizeServerUrl', () {
    test('дополняет схему и убирает лишнее', () {
      expect(normalizeServerUrl(' 192.168.1.25:8000/ '), 'http://192.168.1.25:8000');
      expect(normalizeServerUrl('https://api.donish.tj/api/'), 'https://api.donish.tj');
      expect(normalizeServerUrl(''), isNull);
      expect(normalizeServerUrl('ftp://x'), isNull);
    });
  });
}
