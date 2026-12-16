import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/client.dart';
import '../api/json.dart';
import '../api/models.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/markdown_field.dart';
import '../widgets/rich_content.dart';
import 'catalog.dart';
import 'manage_collections.dart';

/// Классы: ученик вступает по коду учителя, учитель создаёт класс и выдаёт домашние задания.
class ClassesScreen extends StatefulWidget {
  const ClassesScreen({super.key});

  @override
  State<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends State<ClassesScreen> {
  int _version = 0;

  Future<(List<J>, List<J>)> _load() async {
    final api = AppScope.read(context).api;
    final results = await Future.wait([api.getList('/api/classes'), api.getList('/api/homeworks')]);
    return (results[0], results[1]);
  }

  Future<void> _join() async {
    final joined = await showModalBottomSheet<J>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const JoinClassSheet(),
    );
    if (joined == null || !mounted) return;
    await push<void>(context, ClassScreen(classId: joined.i('id')));
    if (mounted) setState(() => _version++);
  }

  Future<void> _create() async {
    final created = await push<J>(context, const ClassEditorScreen());
    if (created == null || !mounted) return;
    await push<void>(context, ClassScreen(classId: created.i('id')));
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final user = AppScope.of(context).user!;
    return Scaffold(
      appBar: AppBar(title: Text(s['classes'])),
      floatingActionButton: user.isStudent
          ? FloatingActionButton.extended(onPressed: _join, icon: const Icon(Icons.login_rounded), label: Text(s['class_join']))
          : FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add), label: Text(s['class_new'])),
      body: AsyncView<(List<J>, List<J>)>(
        key: ValueKey(_version),
        load: _load,
        builder: (context, data, reload) {
          final (classes, homeworks) = data;
          final now = DateTime.now();
          final current = homeworks.where((h) => h.t('due_at')?.isAfter(now) ?? false).toList();
          final past = homeworks.where((h) => !(h.t('due_at')?.isAfter(now) ?? false)).take(10).toList();
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (classes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Column(
                      children: [
                        Icon(Icons.groups_2_outlined, size: 48, color: p.muted),
                        const SizedBox(height: 12),
                        Text(
                          user.isStudent ? s['classes_empty_student'] : s['classes_empty_teacher'],
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.muted),
                        ),
                      ],
                    ),
                  ),
                if (current.isNotEmpty || past.isNotEmpty) SectionTitle(s['homeworks']),
                for (final hw in current) ...[HomeworkCard(homework: hw, onReturn: reload), const SizedBox(height: 8)],
                if (past.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                    child: Text(s['homeworks_past'], style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
                  ),
                  for (final hw in past) ...[HomeworkCard(homework: hw, onReturn: reload), const SizedBox(height: 8)],
                ],
                if (classes.isNotEmpty) SectionTitle(user.isStudent ? s['classes'] : s['classes_mine']),
                for (final c in classes) ...[
                  AppCard(
                    onTap: () async {
                      await push<void>(context, ClassScreen(classId: c.i('id')));
                      await reload();
                    },
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(12)),
                          child: Icon(Icons.groups_rounded, color: p.primary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.s('title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                              const SizedBox(height: 2),
                              Text(
                                c.b('is_teacher')
                                    ? '${s.f('students_count', [c.i('students_count')])} · ${s.f('homeworks_count', [c.i('homeworks_count')])}'
                                    : s.f('class_teacher', [c.s('teacher_name')]),
                                style: TextStyle(color: p.muted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Вступление в класс по коду учителя. Возвращает класс, в который вступили.
class JoinClassSheet extends StatefulWidget {
  const JoinClassSheet({super.key});

  @override
  State<JoinClassSheet> createState() => _JoinClassSheetState();
}

class _JoinClassSheetState extends State<JoinClassSheet> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_code.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final joined = await AppScope.read(context).api.postJ('/api/classes/join', {'code': _code.text.trim()});
      if (mounted) Navigator.pop(context, joined);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['class_join'], style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(s['class_code_hint'], style: TextStyle(color: context.palette.muted)),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.go,
            onSubmitted: (_) => _submit(),
            style: const TextStyle(fontFamily: 'monospace', letterSpacing: 3, fontSize: 20),
            decoration: fieldDecoration(context, s['class_code'], icon: Icons.key_rounded, error: _error, hint: 'ABCD2345'),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _submit, child: Text(s['class_join_action'])),
        ],
      ),
    );
  }
}

/// Создание и правка класса. Возвращает созданный или изменённый класс.
class ClassEditorScreen extends StatefulWidget {
  const ClassEditorScreen({super.key, this.schoolClass});

  final J? schoolClass;

  @override
  State<ClassEditorScreen> createState() => _ClassEditorScreenState();
}

class _ClassEditorScreenState extends State<ClassEditorScreen> {
  late final _title = TextEditingController(text: widget.schoolClass?.s('title') ?? '');
  late final _description = TextEditingController(text: widget.schoolClass?.s('description') ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final api = AppScope.read(context).api;
    setState(() {
      _busy = true;
      _error = null;
    });
    final body = {'title': _title.text.trim(), 'description': _description.text.trim()};
    try {
      final id = widget.schoolClass?.i('id');
      final result = id == null ? await api.postJ('/api/classes', body) : await api.putJ('/api/classes/$id', body);
      if (mounted) Navigator.pop(context, result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.schoolClass == null ? s['class_new'] : s['edit'])),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _title, decoration: fieldDecoration(context, s['title'], hint: s['class_title_hint'])),
          const SizedBox(height: 12),
          TextField(controller: _description, minLines: 2, maxLines: 5, decoration: fieldDecoration(context, s['description'])),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: context.palette.danger)),
          ],
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _save, child: Text(widget.schoolClass == null ? s['create'] : s['save'])),
        ],
      ),
    );
  }
}

/// Класс: код-приглашение и ученики (учителю), домашние задания (всем участникам).
class ClassScreen extends StatefulWidget {
  const ClassScreen({super.key, required this.classId});

  final int classId;

  @override
  State<ClassScreen> createState() => _ClassScreenState();
}

class _ClassScreenState extends State<ClassScreen> {
  int _version = 0;

  void _refresh() => setState(() => _version++);

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    final me = AppScope.of(context).user!;
    final base = '/api/classes/${widget.classId}';
    return AsyncView<J>(
      key: ValueKey(_version),
      load: () => api.getJ(base),
      builder: (context, c, reload) {
        final teacher = c.b('is_teacher');
        final students = c.l('students');
        final homeworks = c.l('homeworks');
        return Scaffold(
          appBar: AppBar(
            title: Text(c.s('title')),
            actions: [
              if (teacher || me.isAdmin)
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'edit') {
                      final changed = await push<J>(context, ClassEditorScreen(schoolClass: c));
                      if (changed != null) _refresh();
                    } else if (value == 'delete') {
                      if (!await confirm(context, s['class_delete_confirm'], ok: s['delete'])) return;
                      await _run(() async {
                        await api.delete(base);
                        if (context.mounted) Navigator.pop(context);
                      });
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(value: 'edit', child: Text(s['edit'])),
                    PopupMenuItem(value: 'delete', child: Text(s['class_delete'], style: TextStyle(color: p.danger))),
                  ],
                ),
              if (!teacher && me.isStudent)
                IconButton(
                  tooltip: s['class_leave'],
                  icon: const Icon(Icons.logout_rounded),
                  onPressed: () async {
                    if (!await confirm(context, s['class_leave_confirm'], ok: s['class_leave'])) return;
                    await _run(() async {
                      await api.delete('$base/students/${me.id}');
                      if (context.mounted) Navigator.pop(context);
                    });
                  },
                ),
            ],
          ),
          floatingActionButton: teacher
              ? FloatingActionButton.extended(
                  onPressed: () async {
                    final saved = await push<J>(context, HomeworkEditorScreen(classId: widget.classId));
                    if (saved != null) _refresh();
                  },
                  icon: const Icon(Icons.add_task_rounded),
                  label: Text(s['homework_new']),
                )
              : null,
          body: RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (c.s('description').isNotEmpty) Text(c.s('description')),
                if (!teacher) Text(s.f('class_teacher', [c.s('teacher_name')]), style: TextStyle(color: p.muted)),
                if (teacher && c.sN('invite_code') != null) ...[
                  const SizedBox(height: 8),
                  _InviteCard(
                    code: c.s('invite_code'),
                    onRegenerate: () async {
                      if (!await confirm(context, s['class_new_code_confirm'], ok: s['class_new_code'])) return;
                      await _run(() async {
                        await api.postJ('$base/invite-code');
                        _refresh();
                      });
                    },
                  ),
                ],
                SectionTitle(s['homeworks']),
                if (homeworks.isEmpty)
                  Text(teacher ? s['homeworks_first'] : s['homeworks_empty'], style: TextStyle(color: p.muted)),
                for (final hw in homeworks) ...[HomeworkCard(homework: hw, onReturn: reload), const SizedBox(height: 8)],
                if (teacher) ...[
                  SectionTitle('${s['students']} · ${students.length}'),
                  if (students.isEmpty) Text(s['class_no_students'], style: TextStyle(color: p.muted)),
                  for (final st in students)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: UserAvatar(name: '${st.s('first_name')} ${st.s('last_name')}', url: st.sN('avatar_url')),
                      title: Text('${st.s('first_name')} ${st.s('last_name')}'),
                      subtitle: Text(
                        s.f('homeworks_done_of', [st.i('completed_homeworks'), homeworks.length]),
                        style: TextStyle(color: p.muted, fontSize: 12),
                      ),
                      trailing: IconButton(
                        tooltip: s['remove'],
                        icon: Icon(Icons.person_remove_outlined, color: p.danger),
                        onPressed: () async {
                          final name = '${st.s('first_name')} ${st.s('last_name')}';
                          if (!await confirm(context, s.f('class_remove_confirm', [name]), ok: s['remove'])) return;
                          await _run(() async {
                            await api.delete('$base/students/${st.i('id')}');
                            _refresh();
                          });
                        },
                      ),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({required this.code, required this.onRegenerate});

  final String code;
  final VoidCallback onRegenerate;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    return AppCard(
      color: p.primarySoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['class_invite_code'], style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          SelectableText(
            code,
            style: TextStyle(fontFamily: 'monospace', fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 4, color: p.primary),
          ),
          const SizedBox(height: 4),
          Text(s['class_invite_help'], style: TextStyle(color: p.muted, fontSize: 12)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: code));
                  if (context.mounted) showMessage(context, s['copied']);
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(s['copy_code']),
              ),
              TextButton.icon(onPressed: onRegenerate, icon: const Icon(Icons.refresh_rounded, size: 18), label: Text(s['class_new_code'])),
            ],
          ),
        ],
      ),
    );
  }
}

/// Плашка срока: «до …», «Выполнено», «Просрочено» или «Срок прошёл».
class DueBadge extends StatelessWidget {
  const DueBadge({super.key, required this.homework});

  final J homework;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final due = homework.t('due_at');
    final total = homework.i('tasks_count');
    final done = !homework.b('can_edit') && total > 0 && homework.i('solved_count') >= total;
    if (done) return Pill(s['hw_done'], color: p.success, icon: Icons.check_rounded);
    if (homework.b('is_overdue')) return Pill(s['hw_overdue'], color: p.danger, icon: Icons.schedule_rounded);
    if (due != null && due.isBefore(DateTime.now())) return Pill(s['hw_past_due'], color: p.muted);
    return Pill(s.f('hw_due', [due == null ? '' : formatDateTime(due)]), color: p.warning, icon: Icons.schedule_rounded);
  }
}

/// Карточка домашнего задания в списках.
class HomeworkCard extends StatelessWidget {
  const HomeworkCard({super.key, required this.homework, this.onReturn});

  final J homework;
  final Future<void> Function()? onReturn;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final hw = homework;
    final total = hw.i('tasks_count');
    final teacherView = hw.b('can_edit');
    final done = teacherView ? hw.i('completed_count') : hw.i('solved_count');
    final of = teacherView ? hw.i('students_count') : total;
    return AppCard(
      onTap: () async {
        await push<void>(context, HomeworkScreen(homeworkId: hw.i('id')));
        await onReturn?.call();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(hw.s('title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
              const SizedBox(width: 8),
              DueBadge(homework: hw),
            ],
          ),
          const SizedBox(height: 2),
          Text(hw.s('class_title'), style: TextStyle(color: p.muted, fontSize: 12)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: of == 0 ? 0 : done / of,
                    minHeight: 6,
                    backgroundColor: p.surface2,
                    color: p.success,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                teacherView ? s.f('hw_completed_of', [done, of]) : s.f('hw_solved_of', [done, of]),
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Домашнее задание: задачи и свой прогресс (ученик) или таблица прогресса класса (учитель).
class HomeworkScreen extends StatefulWidget {
  const HomeworkScreen({super.key, required this.homeworkId});

  final int homeworkId;

  @override
  State<HomeworkScreen> createState() => _HomeworkScreenState();
}

class _HomeworkScreenState extends State<HomeworkScreen> {
  int _version = 0;

  Future<(J, J?)> _load() async {
    final api = AppScope.read(context).api;
    final base = '/api/homeworks/${widget.homeworkId}';
    final hw = await api.getJ(base);
    final progress = hw.b('can_edit') ? await api.getJ('$base/progress') : null;
    return (hw, progress);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    return AsyncView<(J, J?)>(
      key: ValueKey(_version),
      load: _load,
      builder: (context, data, reload) {
        final (hw, progress) = data;
        final tasks = [for (final t in hw.l('tasks')) Task.fromJson(t.map)];
        final due = hw.t('due_at');
        return Scaffold(
          appBar: AppBar(
            title: Text(hw.s('title')),
            actions: [
              if (hw.b('can_edit')) ...[
                IconButton(
                  tooltip: s['edit'],
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () async {
                    final saved = await push<J>(context, HomeworkEditorScreen(classId: hw.i('class_id'), homework: hw));
                    if (saved != null) setState(() => _version++);
                  },
                ),
                IconButton(
                  tooltip: s['delete'],
                  icon: Icon(Icons.delete_outline, color: p.danger),
                  onPressed: () async {
                    if (!await confirm(context, s['homework_delete_confirm'], ok: s['delete'])) return;
                    try {
                      await api.delete('/api/homeworks/${widget.homeworkId}');
                      if (context.mounted) Navigator.pop(context);
                    } catch (error) {
                      if (context.mounted) showError(context, error);
                    }
                  },
                ),
              ],
            ],
          ),
          body: RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DueBadge(homework: hw),
                    Text(hw.s('class_title'), style: TextStyle(color: p.muted)),
                  ],
                ),
                if (due != null) ...[
                  const SizedBox(height: 6),
                  Text(s.f('hw_due_full', [formatDateTime(due)]), style: TextStyle(color: p.muted, fontSize: 12)),
                ],
                if (hw.s('description').isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Card(child: Padding(padding: const EdgeInsets.all(16), child: RichContent(hw.s('description')))),
                ],
                if (progress != null) ...[
                  SectionTitle(s['hw_progress']),
                  _ProgressTable(progress: progress),
                ] else ...[
                  const SizedBox(height: 12),
                  Text(s.f('hw_solved_of', [hw.i('solved_count'), hw.i('tasks_count')]), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: hw.i('tasks_count') == 0 ? 0 : hw.i('solved_count') / hw.i('tasks_count'),
                      minHeight: 8,
                      backgroundColor: p.surface2,
                      color: p.success,
                    ),
                  ),
                ],
                SectionTitle(s.f('tasks_count', [tasks.length])),
                for (final task in tasks) ...[TaskTile(task: task, onReturn: reload), const SizedBox(height: 8)],
                if (tasks.isEmpty) Text(s['hw_no_tasks'], style: TextStyle(color: p.muted)),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Вид клетки таблицы прогресса.
({IconData icon, Color color, String label}) homeworkCellStyle(BuildContext context, String status) {
  final s = S.of(context);
  final p = context.palette;
  return switch (status) {
    'solved' => (icon: Icons.check_circle_rounded, color: p.success, label: s['cell_solved']),
    'late' => (icon: Icons.check_circle_outline_rounded, color: p.warning, label: s['cell_late']),
    'pending' => (icon: Icons.hourglass_top_rounded, color: p.primary, label: s['cell_pending']),
    'tried' => (icon: Icons.cancel_outlined, color: p.danger, label: s['cell_tried']),
    _ => (icon: Icons.remove_rounded, color: p.border, label: s['cell_none']),
  };
}

class _ProgressTable extends StatelessWidget {
  const _ProgressTable({required this.progress});

  final J progress;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final tasks = progress.l('tasks');
    final students = progress.l('students');
    if (students.isEmpty) return Text(s['class_no_students'], style: TextStyle(color: p.muted));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 14,
              horizontalMargin: 12,
              headingRowHeight: 40,
              columns: [
                DataColumn(label: Text(s['students'])),
                for (var i = 0; i < tasks.length; i++)
                  DataColumn(label: Tooltip(message: tasks[i].s('title'), child: Text('${i + 1}'))),
                DataColumn(label: Text('Σ'), numeric: true),
              ],
              rows: [
                for (final st in students)
                  DataRow(
                    cells: [
                      DataCell(Text('${st.s('first_name')} ${st.s('last_name')}')),
                      for (final cell in st.l('cells'))
                        DataCell(
                          Builder(builder: (context) {
                            final style = homeworkCellStyle(context, cell.s('status'));
                            final when = cell.t('solved_at');
                            return Tooltip(
                              message: [
                                style.label,
                                if (when != null) formatDateTime(when),
                                if (cell.i('attempts_count') > 0) s.f('cell_attempts', [cell.i('attempts_count')]),
                              ].join(' · '),
                              child: Icon(style.icon, color: style.color, size: 20),
                            );
                          }),
                        ),
                      DataCell(Text('${st.i('solved_count')}/${tasks.length}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final status in const ['solved', 'late', 'pending', 'tried', 'none'])
              Builder(builder: (context) {
                final style = homeworkCellStyle(context, status);
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(style.icon, color: style.color, size: 14),
                    const SizedBox(width: 4),
                    Text(style.label, style: TextStyle(color: p.muted, fontSize: 12)),
                  ],
                );
              }),
          ],
        ),
      ],
    );
  }
}

/// Создание и правка домашнего задания. Возвращает сохранённое задание.
class HomeworkEditorScreen extends StatefulWidget {
  const HomeworkEditorScreen({super.key, required this.classId, this.homework});

  final int classId;
  final J? homework;

  @override
  State<HomeworkEditorScreen> createState() => _HomeworkEditorScreenState();
}

/// Срок по умолчанию — через неделю в 20:00.
DateTime defaultHomeworkDue([DateTime? now]) {
  final base = (now ?? DateTime.now()).add(const Duration(days: 7));
  return DateTime(base.year, base.month, base.day, 20);
}

class _HomeworkEditorScreenState extends State<HomeworkEditorScreen> {
  late final _title = TextEditingController(text: widget.homework?.s('title') ?? '');
  late final _description = TextEditingController(text: widget.homework?.s('description') ?? '');
  late DateTime _due = widget.homework?.t('due_at') ?? defaultHomeworkDue();
  late final List<Task> _tasks = [for (final t in widget.homework?.l('tasks') ?? <J>[]) Task.fromJson(t.map)];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _due.isBefore(now) ? now : _due,
      firstDate: now.isBefore(_due) ? now : _due,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_due));
    if (time == null) return;
    setState(() => _due = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _addTask() async {
    final task = await pickTask(context, exclude: {for (final t in _tasks) t.id});
    if (task != null) setState(() => _tasks.add(task));
  }

  Future<void> _addCollection() async {
    final api = AppScope.read(context).api;
    final picked = await showModalBottomSheet<J>(
      context: context,
      showDragHandle: true,
      builder: (context) => AsyncView<List<J>>(
        load: () => api.getList('/api/collections', {'mine': true}),
        builder: (context, items, _) => items.isEmpty
            ? const EmptyList()
            : ListView(
                children: [
                  for (final c in items)
                    ListTile(
                      leading: const Icon(Icons.collections_bookmark_outlined),
                      title: Text(c.s('title')),
                      subtitle: Text(S.of(context).f('tasks_count', [c.i('tasks_count')])),
                      onTap: () => Navigator.pop(context, c),
                    ),
                ],
              ),
      ),
    );
    if (picked == null || !mounted) return;
    try {
      final detail = await api.getJ('/api/collections/${picked.i('id')}');
      final have = {for (final t in _tasks) t.id};
      setState(() {
        for (final t in detail.l('tasks')) {
          final task = Task.fromJson(t.map);
          if (have.add(task.id)) _tasks.add(task);
        }
      });
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _save() async {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    if (_tasks.isEmpty) {
      setState(() => _error = s['hw_need_task']);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final body = {
      'title': _title.text.trim(),
      'description': _description.text,
      'due_at': _due.toUtc().toIso8601String(),
      'task_ids': [for (final t in _tasks) t.id],
    };
    try {
      final id = widget.homework?.i('id');
      final result = id == null
          ? await api.postJ('/api/classes/${widget.classId}/homeworks', body)
          : await api.putJ('/api/homeworks/$id', body);
      if (mounted) Navigator.pop(context, result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: Text(widget.homework == null ? s['homework_new'] : s['homework_edit'])),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _title, decoration: fieldDecoration(context, s['title'], hint: s['homework_title_hint'])),
          const SizedBox(height: 12),
          MarkdownField(controller: _description, label: s['homework_note'], minLines: 2),
          const SizedBox(height: 4),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_rounded),
            title: Text(s['hw_due_date']),
            subtitle: Text(formatDateTime(_due)),
            trailing: const Icon(Icons.edit_calendar_rounded),
            onTap: _pickDue,
          ),
          SectionTitle(s.f('tasks_count', [_tasks.length]), action: s['add'], onAction: _addTask),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _addCollection,
              icon: const Icon(Icons.collections_bookmark_outlined, size: 18),
              label: Text(s['hw_from_collection']),
            ),
          ),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            onReorder: (from, to) => setState(() {
              final task = _tasks.removeAt(from);
              _tasks.insert(to > from ? to - 1 : to, task);
            }),
            children: [
              for (final task in _tasks)
                Padding(
                  key: ValueKey(task.id),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TaskTile(
                    task: task,
                    onTap: () {},
                    trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _tasks.remove(task))),
                  ),
                ),
            ],
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: p.danger)),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _save, child: Text(widget.homework == null ? s['hw_assign'] : s['save'])),
        ],
      ),
    );
  }
}
