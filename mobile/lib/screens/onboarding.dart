import 'package:flutter/material.dart';

import '../api/json.dart';
import '../api/models.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'classes.dart';
import 'task.dart';

/// Классы, которые предлагаем выбрать: физика и олимпиады начинаются с 7-го.
const onboardingGrades = [7, 8, 9, 10, 11];

/// Цели ученика: ключ для сервера, иконка и ключи строк (заголовок, пояснение).
const onboardingGoals = [
  ('olympiad', Icons.emoji_events_outlined, 'ob_goal_olympiad', 'ob_goal_olympiad_text'),
  ('exam', Icons.track_changes_rounded, 'ob_goal_exam', 'ob_goal_exam_text'),
  ('school', Icons.menu_book_outlined, 'ob_goal_school', 'ob_goal_school_text'),
];

/// Номер класса из названия школьного класса учителя: «9 «Б»» → 9, «10-А физика» → 10. Не нашли — null.
int? gradeFromTitle(String? title) {
  final match = RegExp(r'(?<!\d)(1[01]|[7-9])(?!\d)').firstMatch(title ?? '');
  return match == null ? null : int.parse(match.group(1)!);
}

/// Знакомство с платформой для нового ученика: класс → предметы → цель, потом одна лёгкая задача.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  int? _grade;
  final Set<int> _subjects = {};
  String? _goal;
  List<Subject>? _allSubjects;
  Object? _subjectsError;
  J? _joined;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = AppScope.read(context).user;
    _grade = user?.grade;
    _subjects.addAll(user?.subjectIds ?? const []);
    _goal = user?.goal;
    _loadSubjects();
  }

  Future<void> _loadSubjects() async {
    setState(() => _subjectsError = null);
    try {
      final subjects = await AppScope.read(context).api.subjects();
      if (!mounted) return;
      setState(() {
        _allSubjects = subjects;
        // Если предмет на платформе один — выбирать нечего.
        if (subjects.length == 1 && _subjects.isEmpty) _subjects.add(subjects.first.id);
      });
    } catch (error) {
      if (mounted) setState(() => _subjectsError = error);
    }
  }

  Future<void> _joinClass() async {
    final joined = await showModalBottomSheet<J>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const JoinClassSheet(),
    );
    if (joined == null || !mounted) return;
    setState(() {
      _joined = joined;
      // Класс учителя обычно называется «9 «Б»» — подставим номер, если ученик ещё не выбрал сам.
      _grade ??= gradeFromTitle(joined.s('title'));
    });
  }

  Future<User?> _save() async {
    final state = AppScope.read(context);
    setState(() => _saving = true);
    try {
      return await state.api.saveOnboarding(grade: _grade, subjectIds: _subjects.toList(), goal: _goal);
    } catch (error) {
      if (mounted) showError(context, error);
      return null;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _finish() async {
    final state = AppScope.read(context);
    final user = await _save();
    if (user == null) return;
    Task? task;
    try {
      task = await state.api.starterTask();
    } catch (_) {
      // Без задачи просто откроем главный экран.
    }
    final classId = _joined?.i('id');
    // Главный экран откроется сам, а первую задачу покажем поверх него.
    state.updateUser(user);
    if (task != null) {
      await state.navigatorKey.currentState?.push(
        MaterialPageRoute<void>(
            builder: (_) => TaskScreen(taskId: task!.id, title: task.title, welcome: true, classId: classId)),
      );
    }
  }

  Future<void> _skip() async {
    final user = await _save();
    if (user != null && mounted) AppScope.read(context).updateUser(user);
  }

  bool get _canContinue => switch (_step) {
        0 => _grade != null,
        1 => _subjects.isNotEmpty,
        _ => _goal != null,
      };

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final palette = context.palette;
    final user = AppScope.of(context).user;
    final titles = [s['ob_grade_title'], s['ob_subjects_title'], s['ob_goal_title']];

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                children: [
                  Text(
                    s.f('ob_welcome', [user?.firstName.isNotEmpty == true ? user!.firstName : user?.username ?? '']),
                    style: theme.textTheme.bodyMedium?.copyWith(color: palette.primary, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(titles[_step], style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(s.f('ob_step', [_step + 1, 3]), style: TextStyle(color: palette.muted)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: i <= _step ? palette.primary : palette.border,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (_joined != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: palette.successSoft, borderRadius: BorderRadius.circular(12)),
                      child: Text(
                        s.f('ob_joined', [_joined!.s('title'), _joined!.s('teacher_name')]),
                        style: TextStyle(color: palette.success),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  ...switch (_step) {
                    0 => _gradeStep(context),
                    1 => _subjectsStep(context),
                    _ => _goalStep(context),
                  },
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Row(
                children: [
                  if (_step > 0)
                    TextButton.icon(
                      onPressed: _saving ? null : () => setState(() => _step--),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: Text(s['ob_back']),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: !_canContinue || _saving ? null : (_step < 2 ? () => setState(() => _step++) : _finish),
                    child: _saving
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_step < 2 ? s['ob_next'] : s['ob_start']),
                  ),
                ],
              ),
            ),
            TextButton(onPressed: _saving ? null : _skip, child: Text(s['ob_skip'])),
          ],
        ),
      ),
    );
  }

  List<Widget> _gradeStep(BuildContext context) {
    final s = S.of(context);
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final grade in onboardingGrades)
            ChoiceChip(
              label: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text('$grade', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ),
              selected: _grade == grade,
              showCheckmark: false,
              onSelected: (_) => setState(() => _grade = grade),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Text(s['ob_grade_hint'], style: TextStyle(color: context.palette.muted)),
      if (_joined == null) ...[
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: _joinClass, icon: const Icon(Icons.key_rounded), label: Text(s['ob_have_code'])),
        ),
      ],
    ];
  }

  List<Widget> _subjectsStep(BuildContext context) {
    final subjects = _allSubjects;
    if (_subjectsError != null) return [ErrorView(message: '$_subjectsError', onRetry: _loadSubjects)];
    if (subjects == null) return const [LoadingView()];
    return [
      for (final subject in subjects)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _subjects.contains(subject.id),
          title: Text(subject.title),
          onChanged: (on) => setState(() => on == true ? _subjects.add(subject.id) : _subjects.remove(subject.id)),
        ),
    ];
  }

  List<Widget> _goalStep(BuildContext context) {
    final s = S.of(context);
    return [
      for (final (value, icon, title, text) in onboardingGoals)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: _goal == value ? context.palette.primary : context.palette.border, width: 2),
          ),
          child: ListTile(
            leading: Icon(icon, color: _goal == value ? context.palette.primary : null),
            title: Text(s[title], style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(s[text]),
            selected: _goal == value,
            onTap: () => setState(() => _goal = value),
          ),
        ),
    ];
  }
}
