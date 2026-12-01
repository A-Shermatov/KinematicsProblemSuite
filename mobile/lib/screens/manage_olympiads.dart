import 'dart:async';

import 'package:flutter/material.dart';

import '../api/client.dart';
import '../api/json.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/markdown_field.dart';
import 'manage_collections.dart' show pickTask;
import 'olympiads.dart';

({String label, Color color}) olympiadStatusStyle(BuildContext context, String status) {
  final s = S.of(context);
  final p = context.palette;
  return switch (status) {
    'published' => (label: s['status_published'], color: p.success),
    'pending' => (label: s['status_pending'], color: p.warning),
    'rejected' => (label: s['status_rejected'], color: p.danger),
    _ => (label: s['status_draft'], color: p.muted),
  };
}

/// Мои олимпиады (организатор) и приглашения в жюри.
class ManageOlympiadsScreen extends StatefulWidget {
  const ManageOlympiadsScreen({super.key});

  @override
  State<ManageOlympiadsScreen> createState() => _ManageOlympiadsScreenState();
}

class _ManageOlympiadsScreenState extends State<ManageOlympiadsScreen> {
  int _version = 0;

  Future<void> _answer(J invitation, bool accept) async {
    final api = AppScope.read(context).api;
    try {
      await api.postJ('/api/olympiads/${invitation.i('olympiad_id')}/jury-invitation/${accept ? 'accept' : 'decline'}');
      if (mounted) setState(() => _version++);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(title: Text(s['my_olympiads'])),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await push<void>(context, const OlympiadEditorScreen());
          setState(() => _version++);
        },
        icon: const Icon(Icons.add),
        label: Text(s['new_olympiad']),
      ),
      body: AsyncView<(List<J>, List<J>)>(
        key: ValueKey(_version),
        load: () async => (await api.getList('/api/olympiads/jury-invitations/mine'), await api.getList('/api/olympiads/mine')),
        builder: (context, data, reload) {
          final (invitations, olympiads) = data;
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (invitations.isNotEmpty) ...[
                  SectionTitle(s['jury_invitations']),
                  for (final inv in invitations) ...[
                    AppCard(
                      color: p.warningSoft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(inv.s('title'), style: const TextStyle(fontWeight: FontWeight.w800)),
                          Text(s.f('organizer', [inv.s('organizer_name')]), style: TextStyle(color: p.muted, fontSize: 12)),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: OutlinedButton(onPressed: () => _answer(inv, false), child: Text(s['decline']))),
                              const SizedBox(width: 10),
                              Expanded(child: FilledButton(onPressed: () => _answer(inv, true), child: Text(s['accept']))),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
                SectionTitle(s['my_olympiads']),
                if (olympiads.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(s['empty']))),
                for (final o in olympiads) ...[
                  AppCard(
                    onTap: () async {
                      await push<void>(context, OlympiadEditorScreen(olympiadId: o.i('id')));
                      await reload();
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          children: [
                            Pill(olympiadStatusStyle(context, o.s('status')).label, color: olympiadStatusStyle(context, o.s('status')).color),
                            Pill(phaseStyle(context, o.s('phase')).label, color: phaseStyle(context, o.s('phase')).color),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(o.s('title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        if (o.t('starts_at') != null)
                          Text(formatDateTime(o.t('starts_at')!), style: TextStyle(color: p.muted, fontSize: 12)),
                        if (o.s('reject_reason').isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(o.s('reject_reason'), style: TextStyle(color: p.danger, fontSize: 12)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Создание и настройка олимпиады: данные, задачи, жюри, отправка на проверку.
class OlympiadEditorScreen extends StatefulWidget {
  const OlympiadEditorScreen({super.key, this.olympiadId});

  final int? olympiadId;

  @override
  State<OlympiadEditorScreen> createState() => _OlympiadEditorScreenState();
}

class _OlympiadEditorScreenState extends State<OlympiadEditorScreen> {
  J? _detail;
  List<J> _levels = const [];
  List<J> _subjects = const [];
  List<J> _jury = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  final _title = TextEditingController();
  final _description = TextEditingController();
  int? _subjectId;
  int? _levelId;
  DateTime _start = DateTime.now().add(const Duration(days: 1)).copyWith(minute: 0, second: 0, millisecond: 0, microsecond: 0);
  DateTime _end = DateTime.now().add(const Duration(days: 1, hours: 2)).copyWith(minute: 0, second: 0, millisecond: 0, microsecond: 0);

  String get _base => '/api/olympiads/${_detail?.i('id') ?? widget.olympiadId}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final api = AppScope.read(context).api;
    try {
      final levels = await api.getList('/api/olympiads/levels');
      final subjects = await api.getList('/api/subjects');
      J? detail;
      var jury = <J>[];
      final id = _detail?.i('id') ?? widget.olympiadId;
      if (id != null) {
        detail = await api.getJ('/api/olympiads/$id');
        try {
          jury = await api.getList('/api/olympiads/$id/jury-members');
        } catch (_) {
          jury = [];
        }
      }
      if (!mounted) return;
      setState(() {
        _levels = levels;
        _subjects = subjects;
        _jury = jury;
        if (detail != null) {
          _detail = detail;
          _title.text = detail.s('title');
          _description.text = detail.s('description');
          _subjectId = detail.iN('subject_id');
          _levelId = detail.iN('level_id');
          _start = detail.t('starts_at') ?? _start;
          _end = detail.t('ends_at') ?? _end;
        }
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Future<void> _act(Future<Object?> Function() action, {String? done}) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      if (done != null) showMessage(context, done);
      await _load();
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    final body = {
      'title': _title.text.trim(),
      'description': _description.text,
      'subject_id': _subjectId,
      'level_id': _levelId,
      'starts_at': _start.toUtc().toIso8601String(),
      'ends_at': _end.toUtc().toIso8601String(),
    };
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = _detail == null ? await api.postJ('/api/olympiads', body) : await api.putJ(_base, body);
      if (!mounted) return;
      if (result != null) setState(() => _detail = result);
      showMessage(context, s['saved']);
      await _load();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDateTime(bool start) async {
    final initial = start ? _start : _end;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return;
    final value = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      if (start) {
        final duration = _end.difference(_start);
        _start = value;
        _end = value.add(duration.isNegative ? const Duration(hours: 2) : duration);
      } else {
        _end = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    if (_loading) {
      return Scaffold(appBar: AppBar(), body: _error != null ? ErrorView(message: _error!, onRetry: _load) : const LoadingView());
    }
    final detail = _detail;
    final status = detail?.s('status') ?? 'draft';
    final level = _levels.where((l) => l.i('id') == _levelId).firstOrNull;
    final maxMinutes = level?.iN('max_duration_minutes');
    final duration = _end.difference(_start).inMinutes;

    return Scaffold(
      appBar: AppBar(
        title: Text(detail == null ? s['new_olympiad'] : detail.s('title')),
        actions: [
          if (detail != null)
            IconButton(
              tooltip: s['open_page'],
              icon: const Icon(Icons.open_in_new_rounded),
              onPressed: () => push(context, OlympiadScreen(olympiadId: detail.i('id'))),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (detail != null) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Pill(olympiadStatusStyle(context, status).label, color: olympiadStatusStyle(context, status).color),
                      const SizedBox(width: 6),
                      Pill(phaseStyle(context, detail.s('phase')).label, color: phaseStyle(context, detail.s('phase')).color),
                    ],
                  ),
                  if (detail.s('reject_reason').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(detail.s('reject_reason'), style: TextStyle(color: p.danger)),
                  ],
                  const SizedBox(height: 10),
                  if (status == 'draft' || status == 'rejected')
                    FilledButton.icon(
                      onPressed: _busy || detail.l('tasks').isEmpty
                          ? null
                          : () => _act(() => AppScope.read(context).api.postJ('$_base/submit-for-review'), done: s['sent_for_review']),
                      icon: const Icon(Icons.send_rounded),
                      label: Text(s['submit_for_review']),
                    ),
                  if (status == 'draft' || status == 'rejected')
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: p.danger),
                      onPressed: _busy
                          ? null
                          : () async {
                              if (!await confirm(context, s['delete_olympiad_confirm'], ok: s['delete'])) return;
                              if (!context.mounted) return;
                              try {
                                await AppScope.read(context).api.delete(_base);
                                if (context.mounted) Navigator.pop(context);
                              } catch (error) {
                                if (context.mounted) showError(context, error);
                              }
                            },
                      child: Text(s['delete']),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(controller: _title, decoration: fieldDecoration(context, s['title'])),
                  const SizedBox(height: 12),
                  MarkdownField(controller: _description, label: s['description'], minLines: 3),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    initialValue: _subjectId,
                    isExpanded: true,
                    decoration: fieldDecoration(context, s['subject']),
                    items: [
                      DropdownMenuItem<int?>(value: null, child: Text(s['any_subject'])),
                      for (final x in _subjects) DropdownMenuItem<int?>(value: x.i('id'), child: Text(x.s('title'))),
                    ],
                    onChanged: (value) => setState(() => _subjectId = value),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    initialValue: _levelId,
                    isExpanded: true,
                    decoration: fieldDecoration(context, s['level']),
                    items: [
                      DropdownMenuItem<int?>(value: null, child: Text(s['no_level'])),
                      for (final l in _levels) DropdownMenuItem<int?>(value: l.i('id'), child: Text(l.s('title'))),
                    ],
                    onChanged: (value) => setState(() => _levelId = value),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _DateButton(label: s['starts'], value: _start, onTap: () => _pickDateTime(true))),
                      const SizedBox(width: 10),
                      Expanded(child: _DateButton(label: s['ends'], value: _end, onTap: () => _pickDateTime(false))),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.f('duration_info', [duration, maxMinutes == null ? '—' : '$maxMinutes']),
                    style: TextStyle(color: maxMinutes != null && duration > maxMinutes ? p.danger : p.muted, fontSize: 12),
                  ),
                  if (_error != null) ...[const SizedBox(height: 8), Text(_error!, style: TextStyle(color: p.danger))],
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _busy ? null : _save, child: Text(detail == null ? s['create'] : s['save'])),
                ],
              ),
            ),
          ),
          if (detail != null) ...[
            SectionTitle(s.f('problems_count', [detail.l('tasks').length]), action: s['add'], onAction: () => _editTask(null)),
            for (var i = 0; i < detail.l('tasks').length; i++) ...[
              AppCard(
                padding: const EdgeInsets.all(12),
                onTap: () => _editTask(detail.l('tasks')[i]),
                child: Row(
                  children: [
                    Text(taskLabel(i), style: TextStyle(color: p.primary, fontWeight: FontWeight.w900, fontSize: 18)),
                    const SizedBox(width: 12),
                    Expanded(child: Text(detail.l('tasks')[i].s('title'), style: const TextStyle(fontWeight: FontWeight.w600))),
                    Pill(s.f('points_short', [detail.l('tasks')[i].i('max_points')])),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            SectionTitle(s['jury'], action: s['invite'], onAction: _inviteJury),
            if (_jury.isEmpty) Text('—', style: TextStyle(color: p.muted)),
            for (final m in _jury)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: UserAvatar(name: m.s('name'), url: m.sN('avatar_url')),
                title: Text(m.s('name')),
                subtitle: Text(m.s('status') == 'pending' ? s['invite_pending'] : s['invite_accepted']),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => _act(() async {
                    await AppScope.read(context).api.delete('$_base/jury-members/${m.i('user_id')}');
                    return null;
                  }),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _editTask(J? task) async {
    final changed = await push<bool>(
      context,
      OlympiadTaskEditorScreen(base: _base, task: task, position: task?.i('position') ?? (_detail!.l('tasks').length + 1)),
    );
    if (changed != null) await _load();
  }

  Future<void> _inviteJury() async {
    final candidate = await showModalBottomSheet<J>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _JuryCandidatePicker(base: _base),
    );
    if (candidate == null) return;
    await _act(() => AppScope.read(context).api.postJ('$_base/jury-members', {'user_id': candidate.i('user_id')}),
        done: S.of(context)['invited']);
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({required this.label, required this.value, required this.onTap});

  final String label;
  final DateTime value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(border: Border.all(color: p.border), borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: p.muted, fontSize: 12)),
            const SizedBox(height: 2),
            Text(formatDateTime(value), style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _JuryCandidatePicker extends StatefulWidget {
  const _JuryCandidatePicker({required this.base});

  final String base;

  @override
  State<_JuryCandidatePicker> createState() => _JuryCandidatePickerState();
}

class _JuryCandidatePickerState extends State<_JuryCandidatePicker> {
  String _query = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.75,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              autofocus: true,
              onChanged: (value) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 300), () => setState(() => _query = value.trim()));
              },
              decoration: fieldDecoration(context, s['search_teacher'], icon: Icons.search),
            ),
          ),
          Expanded(
            child: AsyncView<List<J>>(
              key: ValueKey(_query),
              load: () => api.getList('${widget.base}/jury-candidates', {'q': _query}),
              builder: (context, items, reload) => ListView(
                children: [
                  for (final c in items)
                    ListTile(
                      leading: UserAvatar(name: c.s('name'), url: c.sN('avatar_url')),
                      title: Text(c.s('name')),
                      subtitle: Text(
                        [c.ls('subjects').join(', '), s.f('tasks_count', [c.i('tasks')])].where((x) => x.isNotEmpty).join(' · '),
                        style: TextStyle(color: p.muted),
                      ),
                      onTap: () => Navigator.pop(context, c),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Задача олимпиады: условие, ответ, баллы. Можно взять за основу задачу платформы.
class OlympiadTaskEditorScreen extends StatefulWidget {
  const OlympiadTaskEditorScreen({super.key, required this.base, required this.position, this.task});

  final String base;
  final int position;
  final J? task;

  @override
  State<OlympiadTaskEditorScreen> createState() => _OlympiadTaskEditorScreenState();
}

class _OlympiadTaskEditorScreenState extends State<OlympiadTaskEditorScreen> {
  late final _title = TextEditingController(text: widget.task?.s('title') ?? '');
  late final _condition = TextEditingController(text: widget.task?.s('condition') ?? '');
  late final _answer = TextEditingController(text: widget.task?.s('answer') ?? '');
  late final _unit = TextEditingController(text: widget.task?.s('unit') ?? '');
  late final _tolerance = TextEditingController(text: '${((widget.task?.dN('tolerance') ?? 0.01) * 100).round()}');
  late final _points = TextEditingController(text: '${widget.task?.iN('max_points') ?? 10}');
  late String _answerType = widget.task?.s('answer_type').isNotEmpty == true ? widget.task!.s('answer_type') : 'number';
  late int? _difficulty = widget.task?.iN('difficulty');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_title, _condition, _answer, _unit, _tolerance, _points]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _fromPlatform() async {
    final task = await pickTask(context);
    if (task == null) return;
    setState(() {
      _title.text = task.title;
      _condition.text = task.condition;
      _unit.text = task.unit ?? '';
      _answerType = task.answerType;
      _difficulty = task.difficulty;
    });
  }

  Future<void> _save() async {
    final api = AppScope.read(context).api;
    final body = {
      'position': widget.position,
      'title': _title.text.trim(),
      'condition': _condition.text,
      'answer_type': _answerType,
      'answer': _answer.text.trim(),
      'unit': _unit.text.trim().isEmpty ? null : _unit.text.trim(),
      'tolerance': (double.tryParse(_tolerance.text.replaceAll(',', '.')) ?? 1) / 100,
      'max_points': int.tryParse(_points.text) ?? 10,
      'translations': widget.task?.o('translations').map ?? <String, dynamic>{},
      'difficulty': _difficulty,
      'source_id': widget.task?.iN('source_id'),
      'source_number': widget.task?.sN('source_number'),
      'is_original': widget.task?.b('is_original') ?? false,
    };
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.task == null) {
        await api.postJ('${widget.base}/tasks', body);
      } else {
        await api.putJ('${widget.base}/tasks/${widget.task!.i('id')}', body);
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final s = S.of(context);
    if (!await confirm(context, s['delete_task_confirm'], ok: s['delete'])) return;
    if (!mounted) return;
    try {
      await AppScope.read(context).api.delete('${widget.base}/tasks/${widget.task!.i('id')}');
      if (mounted) Navigator.pop(context, false);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: Text('${taskLabel(widget.position - 1)}. ${widget.task == null ? s['new_task'] : s['edit_task']}'),
        actions: [
          if (widget.task == null)
            TextButton.icon(onPressed: _fromPlatform, icon: const Icon(Icons.library_add_outlined), label: Text(s['from_platform'])),
          if (widget.task != null) IconButton(icon: Icon(Icons.delete_outline, color: p.danger), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _title, decoration: fieldDecoration(context, s['title'])),
          const SizedBox(height: 12),
          MarkdownField(controller: _condition, label: s['condition'], minLines: 6),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'number', label: Text(s['answer_number'])),
              ButtonSegment(value: 'text', label: Text(s['answer_text'])),
            ],
            selected: {_answerType},
            onSelectionChanged: (value) => setState(() => _answerType = value.first),
          ),
          const SizedBox(height: 12),
          TextField(controller: _answer, decoration: fieldDecoration(context, s['correct_answer_label'])),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: TextField(controller: _unit, decoration: fieldDecoration(context, s['unit']))),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(controller: _tolerance, keyboardType: TextInputType.number, decoration: fieldDecoration(context, s['tolerance'], suffix: '%')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(controller: _points, keyboardType: TextInputType.number, decoration: fieldDecoration(context, s['max_points'])),
              ),
            ],
          ),
          if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: TextStyle(color: p.danger))],
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy ? null : _save, child: Text(s['save'])),
        ],
      ),
    );
  }
}
