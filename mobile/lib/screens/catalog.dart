import 'dart:async';

import 'package:flutter/material.dart';

import '../api/json.dart';
import '../api/models.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../levels.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'task.dart';

/// Вкладка «Задачи»: поиск, предметы → темы → задачи, источники.
class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key});

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _query = value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(
        title: Text(s['tab_tasks']),
        actions: [
          IconButton(
            tooltip: s['sources'],
            icon: const Icon(Icons.source_outlined),
            onPressed: () => push(context, const SourcesScreen()),
          ),
          const ThemeToggleButton(),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _search,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              decoration: fieldDecoration(context, s['search_tasks'], icon: Icons.search),
            ),
          ),
        ),
      ),
      body: _query.isNotEmpty
          ? TaskList(key: ValueKey(_query), load: () => api.tasks(search: _query))
          : AsyncView<List<Subject>>(
              load: api.subjects,
              builder: (context, subjects, reload) => RefreshIndicator(
                onRefresh: reload,
                child: subjects.isEmpty
                    ? const EmptyList()
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: subjects.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final subject = subjects[i];
                          return NavCard(
                            icon: Icons.science_outlined,
                            title: subject.title,
                            subtitle: s.f('themes_count', [subject.themesCount]),
                            onTap: () => push(context, TopicsScreen(subject: subject)),
                          );
                        },
                      ),
              ),
            ),
    );
  }
}

/// Карточка перехода: значок, заголовок, подпись, стрелка.
class NavCard extends StatelessWidget {
  const NavCard({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap, this.trailing});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: p.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: p.muted, fontSize: 13)),
                ],
              ],
            ),
          ),
          trailing ?? Icon(Icons.chevron_right_rounded, color: p.muted),
        ],
      ),
    );
  }
}

class TopicsScreen extends StatelessWidget {
  const TopicsScreen({super.key, required this.subject});

  final Subject subject;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.read(context);
    final api = app.api;
    final user = app.user;
    // Подсказка «с чего начать» — ученикам (по классу) и гостям; учителям она не нужна.
    final start = user == null || user.isStudent ? (user?.startDifficulty ?? defaultStartDifficulty) : null;
    return Scaffold(
      appBar: AppBar(title: Text(subject.title)),
      body: AsyncView<List<Topic>>(
        load: () => api.topics(subject.id),
        builder: (context, topics, reload) => RefreshIndicator(
          onRefresh: reload,
          child: topics.isEmpty
              ? const EmptyList()
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: topics.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final topic = topics[i];
                    return NavCard(
                      icon: Icons.topic_outlined,
                      title: topic.title,
                      subtitle: s.f('tasks_count', [topic.tasksCount]),
                      onTap: () => push(
                        context,
                        TasksScreen(title: topic.title, load: () => api.tasks(topicId: topic.id), startDifficulty: start),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

enum Progress { all, unsolved, solved }

/// Список задач с фильтром «Все / Не решённые / Решённые».
class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key, required this.title, required this.load, this.startDifficulty});

  final String title;
  final Future<List<Task>> Function() load;

  /// Задано — над списком показываем задачу, с которой начать (см. pickNextTask).
  final int? startDifficulty;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  Progress _progress = Progress.all;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<Progress>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: Progress.all, label: Text(s['all'])),
                  ButtonSegment(value: Progress.unsolved, label: Text(s['unsolved'])),
                  ButtonSegment(value: Progress.solved, label: Text(s['solved'])),
                ],
                selected: {_progress},
                onSelectionChanged: (value) => setState(() => _progress = value.first),
              ),
            ),
          ),
          Expanded(
            child: TaskList(
              load: widget.load,
              startDifficulty: _progress == Progress.all ? widget.startDifficulty : null,
              filter: (task) => switch (_progress) {
                Progress.all => true,
                Progress.unsolved => !task.solved,
                Progress.solved => task.solved,
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Загружаемый список задач (с обновлением после возврата со страницы задачи).
class TaskList extends StatelessWidget {
  const TaskList({super.key, required this.load, this.filter, this.startDifficulty});

  final Future<List<Task>> Function() load;
  final bool Function(Task task)? filter;

  /// Задано — первой карточкой показываем задачу, с которой начать или продолжить.
  final int? startDifficulty;

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Task>>(
      load: load,
      builder: (context, tasks, reload) {
        final visible = filter == null ? tasks : tasks.where(filter!).toList();
        final next = startDifficulty == null ? null : pickNextTask(tasks, startDifficulty!);
        final header = next == null ? 0 : 1;
        return RefreshIndicator(
          onRefresh: reload,
          child: visible.isEmpty
              ? const EmptyList()
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: visible.length + header,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => i < header
                      ? NextTaskCard(task: next!, started: tasks.any((task) => task.solved), onReturn: reload)
                      : TaskTile(task: visible[i - header], onReturn: reload),
                ),
        );
      },
    );
  }
}

/// «С чего начать» / «Следующая задача» над списком задач темы.
class NextTaskCard extends StatelessWidget {
  const NextTaskCard({super.key, required this.task, required this.started, this.onReturn});

  final Task task;

  /// В теме уже есть решённые задачи — пишем «Следующая задача».
  final bool started;
  final Future<void> Function()? onReturn;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    return AppCard(
      key: const ValueKey('next-task'),
      color: p.primarySoft,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      onTap: () async {
        await push<void>(context, TaskScreen(taskId: task.id, title: task.title));
        await onReturn?.call();
      },
      child: Row(
        children: [
          Icon(Icons.play_circle_fill_rounded, color: p.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s[started ? 'next_task' : 'start_here'], style: TextStyle(color: p.primary, fontSize: 12)),
                const SizedBox(height: 2),
                Text(task.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          DifficultyBadge(task.difficulty),
        ],
      ),
    );
  }
}

class TaskTile extends StatelessWidget {
  const TaskTile({super.key, required this.task, this.onReturn, this.onTap, this.trailing});

  final Task task;
  final Future<void> Function()? onReturn;

  /// Своё действие вместо открытия задачи (например, выбор задачи в редакторе).
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final source = [task.sourceTitle, if (task.sourceNumber != null) '№${task.sourceNumber}'].whereType<String>().join(' · ');
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      onTap: onTap ??
          () async {
            await push<void>(context, TaskScreen(taskId: task.id, title: task.title));
            await onReturn?.call();
          },
      child: Row(
        children: [
          Icon(
            task.solved ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            color: task.solved ? p.success : p.border,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  source.isEmpty ? task.themeTitle : source,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing ?? DifficultyBadge(task.difficulty),
        ],
      ),
    );
  }
}

/// Тренировка: новые, начатые и решённые задачи по всем темам.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  String _progress = 'new';

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(title: Text(s['practice'])),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 'new', label: Text(s['progress_new'])),
                  ButtonSegment(value: 'unsolved', label: Text(s['progress_started'])),
                  ButtonSegment(value: 'solved', label: Text(s['solved'])),
                ],
                selected: {_progress},
                onSelectionChanged: (value) => setState(() => _progress = value.first),
              ),
            ),
          ),
          Expanded(child: TaskList(key: ValueKey(_progress), load: () => api.tasks(progress: _progress))),
        ],
      ),
    );
  }
}

/// Источники: книги, олимпиады, экзамены.
class SourcesScreen extends StatefulWidget {
  const SourcesScreen({super.key});

  @override
  State<SourcesScreen> createState() => _SourcesScreenState();
}

class _SourcesScreenState extends State<SourcesScreen> {
  String? _type;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    final p = context.palette;
    const types = ['book', 'olympiad', 'exam', 'own'];
    return Scaffold(
      appBar: AppBar(title: Text(s['sources'])),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final type in [null, ...types])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(type == null ? s['all'] : s['source_$type']),
                      selected: _type == type,
                      onSelected: (_) => setState(() => _type = type),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: AsyncView<List<J>>(
              key: ValueKey(_type),
              load: () => api.getList('/api/sources', {'type': _type, 'limit': 500}),
              builder: (context, sources, reload) => RefreshIndicator(
                onRefresh: reload,
                child: sources.isEmpty
                    ? const EmptyList()
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: sources.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final source = sources[i];
                          final meta = [source.sN('author'), source.sN('year')].whereType<String>().join(', ');
                          return AppCard(
                            padding: const EdgeInsets.all(14),
                            onTap: () => push(
                              context,
                              TasksScreen(title: source.s('title'), load: () => api.tasks(sourceId: source.i('id'))),
                            ),
                            child: Row(
                              children: [
                                Icon(sourceIcon(source.s('type')), color: p.primary),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(source.s('title'), style: const TextStyle(fontWeight: FontWeight.w600)),
                                      if (meta.isNotEmpty) Text(meta, style: TextStyle(color: p.muted, fontSize: 12)),
                                    ],
                                  ),
                                ),
                                Pill('${source.i('tasks_count')}'),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

IconData sourceIcon(String type) => switch (type) {
      'book' => Icons.menu_book_rounded,
      'olympiad' => Icons.emoji_events_rounded,
      'exam' => Icons.assignment_rounded,
      _ => Icons.edit_note_rounded,
    };
