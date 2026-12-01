import 'dart:async';

import 'package:flutter/material.dart';

import '../api/client.dart';
import '../api/json.dart';
import '../api/models.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/markdown_field.dart';
import 'catalog.dart';

/// Мои задачи (учитель) или все задачи (админ): поиск, создание, правка.
class ManageTasksScreen extends StatefulWidget {
  const ManageTasksScreen({super.key, this.all = false});

  /// Админ: все задачи платформы.
  final bool all;

  @override
  State<ManageTasksScreen> createState() => _ManageTasksScreenState();
}

class _ManageTasksScreenState extends State<ManageTasksScreen> {
  int _version = 0;
  String _query = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _open([int? taskId]) async {
    final changed = await push<bool>(context, TaskEditorScreen(taskId: taskId));
    if (changed != null) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final state = AppScope.read(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.all ? s['all_tasks'] : s['my_tasks']),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              onChanged: (value) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), () => setState(() => _query = value.trim()));
              },
              decoration: fieldDecoration(context, s['search_tasks'], icon: Icons.search),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(),
        icon: const Icon(Icons.add),
        label: Text(s['new_task']),
      ),
      body: AsyncView<List<Task>>(
        key: ValueKey('$_version$_query'),
        load: () => state.api.tasks(authorId: widget.all ? null : state.user!.id, search: _query),
        builder: (context, tasks, reload) => RefreshIndicator(
          onRefresh: reload,
          child: tasks.isEmpty
              ? const EmptyList()
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: tasks.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => TaskTile(
                    task: tasks[i],
                    onTap: () => _open(tasks[i].id),
                    trailing: Icon(Icons.edit_outlined, color: context.palette.muted),
                  ),
                ),
        ),
      ),
    );
  }
}

class _Mistake {
  _Mistake(String answer, String message)
      : answer = TextEditingController(text: answer),
        message = TextEditingController(text: message);

  final TextEditingController answer;
  final TextEditingController message;
}

class _Param {
  _Param(String name, num min, num max, num step)
      : name = TextEditingController(text: name),
        min = TextEditingController(text: '$min'),
        max = TextEditingController(text: '$max'),
        step = TextEditingController(text: '$step');

  final TextEditingController name;
  final TextEditingController min;
  final TextEditingController max;
  final TextEditingController step;
}

/// Создание и правка задачи: всё, что есть в веб-редакторе.
class TaskEditorScreen extends StatefulWidget {
  const TaskEditorScreen({super.key, this.taskId});

  final int? taskId;

  @override
  State<TaskEditorScreen> createState() => _TaskEditorScreenState();
}

class _TaskEditorScreenState extends State<TaskEditorScreen> {
  bool _loading = true;
  bool _saving = false;
  String? _error;

  List<Subject> _subjects = const [];
  List<Topic> _topics = const [];
  List<int> _difficulties = const [100, 200, 300, 400, 500, 600, 700, 800, 900, 1000];
  bool _aiEnabled = false;

  int? _subjectId;
  int? _topicId;
  int _difficulty = 100;
  String _checkMode = 'auto';
  String _answerType = 'number';
  bool _isOriginal = false;
  J? _source;

  final _title = TextEditingController();
  final _condition = TextEditingController();
  final _answer = TextEditingController();
  final _unit = TextEditingController();
  final _tolerance = TextEditingController(text: '1');
  final _sourceNumber = TextEditingController();
  final _explanation = TextEditingController();
  final _formula = TextEditingController();
  final _hints = <TextEditingController>[];
  final _mistakes = <_Mistake>[];
  final _params = <_Param>[];
  final _translations = {
    for (final lang in ['en', 'tg']) lang: (title: TextEditingController(), condition: TextEditingController()),
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_title, _condition, _answer, _unit, _tolerance, _sourceNumber, _explanation, _formula, ..._hints]) {
      c.dispose();
    }
    for (final m in _mistakes) {
      m.answer.dispose();
      m.message.dispose();
    }
    for (final t in _translations.values) {
      t.title.dispose();
      t.condition.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final api = AppScope.read(context).api;
    try {
      final subjects = await api.subjects();
      final settings = await api.getJ('/api/settings');
      J? caps;
      try {
        caps = await api.getJ('/api/tasks/import/capabilities');
      } catch (_) {
        caps = null;
      }
      J? task;
      if (widget.taskId != null) task = await api.getJ('/api/tasks/${widget.taskId}/full');
      if (task != null) {
        _subjectId = task.i('subject_id');
        _topicId = task.i('theme_id');
        _title.text = task.s('title');
        _condition.text = task.s('condition');
        _difficulty = task.i('difficulty');
        _checkMode = task.s('check_mode');
        _answerType = task.s('answer_type');
        _answer.text = task.s('answer');
        _unit.text = task.s('unit');
        _tolerance.text = _trim(task.d('tolerance') * 100);
        _sourceNumber.text = task.s('source_number');
        _isOriginal = task.b('is_original');
        if (task.iN('source_id') != null) {
          _source = J({'id': task.i('source_id'), 'title': task.s('source_title'), 'type': task.s('source_type')});
        }
        _explanation.text = task.s('explanation');
        _formula.text = task.s('answer_formula');
        _hints.addAll(task.ls('hints').map((h) => TextEditingController(text: h)));
        _mistakes.addAll(task.l('mistakes').map((m) => _Mistake(m.s('answer'), m.s('message'))));
        final params = task.o('params');
        for (final name in params.map.keys) {
          final spec = params.o(name);
          _params.add(_Param(name, spec.d('min'), spec.d('max'), spec.d('step')));
        }
        final translations = task.o('translations');
        for (final lang in _translations.keys) {
          final tr = translations.oN(lang);
          if (tr == null) continue;
          _translations[lang]!.title.text = tr.s('title');
          _translations[lang]!.condition.text = tr.s('condition');
        }
      }
      final topics = _subjectId == null ? <Topic>[] : await api.topics(_subjectId!);
      if (!mounted) return;
      setState(() {
        _subjects = subjects;
        _topics = topics;
        final levels = settings.li('difficulty_levels');
        if (levels.isNotEmpty) _difficulties = levels;
        if (!_difficulties.contains(_difficulty)) _difficulties = [..._difficulties, _difficulty]..sort();
        _aiEnabled = caps?.b('ai_enabled') ?? false;
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  String _trim(double value) => value == value.roundToDouble() ? '${value.round()}' : '$value';

  Future<void> _pickSubject(int? id) async {
    setState(() {
      _subjectId = id;
      _topicId = null;
      _topics = const [];
    });
    if (id == null) return;
    final topics = await AppScope.read(context).api.topics(id);
    if (mounted) setState(() => _topics = topics);
  }

  Map<String, dynamic> _payload() => {
        'theme_id': _topicId,
        'title': _title.text.trim(),
        'condition': _condition.text,
        'difficulty': _difficulty,
        'check_mode': _checkMode,
        'answer_type': _params.isNotEmpty ? 'number' : _answerType,
        'answer': _answer.text.trim().isEmpty && _params.isNotEmpty ? '0' : _answer.text.trim(),
        'unit': _unit.text.trim().isEmpty ? null : _unit.text.trim(),
        'tolerance': (double.tryParse(_tolerance.text.replaceAll(',', '.')) ?? 1) / 100,
        'source_id': _isOriginal ? null : _source?.i('id'),
        'source_number': _sourceNumber.text.trim().isEmpty ? null : _sourceNumber.text.trim(),
        'is_original': _isOriginal,
        'translations': {
          for (final e in _translations.entries)
            if (e.value.title.text.trim().isNotEmpty || e.value.condition.text.trim().isNotEmpty)
              e.key: {'title': e.value.title.text.trim(), 'condition': e.value.condition.text},
        },
        'hints': [for (final h in _hints) if (h.text.trim().isNotEmpty) h.text.trim()],
        'explanation': _explanation.text,
        'mistakes': [
          for (final m in _mistakes)
            if (m.answer.text.trim().isNotEmpty && m.message.text.trim().isNotEmpty)
              {'answer': m.answer.text.trim(), 'message': m.message.text.trim()},
        ],
        'params': {
          for (final p in _params)
            if (p.name.text.trim().isNotEmpty)
              p.name.text.trim(): {
                'min': num.tryParse(p.min.text.replaceAll(',', '.')) ?? 0,
                'max': num.tryParse(p.max.text.replaceAll(',', '.')) ?? 0,
                'step': num.tryParse(p.step.text.replaceAll(',', '.')) ?? 1,
              },
        },
        'answer_formula': _params.isEmpty ? '' : _formula.text.trim(),
      };

  Future<void> _save() async {
    final s = S.of(context);
    if (_topicId == null || _title.text.trim().isEmpty || (_answer.text.trim().isEmpty && _params.isEmpty)) {
      setState(() => _error = s['fill_required']);
      return;
    }
    final api = AppScope.read(context).api;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.taskId == null) {
        await api.postJ('/api/tasks', _payload());
      } else {
        await api.putJ('/api/tasks/${widget.taskId}', _payload());
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final s = S.of(context);
    if (!await confirm(context, s['delete_task_confirm'], ok: s['delete'])) return;
    if (!mounted) return;
    try {
      await AppScope.read(context).api.delete('/api/tasks/${widget.taskId}');
      if (mounted) Navigator.pop(context, false);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _translate(String target) async {
    final api = AppScope.read(context).api;
    final t = _translations[target]!;
    try {
      final result = await api.postJ('/api/tasks/import/translate', {
        'source': 'ru',
        'target': target,
        'title': _title.text,
        'condition': _condition.text,
        'hints': const <String>[],
        'explanation': '',
      });
      if (result != null && mounted) {
        setState(() {
          t.title.text = result.s('title');
          t.condition.text = result.s('condition');
        });
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _pickSource() async {
    final picked = await showModalBottomSheet<J>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const _SourcePicker(),
    );
    if (picked != null) setState(() => _source = picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    if (_loading) {
      return Scaffold(
        appBar: AppBar(),
        body: _error != null ? ErrorView(message: _error!, onRetry: () {
          setState(() => _error = null);
          _load();
        }) : const LoadingView(),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.taskId == null ? s['new_task'] : s['edit_task']),
        actions: [
          if (widget.taskId != null) IconButton(tooltip: s['delete'], icon: Icon(Icons.delete_outline, color: p.danger), onPressed: _delete),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: TextStyle(color: p.danger))),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(s['save']),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Section(title: s['section_main'], children: [
            DropdownButtonFormField<int>(
              initialValue: _subjects.any((x) => x.id == _subjectId) ? _subjectId : null,
              isExpanded: true,
              decoration: fieldDecoration(context, s['subject']),
              items: [for (final x in _subjects) DropdownMenuItem(value: x.id, child: Text(x.title))],
              onChanged: _pickSubject,
            ),
            DropdownButtonFormField<int>(
              key: ValueKey(_subjectId),
              initialValue: _topics.any((x) => x.id == _topicId) ? _topicId : null,
              isExpanded: true,
              decoration: fieldDecoration(context, s['topic']),
              items: [for (final x in _topics) DropdownMenuItem(value: x.id, child: Text(x.title))],
              onChanged: (value) => setState(() => _topicId = value),
            ),
            TextField(controller: _title, decoration: fieldDecoration(context, s['title'])),
            MarkdownField(controller: _condition, label: s['condition'], minLines: 6),
            DropdownButtonFormField<int>(
              initialValue: _difficulty,
              decoration: fieldDecoration(context, s['difficulty']),
              items: [for (final d in _difficulties) DropdownMenuItem(value: d, child: Text('★ $d'))],
              onChanged: (value) => setState(() => _difficulty = value ?? _difficulty),
            ),
          ]),
          _Section(title: s['section_answer'], children: [
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'auto', label: Text(s['check_auto'])),
                ButtonSegment(value: 'manual', label: Text(s['check_manual'])),
              ],
              selected: {_checkMode},
              onSelectionChanged: (value) => setState(() => _checkMode = value.first),
            ),
            if (_params.isEmpty)
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 'number', label: Text(s['answer_number'])),
                  ButtonSegment(value: 'text', label: Text(s['answer_text'])),
                ],
                selected: {_answerType},
                onSelectionChanged: (value) => setState(() => _answerType = value.first),
              ),
            if (_params.isEmpty) TextField(controller: _answer, decoration: fieldDecoration(context, s['correct_answer_label'])),
            Row(
              children: [
                Expanded(child: TextField(controller: _unit, decoration: fieldDecoration(context, s['unit'], hint: 'м/с'))),
                if (_answerType == 'number' || _params.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _tolerance,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: fieldDecoration(context, s['tolerance'], suffix: '%'),
                    ),
                  ),
                ],
              ],
            ),
          ]),
          _Section(
            title: s['section_params'],
            subtitle: s['params_hint'],
            children: [
              for (final param in _params)
                Row(
                  children: [
                    Expanded(flex: 3, child: TextField(controller: param.name, decoration: fieldDecoration(context, s['param_name'], hint: 'v'))),
                    const SizedBox(width: 6),
                    Expanded(flex: 2, child: TextField(controller: param.min, keyboardType: TextInputType.number, decoration: fieldDecoration(context, 'min'))),
                    const SizedBox(width: 6),
                    Expanded(flex: 2, child: TextField(controller: param.max, keyboardType: TextInputType.number, decoration: fieldDecoration(context, 'max'))),
                    const SizedBox(width: 6),
                    Expanded(flex: 2, child: TextField(controller: param.step, keyboardType: TextInputType.number, decoration: fieldDecoration(context, s['step']))),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _params.remove(param))),
                  ],
                ),
              if (_params.isNotEmpty)
                TextField(controller: _formula, decoration: fieldDecoration(context, s['answer_formula'], hint: 'v / 3.6')),
              _AddButton(label: s['add_param'], onPressed: () => setState(() => _params.add(_Param('', 1, 10, 1)))),
            ],
          ),
          _Section(title: s['hints'], subtitle: s['hints_hint'], children: [
            for (var i = 0; i < _hints.length; i++)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: MarkdownField(controller: _hints[i], label: '${s['hint']} ${i + 1}', minLines: 2)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _hints.removeAt(i).dispose())),
                ],
              ),
            if (_hints.length < 3) _AddButton(label: s['add_hint'], onPressed: () => setState(() => _hints.add(TextEditingController()))),
          ]),
          _Section(title: s['section_mistakes'], subtitle: s['mistakes_hint'], children: [
            for (final m in _mistakes)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: TextField(controller: m.answer, decoration: fieldDecoration(context, s['wrong_answer']))),
                          IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _mistakes.remove(m))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      MarkdownField(controller: m.message, label: s['mistake_message'], minLines: 2),
                    ],
                  ),
                ),
              ),
            _AddButton(label: s['add_mistake'], onPressed: () => setState(() => _mistakes.add(_Mistake('', '')))),
          ]),
          _Section(title: s['explanation'], children: [MarkdownField(controller: _explanation, label: s['explanation_label'], minLines: 4)]),
          _Section(title: s['source'], children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _isOriginal,
              title: Text(s['original_task']),
              onChanged: (value) => setState(() => _isOriginal = value),
            ),
            if (!_isOriginal) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(sourceIcon(_source?.s('type') ?? ''), color: p.primary),
                title: Text(_source?.s('title') ?? s['choose_source']),
                trailing: _source == null
                    ? const Icon(Icons.chevron_right)
                    : IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _source = null)),
                onTap: _pickSource,
              ),
              TextField(controller: _sourceNumber, decoration: fieldDecoration(context, s['source_number'], hint: '1.23')),
            ],
          ]),
          _Section(
            title: s['translations'],
            children: [
              for (final entry in _translations.entries)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  shape: const Border(),
                  title: Text(languages[entry.key]!),
                  childrenPadding: const EdgeInsets.only(bottom: 8),
                  children: [
                    if (_aiEnabled)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => _translate(entry.key),
                          icon: const Icon(Icons.translate_rounded),
                          label: Text(s.f('translate_from', [languages['ru']])),
                        ),
                      ),
                    TextField(controller: entry.value.title, decoration: fieldDecoration(context, s['title'])),
                    const SizedBox(height: 10),
                    MarkdownField(controller: entry.value.condition, label: s['condition'], minLines: 4),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.subtitle});

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: TextStyle(color: p.muted, fontSize: 12))],
              for (final child in children) ...[const SizedBox(height: 12), child],
            ],
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) =>
      Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: onPressed, icon: const Icon(Icons.add), label: Text(label)));
}

class _SourcePicker extends StatefulWidget {
  const _SourcePicker();

  @override
  State<_SourcePicker> createState() => _SourcePickerState();
}

class _SourcePickerState extends State<_SourcePicker> {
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
                _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _query = value.trim()));
              },
              decoration: fieldDecoration(context, s['search'], icon: Icons.search),
            ),
          ),
          Expanded(
            child: AsyncView<List<J>>(
              key: ValueKey(_query),
              load: () => api.getList('/api/sources', {'search': _query, 'limit': 50}),
              builder: (context, sources, reload) => ListView(
                children: [
                  for (final source in sources)
                    ListTile(
                      leading: Icon(sourceIcon(source.s('type'))),
                      title: Text(source.s('title')),
                      subtitle: Text([source.sN('author'), source.sN('year')].whereType<String>().join(', ')),
                      onTap: () => Navigator.pop(context, source),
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
