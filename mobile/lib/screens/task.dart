import 'package:flutter/material.dart';

import '../api/client.dart';
import '../api/models.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/photo_picker.dart';
import '../widgets/rich_content.dart';
import 'classes.dart';
import 'help.dart';
import 'manage_tasks.dart';

/// Условие задачи, ответ (и/или фото решения), результат, подсказки и разбор.
class TaskScreen extends StatefulWidget {
  const TaskScreen({super.key, required this.taskId, this.title, this.welcome = false, this.classId});

  final int taskId;
  final String? title;

  /// Первая задача после знакомства с платформой: подсказка сверху и поздравление после верного ответа.
  final bool welcome;

  /// Класс, в который ученик вступил при знакомстве, — после поздравления предложим перейти туда.
  final int? classId;

  @override
  State<TaskScreen> createState() => _TaskScreenState();
}

class _TaskScreenState extends State<TaskScreen> {
  Task? _task;
  TaskHelp? _help;
  List<Attempt> _attempts = const [];
  Object? _error;

  final _answer = TextEditingController();
  String? _photoPath;
  bool _sending = false;
  bool _hintBusy = false;

  ApiClient get _api => AppScope.read(context).api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  int? _pendingCount;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Очередь ушла на сервер — подтягиваем свежие результаты.
    final count = AppScope.of(context).offline.pendingFor(widget.taskId).length;
    if (_pendingCount != null && count < _pendingCount!) _load();
    _pendingCount = count;
  }

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final api = _api;
    try {
      final results = await Future.wait<Object>([
        api.task(widget.taskId),
        api.taskHelp(widget.taskId),
        api.attempts(taskId: widget.taskId),
      ]);
      if (!mounted) return;
      setState(() {
        _task = results[0] as Task;
        _help = results[1] as TaskHelp;
        _attempts = results[2] as List<Attempt>;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      if (_task == null) {
        setState(() => _error = error);
      } else {
        showError(context, error);
      }
    }
  }

  Future<void> _retry() async {
    setState(() => _error = null);
    await _load();
  }

  Future<void> _submit() async {
    final s = S.of(context);
    final answer = _answer.text.trim();
    if (answer.isEmpty && _photoPath == null) {
      showError(context, s['enter_answer']);
      return;
    }
    FocusScope.of(context).unfocus();
    final api = _api;
    setState(() => _sending = true);
    try {
      final attempt = await api.submit(widget.taskId, answer, _photoPath);
      final help = await api.taskHelp(widget.taskId);
      if (!mounted) return;
      setState(() {
        _attempts = [attempt, ..._attempts];
        _help = help;
        _photoPath = null;
        if (attempt.status == 'correct') _answer.clear();
      });
      if (widget.welcome && attempt.status == 'correct') await _showFirstSolved();
    } on OfflineQueued catch (queued) {
      // Сервер недоступен: ответ лёг в очередь и показан ниже как «Ждёт отправки».
      if (!mounted) return;
      _answer.clear();
      showMessage(context, queued.message);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Следующая лёгкая задача для новичка (не эта).
  Future<Task?> _anotherStarter() async {
    try {
      return await _api.starterTask(skip: widget.taskId);
    } catch (_) {
      return null;
    }
  }

  Future<void> _anotherTask() async {
    final task = await _anotherStarter();
    if (!mounted) return;
    if (task == null) {
      showMessage(context, S.of(context)['ob_no_more']);
      return;
    }
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => TaskScreen(taskId: task.id, title: task.title, welcome: true, classId: widget.classId),
      ),
    );
  }

  Future<void> _showFirstSolved() async {
    final s = S.of(context);
    final classId = widget.classId;
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Text('🎉', style: TextStyle(fontSize: 40)),
        title: Text(s['ob_first_solved'], textAlign: TextAlign.center),
        content: Text(s['ob_first_solved_text'], textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'home'),
            child: Text(classId != null ? s['ob_to_class'] : s['ob_to_home']),
          ),
          FilledButton(onPressed: () => Navigator.pop(context, 'more'), child: Text(s['ob_more'])),
          TextButton(onPressed: () => Navigator.pop(context, 'help'), child: Text(s['how_it_works'])),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'help') {
      await push<void>(context, const HelpScreen());
      return;
    }
    final navigator = Navigator.of(context);
    if (choice == 'home') {
      if (classId != null) {
        await navigator.pushReplacement(MaterialPageRoute<void>(builder: (_) => ClassScreen(classId: classId)));
      } else {
        navigator.pop();
      }
      return;
    }
    final task = await _anotherStarter();
    if (!mounted) return;
    if (task == null) {
      navigator.pop();
      return;
    }
    await navigator.pushReplacement(MaterialPageRoute<void>(builder: (_) => TaskScreen(taskId: task.id, title: task.title)));
  }

  Future<void> _openHint() async {
    final api = _api;
    setState(() => _hintBusy = true);
    try {
      final help = await api.openHint(widget.taskId);
      if (mounted) setState(() => _help = help);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _hintBusy = false);
    }
  }

  Future<void> _openMistakeHint(Attempt attempt) async {
    final api = _api;
    setState(() => _hintBusy = true);
    try {
      final updated = await api.openMistakeHint(attempt.id);
      final help = await api.taskHelp(widget.taskId);
      if (!mounted) return;
      setState(() {
        _attempts = [for (final a in _attempts) a.id == updated.id ? updated : a];
        _help = help;
      });
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _hintBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = _task;
    final help = _help;
    return Scaffold(
      appBar: AppBar(
        title: Text(task?.title ?? widget.title ?? ''),
        actions: [
          if (task != null && (AppScope.of(context).user?.isAdmin == true || AppScope.of(context).user?.id == task.authorId))
            IconButton(
              tooltip: S.of(context)['edit'],
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final changed = await push<bool>(context, TaskEditorScreen(taskId: task.id));
                if (!context.mounted) return;
                if (changed == false) {
                  Navigator.pop(context);
                } else if (changed == true) {
                  await _load();
                }
              },
            ),
        ],
      ),
      body: _error != null
          ? ErrorView(message: '$_error', onRetry: _retry)
          : task == null || help == null
              ? const LoadingView()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: _content(context, task, help),
                  ),
                ),
    );
  }

  List<Widget> _content(BuildContext context, Task task, TaskHelp help) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final user = AppScope.of(context).user;
    final canSubmit = user != null && !user.isAdmin && user.id != task.authorId;
    final source = [task.sourceTitle, if (task.sourceNumber != null) '№${task.sourceNumber}'].whereType<String>().join(' · ');
    final last = _attempts.isEmpty ? null : _attempts.first;

    return [
      Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(task.themeTitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
          DifficultyBadge(task.difficulty),
          if (task.solved) Icon(Icons.check_circle_rounded, size: 18, color: context.palette.success),
        ],
      ),
      if (source.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(source, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
      ],
      if (widget.welcome && canSubmit && !task.solved) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          decoration: BoxDecoration(color: context.palette.primarySoft, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              const Text('👋', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(child: Text(s['ob_first_task_hint'])),
              TextButton(onPressed: _anotherTask, child: Text(s['ob_another'])),
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),
      Card(
        margin: EdgeInsets.zero,
        child: Padding(padding: const EdgeInsets.all(16), child: RichContent(task.condition)),
      ),
      const SizedBox(height: 16),
      if (canSubmit) ..._answerForm(context, task) else Text(user?.isAdmin == true ? s['admin_cannot'] : s['own_task']),
      for (final pending in AppScope.of(context).offline.pendingFor(task.id))
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: Icon(Icons.cloud_upload_outlined, color: context.palette.warning),
          title: Text(pending.answer),
          subtitle: Text('${S.of(context)['offline_waiting']} · ${formatDateTime(pending.createdAt)}'),
        ),
      if (last != null) ...[
        const SizedBox(height: 16),
        _AttemptResult(
          attempt: last,
          penalty: help.hintPenalty,
          busy: _hintBusy,
          onOpenMistakeHint: () => _openMistakeHint(last),
        ),
      ],
      if (help.hintsTotal > 0) ...[
        const SizedBox(height: 16),
        _hintsCard(context, help, canOpen: user?.isStudent == true),
      ],
      if (help.explanation != null) ...[
        const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s['explanation'], style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                RichContent(help.explanation!),
              ],
            ),
          ),
        ),
      ] else if (help.hasExplanation && help.attemptsUntilExplanation > 0) ...[
        const SizedBox(height: 12),
        Text(
          s.f('explanation_later', [help.attemptsUntilExplanation]),
          style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
        ),
      ],
      if (_attempts.length > 1) ...[
        const SizedBox(height: 8),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(s.f('my_attempts', [_attempts.length])),
          children: [
            for (final attempt in _attempts)
              Builder(builder: (context) {
                final style = attemptStatusStyle(context, attempt.status);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(style.icon, color: style.color),
                  title: Text(attempt.answer.isEmpty ? style.label : attempt.answer),
                  subtitle: Text(formatDateTime(attempt.createdAt)),
                );
              }),
          ],
        ),
      ],
    ];
  }

  List<Widget> _answerForm(BuildContext context, Task task) {
    final s = S.of(context);
    final photo = _photoPath;
    return [
      TextField(
        controller: _answer,
        keyboardType: task.answerType == 'number'
            ? const TextInputType.numberWithOptions(decimal: true, signed: true)
            : TextInputType.text,
        textInputAction: TextInputAction.send,
        onSubmitted: (_) => _submit(),
        decoration: fieldDecoration(context, s['answer'], suffix: task.unit, icon: Icons.edit_note_rounded),
      ),
      const SizedBox(height: 6),
      Text(
        task.answerType != 'number'
            ? s['answer_format_text']
            : (task.unit ?? '').isNotEmpty
                ? s.f('answer_format_unit', [task.unit])
                : s['answer_format_number'],
        style: TextStyle(color: context.palette.muted, fontSize: 12),
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => push(context, const HelpScreen(section: 'answer')),
          icon: const Icon(Icons.help_outline_rounded, size: 18),
          label: Text(s['answer_how']),
        ),
      ),
      const SizedBox(height: 10),
      PhotoPicker(path: photo, onChanged: (path) => setState(() => _photoPath = path), required: task.checkMode == 'manual'),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: _sending ? null : _submit,
        icon: _sending
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.send_rounded),
        label: Text(s['send']),
      ),
    ];
  }

  Widget _hintsCard(BuildContext context, TaskHelp help, {required bool canOpen}) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final more = canOpen && help.canOpenHints && help.hints.length < help.hintsTotal;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${s['hints']} (${help.hints.length}/${help.hintsTotal})', style: theme.textTheme.titleMedium),
            for (var i = 0; i < help.hints.length; i++) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 24, child: Text('${i + 1}.', style: theme.textTheme.bodyLarge)),
                  Expanded(child: RichContent(help.hints[i])),
                ],
              ),
            ],
            if (more) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _hintBusy ? null : _openHint,
                icon: const Icon(Icons.lightbulb_outline),
                label: Text(s.f('open_hint', [help.hintPenalty])),
              ),
            ],
            const SizedBox(height: 8),
            Text(s.f('points', [help.points]), style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
          ],
        ),
      ),
    );
  }
}

/// Итог последней попытки. Подсказка к неверному ответу открывается кнопкой (и снижает очки).
class _AttemptResult extends StatelessWidget {
  const _AttemptResult({
    required this.attempt,
    required this.penalty,
    required this.busy,
    required this.onOpenMistakeHint,
  });

  final Attempt attempt;
  final int penalty;
  final bool busy;
  final VoidCallback onOpenMistakeHint;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final style = attemptStatusStyle(context, attempt.status);
    final unit = attempt.taskUnit == null ? '' : ' ${attempt.taskUnit}';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: style.color.withValues(alpha: 0.08),
        border: Border.all(color: style.color.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(style.icon, color: style.color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(style.label, style: TextStyle(fontWeight: FontWeight.w700, color: style.color)),
              ),
              if (attempt.teacherGrade != null) Text(s.f('grade', [attempt.teacherGrade])),
            ],
          ),
          if (attempt.feedback.isNotEmpty) ...[
            const SizedBox(height: 8),
            RichContent(attempt.feedback, style: Theme.of(context).textTheme.bodyMedium),
          ],
          if (attempt.correctAnswer != null) ...[
            const SizedBox(height: 6),
            Text(s.f('correct_answer', ['${attempt.correctAnswer}$unit'])),
          ],
          if (attempt.imageUrl != null) ...[
            const SizedBox(height: 8),
            NetImage(attempt.imageUrl!, height: 160),
          ],
          if (attempt.status == 'incorrect' && attempt.mistakeHintAvailable) ...[
            const Divider(height: 20),
            if (attempt.mistakeHint != null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(padding: EdgeInsets.only(right: 8), child: Text('💡')),
                  Expanded(child: RichContent(attempt.mistakeHint!, style: Theme.of(context).textTheme.bodyMedium)),
                ],
              )
            else
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: busy ? null : onOpenMistakeHint,
                  icon: const Icon(Icons.lightbulb_outline),
                  label: Text(s.f('mistake_hint', [penalty])),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
