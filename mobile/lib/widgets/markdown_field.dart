import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import '../l10n.dart';
import '../theme.dart';
import 'rich_content.dart';

/// Группы справочника LaTeX: подпись и что вставить.
const latexGroups = <String, List<(String, String)>>{
  'latex_greek': [
    (r'\alpha', r'\alpha'), (r'\beta', r'\beta'), (r'\gamma', r'\gamma'), (r'\Delta', r'\Delta'),
    (r'\varepsilon', r'\varepsilon'), (r'\lambda', r'\lambda'), (r'\mu', r'\mu'), (r'\nu', r'\nu'),
    (r'\pi', r'\pi'), (r'\rho', r'\rho'), (r'\sigma', r'\sigma'), (r'\tau', r'\tau'),
    (r'\varphi', r'\varphi'), (r'\omega', r'\omega'), (r'\Omega', r'\Omega'), (r'\theta', r'\theta'),
  ],
  'latex_fractions': [
    (r'\frac{a}{b}', r'\frac{}{}'), (r'x^{2}', r'^{}'), (r'x_{0}', r'_{}'), (r'\sqrt{x}', r'\sqrt{}'),
    (r'\sqrt[3]{x}', r'\sqrt[3]{}'), (r'\dfrac{a}{b}', r'\dfrac{}{}'), (r'10^{-3}', r'10^{}'), (r'\cdot', r'\cdot'),
  ],
  'latex_relations': [
    (r'\approx', r'\approx'), (r'\neq', r'\neq'), (r'\leq', r'\leq'), (r'\geq', r'\geq'),
    (r'\pm', r'\pm'), (r'\times', r'\times'), (r'\propto', r'\propto'), (r'\to', r'\to'),
    (r'\infty', r'\infty'), (r'\sim', r'\sim'),
  ],
  'latex_vectors': [
    (r'\vec{v}', r'\vec{}'), (r'\overline{AB}', r'\overline{}'), (r'\hat{x}', r'\hat{}'), (r'|\vec{a}|', r'|\vec{}|'),
    (r'\Delta x', r'\Delta '), (r'\angle', r'\angle'), (r'^\circ', r'^\circ'), (r'\perp', r'\perp'),
  ],
  'latex_calculus': [
    (r'\int_{a}^{b}', r'\int_{}^{}'), (r'\sum_{i=1}^{n}', r'\sum_{i=1}^{n}'), (r'\frac{dx}{dt}', r'\frac{d}{dt}'),
    (r'\lim_{x\to 0}', r'\lim_{x\to 0}'), (r'\partial', r'\partial'), (r'\dot{x}', r'\dot{}'),
  ],
  'latex_functions': [
    (r'\sin\alpha', r'\sin '), (r'\cos\alpha', r'\cos '), (r'\tan\alpha', r'\tan '), (r'\log_{2}x', r'\log_{}'),
    (r'\ln x', r'\ln '), (r'e^{x}', r'e^{}'),
  ],
  'latex_units': [
    (r'\text{м/с}', r'\text{м/с}'), (r'\text{м/с}^2', r'\text{м/с}^2'), (r'\text{кг}', r'\text{кг}'),
    (r'\text{Н}', r'\text{Н}'), (r'\text{Дж}', r'\text{Дж}'), (r'\text{Вт}', r'\text{Вт}'), (r'\text{Па}', r'\text{Па}'),
  ],
};

/// Вставляет фрагмент LaTeX в позицию курсора; вне формулы оборачивает в $…$.
void insertLatex(TextEditingController controller, String snippet) {
  final text = controller.text;
  final selection = controller.selection;
  var start = selection.isValid ? selection.start : text.length;
  var end = selection.isValid ? selection.end : text.length;
  var before = text.substring(0, start);
  var inside = RegExp(r'\$').allMatches(before.replaceAll(r'\$', '')).length.isOdd;
  // Формула прямо перед курсором ($\alpha$|) — дописываем в неё, а не создаём $…$$…$.
  if (!inside && start == end && before.endsWith(r'$') && !before.endsWith(r'\$') && !before.endsWith(r'$$')) {
    start -= 1;
    end -= 1;
    before = text.substring(0, start);
    inside = true;
  }
  final insertion = inside ? snippet : '\$$snippet\$';
  final updated = text.replaceRange(start, end, insertion);
  // Курсор — внутрь первых пустых скобок, иначе в конец вставки.
  final braces = insertion.indexOf('{}');
  final cursor = start + (braces >= 0 ? braces + 1 : insertion.length);
  controller.value = TextEditingValue(text: updated, selection: TextSelection.collapsed(offset: cursor));
}

Future<void> showLatexReference(BuildContext context, TextEditingController controller) {
  final s = S.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (context, scroll) {
        final p = context.palette;
        return ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(s['latex_reference'], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(s['latex_hint'], style: TextStyle(color: p.muted, fontSize: 12)),
            for (final group in latexGroups.entries) ...[
              const SizedBox(height: 14),
              Text(s[group.key], style: TextStyle(color: p.muted, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (preview, snippet) in group.value)
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        insertLatex(controller, snippet);
                        Navigator.pop(context);
                      },
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 52, minHeight: 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(border: Border.all(color: p.border), borderRadius: BorderRadius.circular(10)),
                        child: Math.tex(preview, textStyle: TextStyle(color: p.fg, fontSize: 16), onErrorFallback: (_) => Text(preview)),
                      ),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    ),
  );
}

/// Многострочное поле Markdown + LaTeX: кнопка справочника ƒx и предпросмотр.
class MarkdownField extends StatefulWidget {
  const MarkdownField({super.key, required this.controller, required this.label, this.minLines = 4, this.error});

  final TextEditingController controller;
  final String label;
  final int minLines;
  final String? error;

  @override
  State<MarkdownField> createState() => _MarkdownFieldState();
}

class _MarkdownFieldState extends State<MarkdownField> {
  bool _preview = false;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(widget.label, style: TextStyle(color: p.muted, fontWeight: FontWeight.w600))),
            TextButton.icon(
              onPressed: () => showLatexReference(context, widget.controller),
              icon: const Text('ƒx', style: TextStyle(fontWeight: FontWeight.w900, fontStyle: FontStyle.italic)),
              label: Text(s['latex_short']),
            ),
            IconButton(
              tooltip: s['preview'],
              isSelected: _preview,
              icon: const Icon(Icons.visibility_outlined),
              selectedIcon: const Icon(Icons.visibility_off_outlined),
              onPressed: () => setState(() => _preview = !_preview),
            ),
          ],
        ),
        if (_preview)
          Container(
            padding: const EdgeInsets.all(14),
            constraints: const BoxConstraints(minHeight: 100),
            decoration: BoxDecoration(color: p.surface, border: Border.all(color: p.border), borderRadius: BorderRadius.circular(14)),
            child: widget.controller.text.trim().isEmpty
                ? Text('—', style: TextStyle(color: p.muted))
                : RichContent(widget.controller.text),
          )
        else
          TextField(
            controller: widget.controller,
            minLines: widget.minLines,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            decoration: fieldDecoration(context, '', error: widget.error),
          ),
      ],
    );
  }
}
