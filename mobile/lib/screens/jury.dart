import 'package:flutter/material.dart';

import '../api/client.dart';
import '../api/json.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/markdown_field.dart';
import 'manage_olympiads.dart';
import 'olympiads.dart';

/// Вкладка жюри на странице олимпиады: проверка решений и управление ходом олимпиады.
class JuryTab extends StatefulWidget {
  const JuryTab({super.key, required this.detail, required this.onChanged});

  final J detail;
  final Future<void> Function() onChanged;

  @override
  State<JuryTab> createState() => _JuryTabState();
}

class _JuryTabState extends State<JuryTab> {
  int? _taskId;
  bool _ungraded = true;
  int _version = 0;
  bool _busy = false;

  String get _base => '/api/olympiads/${widget.detail.i('id')}';

  Future<void> _act(Future<Object?> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      showMessage(context, done);
      await widget.onChanged();
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publish() async {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    try {
      await api.postJ('$_base/publish-results');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 409 && await confirm(context, '${e.message}\n\n${s['publish_force']}')) {
        await _act(() => api.postJ('$_base/publish-results', null, {'force': true}), s['results_published']);
      } else if (e.status != 409) {
        showError(context, e);
      }
      return;
    }
    if (mounted) showMessage(context, s['results_published']);
    await widget.onChanged();
  }

  Future<void> _announce() async {
    final s = S.of(context);
    final text = TextEditingController();
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s['new_announcement']),
        content: TextField(controller: text, maxLines: 4, decoration: fieldDecoration(context, s['announcement_text'])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s['cancel'])),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s['send'])),
        ],
      ),
    );
    final value = text.text.trim();
    text.dispose();
    if (send != true || value.isEmpty || !mounted) return;
    await _act(() => AppScope.read(context).api.postJ('$_base/announcements', {'text': value}), s['sent']);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final d = widget.detail;
    final api = AppScope.read(context).api;
    final phase = d.s('phase');
    final tasks = d.l('tasks');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (d.b('can_manage'))
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.settings_outlined, size: 18),
                label: Text(s['manage']),
                onPressed: () async {
                  await push<void>(context, OlympiadEditorScreen(olympiadId: d.i('id')));
                  await widget.onChanged();
                },
              ),
              ActionChip(avatar: const Icon(Icons.campaign_outlined, size: 18), label: Text(s['announce']), onPressed: _busy ? null : _announce),
              ActionChip(
                avatar: const Icon(Icons.menu_book_outlined, size: 18),
                label: Text(s['editorial']),
                onPressed: () => push(context, EditorialEditorScreen(detail: d)),
              ),
              if (phase == 'running')
                ActionChip(
                  avatar: Icon(Icons.stop_circle_outlined, size: 18, color: p.danger),
                  label: Text(s['finish_early']),
                  onPressed: _busy
                      ? null
                      : () async {
                          if (await confirm(context, s['finish_early_confirm'])) {
                            await _act(() => api.postJ('$_base/finish'), s['finished']);
                          }
                        },
                ),
              if ((phase == 'checking' || phase == 'finished') && !d.b('results_published'))
                ActionChip(
                  avatar: Icon(Icons.publish_rounded, size: 18, color: p.success),
                  label: Text(s['publish_results']),
                  onPressed: _busy ? null : _publish,
                ),
            ],
          ),
        if (d.iN('ungraded_count') != null) ...[
          const SizedBox(height: 12),
          Text(s.f('ungraded_count', [d.i('ungraded_count')]), style: TextStyle(color: p.warning, fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 12),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              FilterChip(
                label: Text(s['ungraded_only']),
                selected: _ungraded,
                onSelected: (value) => setState(() => _ungraded = value),
              ),
              const SizedBox(width: 8),
              ChoiceChip(label: Text(s['all']), selected: _taskId == null, onSelected: (_) => setState(() => _taskId = null)),
              for (var i = 0; i < tasks.length; i++) ...[
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(taskLabel(i)),
                  selected: _taskId == tasks[i].i('id'),
                  onSelected: (_) => setState(() => _taskId = tasks[i].i('id')),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        AsyncView<List<J>>(
          key: ValueKey('$_taskId$_ungraded$_version'),
          load: () => api.getList('$_base/submissions', {'task_id': _taskId, 'ungraded': _ungraded ? true : null}),
          builder: (context, items, reload) => Column(
            children: [
              if (items.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(s['empty'], style: TextStyle(color: p.muted))),
              for (final sub in items) ...[
                SubmissionCard(
                  submission: sub,
                  showUser: true,
                  trailing: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: FilledButton.tonalIcon(
                      onPressed: () async {
                        final graded = await showModalBottomSheet<bool>(
                          context: context,
                          isScrollControlled: true,
                          showDragHandle: true,
                          builder: (context) => _GradeSubmission(base: _base, submission: sub),
                        );
                        if (graded == true) setState(() => _version++);
                      },
                      icon: const Icon(Icons.grading_rounded),
                      label: Text(sub.has('graded_at') ? s['regrade'] : s['grade_action']),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _GradeSubmission extends StatefulWidget {
  const _GradeSubmission({required this.base, required this.submission});

  final String base;
  final J submission;

  @override
  State<_GradeSubmission> createState() => _GradeSubmissionState();
}

class _GradeSubmissionState extends State<_GradeSubmission> {
  late double _points = (widget.submission.iN('jury_points') ?? widget.submission.i('auto_points')).toDouble();
  late final _comment = TextEditingController(text: widget.submission.s('jury_comment'));
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final api = AppScope.read(context).api;
    setState(() => _busy = true);
    try {
      await api.postJ('${widget.base}/submissions/${widget.submission.i('id')}/grade', {
        'points': _points.round(),
        'comment': _comment.text.trim(),
      });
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
    final sub = widget.submission;
    final max = sub.i('max_points').clamp(1, 100);
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        children: [
          Text('${sub.s('user_name')} · ${taskLabel(sub.i('task_position') - 1)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          if (sub.s('answer').isNotEmpty) Text(s.f('your_answer', [sub.s('answer')])),
          if (sub.sN('correct_answer') != null) Text(s.f('correct_answer', [sub.s('correct_answer')]), style: TextStyle(color: p.success)),
          if (sub.b('auto_correct')) Text(s['auto_correct'], style: TextStyle(color: p.success)),
          const SizedBox(height: 12),
          if (sub.sN('image_url') != null)
            GestureDetector(onTap: () => showImage(context, sub.s('image_url')), child: NetImageFull(sub.s('image_url'))),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(s['points_label'], style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${_points.round()} / $max', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: p.primary)),
            ],
          ),
          Slider(
            value: _points.clamp(0, max.toDouble()),
            min: 0,
            max: max.toDouble(),
            divisions: max,
            label: '${_points.round()}',
            onChanged: (v) => setState(() => _points = v),
          ),
          TextField(controller: _comment, maxLines: 3, decoration: fieldDecoration(context, s['comment'])),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _save, child: Text(s['save_grade'])),
        ],
      ),
    );
  }
}

/// Разбор олимпиады: общий текст и решение каждой задачи.
class EditorialEditorScreen extends StatefulWidget {
  const EditorialEditorScreen({super.key, required this.detail});

  final J detail;

  @override
  State<EditorialEditorScreen> createState() => _EditorialEditorScreenState();
}

class _EditorialEditorScreenState extends State<EditorialEditorScreen> {
  final _text = TextEditingController();
  late final Map<int, TextEditingController> _solutions = {
    for (final t in widget.detail.l('tasks')) t.i('id'): TextEditingController(),
  };
  bool _loading = true;
  bool _busy = false;

  String get _path => '/api/olympiads/${widget.detail.i('id')}/editorial';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    for (final c in _solutions.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final editorial = await AppScope.read(context).api.getJ(_path);
      _text.text = editorial.s('text');
      for (final t in editorial.l('tasks')) {
        _solutions[t.i('id')]?.text = t.s('solution');
      }
    } catch (_) {
      // Разбора ещё нет — начинаем с пустого.
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    setState(() => _busy = true);
    try {
      await api.putJ(_path, {
        'text': _text.text,
        'solutions': {for (final e in _solutions.entries) '${e.key}': e.value.text},
      });
      if (mounted) {
        showMessage(context, s['saved']);
        Navigator.pop(context);
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final tasks = widget.detail.l('tasks');
    return Scaffold(
      appBar: AppBar(title: Text(s['editorial'])),
      body: _loading
          ? const LoadingView()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                MarkdownField(controller: _text, label: s['editorial_general'], minLines: 4),
                for (var i = 0; i < tasks.length; i++) ...[
                  const SizedBox(height: 16),
                  MarkdownField(
                    controller: _solutions[tasks[i].i('id')]!,
                    label: '${taskLabel(i)}. ${tasks[i].s('title')}',
                    minLines: 3,
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton(onPressed: _busy ? null : _save, child: Text(s['save'])),
              ],
            ),
    );
  }
}

/// Картинка решения во всю ширину.
class NetImageFull extends StatelessWidget {
  const NetImageFull(this.url, {super.key});

  final String url;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(AppScope.read(context).resolveUrl(url), fit: BoxFit.fitWidth, width: double.infinity),
    );
  }
}
