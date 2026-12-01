import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../widgets/common.dart';
import 'task.dart';

/// Предметы → темы → задачи.
class SubjectsScreen extends StatelessWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(title: Text(s['subjects'])),
      body: AsyncView<List<Subject>>(
        load: api.subjects,
        builder: (context, subjects, reload) => RefreshIndicator(
          onRefresh: reload,
          child: subjects.isEmpty
              ? const EmptyList()
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: subjects.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final subject = subjects[i];
                    return ListTile(
                      leading: const Icon(Icons.menu_book_outlined),
                      title: Text(subject.title),
                      subtitle: Text(s.f('themes_count', [subject.themesCount])),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => TopicsScreen(subject: subject)),
                      ),
                    );
                  },
                ),
        ),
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
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(title: Text(subject.title)),
      body: AsyncView<List<Topic>>(
        load: () => api.topics(subject.id),
        builder: (context, topics, reload) => RefreshIndicator(
          onRefresh: reload,
          child: topics.isEmpty
              ? const EmptyList()
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: topics.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final topic = topics[i];
                    return ListTile(
                      title: Text(topic.title),
                      subtitle: Text(s.f('tasks_count', [topic.tasksCount])),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => TasksScreen(topic: topic)),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

enum _Progress { all, unsolved, solved }

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key, required this.topic});

  final Topic topic;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  _Progress _progress = _Progress.all;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(title: Text(widget.topic.title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_Progress>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: _Progress.all, label: Text(s['all'])),
                  ButtonSegment(value: _Progress.unsolved, label: Text(s['unsolved'])),
                  ButtonSegment(value: _Progress.solved, label: Text(s['solved'])),
                ],
                selected: {_progress},
                onSelectionChanged: (value) => setState(() => _progress = value.first),
              ),
            ),
          ),
          Expanded(
            child: AsyncView<List<Task>>(
              load: () => api.tasks(topicId: widget.topic.id),
              builder: (context, tasks, reload) {
                final visible = tasks.where((task) => switch (_progress) {
                      _Progress.all => true,
                      _Progress.unsolved => !task.solved,
                      _Progress.solved => task.solved,
                    }).toList();
                return RefreshIndicator(
                  onRefresh: reload,
                  child: visible.isEmpty
                      ? const EmptyList()
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: visible.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, i) => _TaskTile(task: visible[i], onReturn: reload),
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.onReturn});

  final Task task;
  final Future<void> Function() onReturn;

  @override
  Widget build(BuildContext context) {
    final source = [task.sourceTitle, if (task.sourceNumber != null) '№${task.sourceNumber}']
        .whereType<String>()
        .join(' · ');
    return ListTile(
      leading: Icon(
        task.solved ? Icons.check_circle : Icons.radio_button_unchecked,
        color: task.solved ? Colors.green.shade600 : Theme.of(context).hintColor,
      ),
      title: Text(task.title),
      subtitle: source.isEmpty ? null : Text(source, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: DifficultyBadge(task.difficulty),
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => TaskScreen(taskId: task.id, title: task.title)),
        );
        // Задача могла стать решённой.
        await onReturn();
      },
    );
  }
}
