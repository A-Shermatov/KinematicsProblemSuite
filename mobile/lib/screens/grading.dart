import 'package:flutter/material.dart';

import '../api/json.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/rich_content.dart';
import 'olympiads.dart' show showImage;

/// Проверка решений: учитель — решения его задач, админ — все решения платформы.
class GradingScreen extends StatefulWidget {
  const GradingScreen({super.key, this.admin = false});

  final bool admin;

  @override
  State<GradingScreen> createState() => _GradingScreenState();
}

class _GradingScreenState extends State<GradingScreen> {
  String? _status = 'pending';
  int _version = 0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    const statuses = [null, 'pending', 'graded', 'correct', 'incorrect'];
    return Scaffold(
      appBar: AppBar(title: Text(widget.admin ? s['all_solutions'] : s['grading'])),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final status in statuses)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(status == null ? s['all'] : attemptStatusStyle(context, status).label),
                      selected: _status == status,
                      onSelected: (_) => setState(() => _status = status),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: AsyncView<List<J>>(
              key: ValueKey('$_status$_version'),
              load: () => widget.admin
                  ? api.getList('/api/admin/attempts', {'status': _status, 'limit': 300})
                  : api.getList('/api/attempts', {'scope': 'authored', 'status': _status, 'limit': 300}),
              builder: (context, attempts, reload) => RefreshIndicator(
                onRefresh: reload,
                child: attempts.isEmpty
                    ? const EmptyList()
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: attempts.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) => _AttemptCard(
                          attempt: attempts[i],
                          onGraded: () => setState(() => _version++),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttemptCard extends StatelessWidget {
  const _AttemptCard({required this.attempt, required this.onGraded});

  final J attempt;
  final VoidCallback onGraded;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final style = attemptStatusStyle(context, attempt.s('status'));
    final created = attempt.t('created_at');
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () async {
        final graded = await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (context) => _GradeSheet(attempt: attempt),
        );
        if (graded == true) onGraded();
      },
      child: Row(
        children: [
          UserAvatar(name: attempt.s('student_name')),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(attempt.s('student_name'), style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(attempt.s('task_title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 12)),
                if (created != null) Text(formatDateTime(created), style: TextStyle(color: p.muted, fontSize: 11)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Pill(style.label, color: style.color),
              if (attempt.iN('teacher_grade') != null) ...[
                const SizedBox(height: 4),
                Text(s.f('grade', [attempt.i('teacher_grade')]), style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _GradeSheet extends StatefulWidget {
  const _GradeSheet({required this.attempt});

  final J attempt;

  @override
  State<_GradeSheet> createState() => _GradeSheetState();
}

class _GradeSheetState extends State<_GradeSheet> {
  late double _grade = (widget.attempt.iN('teacher_grade') ?? 100).toDouble();
  late final _feedback = TextEditingController(text: widget.attempt.s('feedback'));
  bool _busy = false;

  @override
  void dispose() {
    _feedback.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final api = AppScope.read(context).api;
    setState(() => _busy = true);
    try {
      await api.postJ('/api/attempts/${widget.attempt.i('id')}/grade', {'grade': _grade.round(), 'feedback': _feedback.text.trim()});
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final a = widget.attempt;
    final canGrade = a.s('status') == 'pending' || a.s('status') == 'graded';
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        children: [
          Text(a.s('task_title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Text('${a.s('student_name')} · @${a.s('student_username')}', style: TextStyle(color: p.muted)),
          const SizedBox(height: 16),
          if (a.s('answer').isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(s.f('your_answer', ['${a.s('answer')} ${a.s('task_unit')}'.trim()]), style: const TextStyle(fontSize: 16)),
              ),
            ),
          if (a.sN('correct_answer') != null) ...[
            const SizedBox(height: 6),
            Text(s.f('correct_answer', [a.s('correct_answer')]), style: TextStyle(color: p.success)),
          ],
          if (a.sN('image_url') != null) ...[
            const SizedBox(height: 12),
            GestureDetector(onTap: () => showImage(context, a.s('image_url')), child: NetImage(a.s('image_url'), height: 260)),
          ],
          if (!canGrade && a.s('feedback').isNotEmpty) ...[const SizedBox(height: 12), RichContent(a.s('feedback'))],
          if (canGrade) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Text(s['grade_label'], style: const TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('${_grade.round()}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: p.primary)),
              ],
            ),
            Slider(value: _grade, min: 0, max: 100, divisions: 20, label: '${_grade.round()}', onChanged: (v) => setState(() => _grade = v)),
            TextField(controller: _feedback, maxLines: 4, decoration: fieldDecoration(context, s['comment'])),
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _save, child: Text(s['save_grade'])),
          ],
        ],
      ),
    );
  }
}
