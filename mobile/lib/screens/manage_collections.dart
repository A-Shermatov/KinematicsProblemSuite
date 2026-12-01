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

/// Создание и правка подборки. Возвращает true — сохранено, false — удалено.
class CollectionEditorScreen extends StatefulWidget {
  const CollectionEditorScreen({super.key, this.collection});

  final J? collection;

  @override
  State<CollectionEditorScreen> createState() => _CollectionEditorScreenState();
}

class _CollectionEditorScreenState extends State<CollectionEditorScreen> {
  late final _title = TextEditingController(text: widget.collection?.s('title') ?? '');
  late final _description = TextEditingController(text: widget.collection?.s('description') ?? '');
  late bool _public = widget.collection?.b('is_public') ?? true;
  late final List<Task> _tasks = [for (final t in widget.collection?.l('tasks') ?? <J>[]) Task.fromJson(t.map)];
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
    final body = {
      'title': _title.text.trim(),
      'description': _description.text,
      'is_public': _public,
      'task_ids': [for (final t in _tasks) t.id],
    };
    try {
      final id = widget.collection?.i('id');
      if (id == null) {
        await api.postJ('/api/collections', body);
      } else {
        await api.putJ('/api/collections/$id', body);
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
    if (!await confirm(context, s['delete_collection_confirm'], ok: s['delete'])) return;
    if (!mounted) return;
    try {
      await AppScope.read(context).api.delete('/api/collections/${widget.collection!.i('id')}');
      if (mounted) Navigator.pop(context, false);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _addTask() async {
    final task = await pickTask(context, exclude: {for (final t in _tasks) t.id});
    if (task != null) setState(() => _tasks.add(task));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.collection == null ? s['new_collection'] : s['edit']),
        actions: [
          if (widget.collection != null) IconButton(icon: Icon(Icons.delete_outline, color: p.danger), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _title, decoration: fieldDecoration(context, s['title'])),
          const SizedBox(height: 12),
          MarkdownField(controller: _description, label: s['description'], minLines: 3),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _public,
            title: Text(s['public_collection']),
            onChanged: (value) => setState(() => _public = value),
          ),
          SectionTitle(s.f('tasks_count', [_tasks.length]), action: s['add'], onAction: _addTask),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: true,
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
          FilledButton(onPressed: _busy ? null : _save, child: Text(s['save'])),
        ],
      ),
    );
  }
}

/// Поиск задачи платформы (для подборок и олимпиад).
Future<Task?> pickTask(BuildContext context, {Set<int> exclude = const {}}) => showModalBottomSheet<Task>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _TaskPicker(exclude: exclude),
    );

class _TaskPicker extends StatefulWidget {
  const _TaskPicker({required this.exclude});

  final Set<int> exclude;

  @override
  State<_TaskPicker> createState() => _TaskPickerState();
}

class _TaskPickerState extends State<_TaskPicker> {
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
      height: MediaQuery.of(context).size.height * 0.8,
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
              decoration: fieldDecoration(context, s['search_tasks'], icon: Icons.search),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: AsyncView<List<Task>>(
              key: ValueKey(_query),
              load: () => api.tasks(search: _query),
              builder: (context, tasks, reload) => ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: tasks.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final task = tasks[i];
                  final added = widget.exclude.contains(task.id);
                  return Opacity(
                    opacity: added ? 0.5 : 1,
                    child: TaskTile(task: task, onTap: added ? () {} : () => Navigator.pop(context, task)),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
