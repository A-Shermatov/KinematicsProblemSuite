import 'dart:async';

import 'package:flutter/material.dart';

import '../api/json.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/photo_picker.dart';
import '../widgets/rich_content.dart';
import 'jury.dart';
import 'user.dart';

String taskLabel(int index) => String.fromCharCode(65 + index);

({String label, Color color}) phaseStyle(BuildContext context, String phase) {
  final s = S.of(context);
  final p = context.palette;
  return switch (phase) {
    'running' => (label: s['phase_running'], color: p.success),
    'upcoming' => (label: s['phase_upcoming'], color: p.primary),
    'checking' => (label: s['phase_checking'], color: p.warning),
    _ => (label: s['phase_finished'], color: p.muted),
  };
}

/// Вкладка «Олимпиады»: идут, скоро, прошедшие.
class OlympiadsScreen extends StatelessWidget {
  const OlympiadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s['tab_olympiads']),
          actions: [
            IconButton(
              tooltip: s['olympiad_archive'],
              icon: const Icon(Icons.archive_outlined),
              onPressed: () => push(context, const OlympiadArchiveScreen()),
            ),
            const ThemeToggleButton(),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [Tab(text: s['phase_running']), Tab(text: s['phase_upcoming']), Tab(text: s['phase_past'])],
          ),
        ),
        body: AsyncView<List<J>>(
          load: () => api.getList('/api/olympiads'),
          builder: (context, olympiads, reload) {
            List<J> by(bool Function(String phase) test) => olympiads.where((o) => test(o.s('phase'))).toList();
            final running = by((p) => p == 'running' || p == 'checking');
            final upcoming = by((p) => p == 'upcoming')..sort((a, b) => a.s('starts_at').compareTo(b.s('starts_at')));
            final past = by((p) => p == 'finished')..sort((a, b) => b.s('ends_at').compareTo(a.s('ends_at')));
            return TabBarView(
              children: [
                for (final list in [running, upcoming, past])
                  RefreshIndicator(
                    onRefresh: reload,
                    child: list.isEmpty
                        ? const EmptyList()
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: list.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (context, i) => OlympiadCard(olympiad: list[i], onReturn: reload),
                          ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class OlympiadCard extends StatelessWidget {
  const OlympiadCard({super.key, required this.olympiad, this.compact = false, this.onReturn});

  final J olympiad;
  final bool compact;
  final Future<void> Function()? onReturn;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final phase = phaseStyle(context, olympiad.s('phase'));
    final start = olympiad.t('starts_at');
    final end = olympiad.t('ends_at');
    final level = olympiad.sN('level_title');
    return AppCard(
      onTap: () async {
        await push<void>(context, OlympiadScreen(olympiadId: olympiad.i('id')));
        await onReturn?.call();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              Pill(phase.label, color: phase.color),
              if (level != null) Pill(level, color: p.warning),
              if (olympiad.b('is_registered')) Pill(s['registered'], color: p.success, icon: Icons.check_rounded),
              if (olympiad.b('is_jury')) Pill(s['jury'], color: p.danger),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            olympiad.s('title'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            [olympiad.sN('subject_title'), olympiad.s('organizer_name')].whereType<String>().join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
          if (compact) const Spacer() else const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 15, color: p.muted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  start == null ? '' : '${formatDateTime(start)}${end == null || compact ? '' : ' — ${formatDateTime(end)}'}',
                  style: TextStyle(color: p.muted, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!compact) ...[
                Icon(Icons.people_alt_outlined, size: 15, color: p.muted),
                const SizedBox(width: 3),
                Text('${olympiad.i('participants_count')}', style: TextStyle(color: p.muted, fontSize: 12)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Обратный отсчёт до времени [target].
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.target, required this.label, this.onDone});

  final DateTime target;
  final String label;
  final VoidCallback? onDone;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  late final Timer _timer;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (!_done && DateTime.now().isAfter(widget.target)) {
        _done = true;
        widget.onDone?.call();
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    var left = widget.target.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    String two(int n) => n.toString().padLeft(2, '0');
    final days = left.inDays;
    final text = '${days > 0 ? '$days ${S.of(context)['days_short']} ' : ''}${two(left.inHours % 24)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(Icons.timer_outlined, color: p.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.label, style: TextStyle(color: p.primary, fontWeight: FontWeight.w600))),
          Text(
            text,
            style: TextStyle(color: p.primary, fontWeight: FontWeight.w800, fontSize: 18, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

/// Страница олимпиады с вкладками, как на Codeforces.
class OlympiadScreen extends StatefulWidget {
  const OlympiadScreen({super.key, required this.olympiadId});

  final int olympiadId;

  @override
  State<OlympiadScreen> createState() => _OlympiadScreenState();
}

class _OlympiadScreenState extends State<OlympiadScreen> {
  J? _detail;
  Object? _error;

  String get _base => '/api/olympiads/${widget.olympiadId}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final detail = await AppScope.read(context).api.getJ(_base);
      if (mounted) setState(() => _detail = detail);
    } catch (error) {
      if (!mounted) return;
      if (_detail == null) {
        setState(() => _error = error);
      } else {
        showError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final detail = _detail;
    if (detail == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _error != null
            ? ErrorView(
                message: '$_error',
                onRetry: () {
                  setState(() => _error = null);
                  _load();
                },
              )
            : const LoadingView(),
      );
    }
    final user = AppScope.of(context).user;
    final phase = detail.s('phase');
    final staff = detail.b('can_manage') || detail.b('is_jury');
    final tabs = <(String, Widget)>[
      (s['overview'], _OverviewTab(detail: detail, onChanged: _load)),
      if (detail.l('tasks').isNotEmpty) (s['problems'], _ProblemsTab(detail: detail, onChanged: _load)),
      (s['standings'], _StandingsTab(olympiadId: widget.olympiadId)),
      if (detail.b('is_registered')) (s['my_submissions'], _MySubmissionsTab(olympiadId: widget.olympiadId)),
      (s['announcements'], _AnnouncementsTab(olympiadId: widget.olympiadId)),
      if (detail.b('has_editorial')) (s['editorial'], _EditorialTab(olympiadId: widget.olympiadId)),
      if (phase == 'finished' && !detail.b('is_registered') && !staff && user?.isAdmin != true)
        (s['virtual'], _VirtualTab(detail: detail)),
      if (staff) (s['jury'], JuryTab(detail: detail, onChanged: _load)),
    ];
    return DefaultTabController(
      key: ValueKey(tabs.length),
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(detail.s('title'), maxLines: 1, overflow: TextOverflow.ellipsis),
          bottom: TabBar(isScrollable: true, tabs: [for (final tab in tabs) Tab(text: tab.$1)]),
        ),
        body: TabBarView(children: [for (final tab in tabs) tab.$2]),
      ),
    );
  }
}

class _OverviewTab extends StatefulWidget {
  const _OverviewTab({required this.detail, required this.onChanged});

  final J detail;
  final Future<void> Function() onChanged;

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      await widget.onChanged();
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
    final d = widget.detail;
    final api = AppScope.read(context).api;
    final user = AppScope.of(context).user;
    final base = '/api/olympiads/${d.i('id')}';
    final phase = d.s('phase');
    final style = phaseStyle(context, phase);
    final start = d.t('starts_at');
    final end = d.t('ends_at');
    final staff = d.b('can_manage') || d.b('is_jury');
    final canRegister = user != null && !user.isAdmin && !staff && (phase == 'upcoming' || phase == 'running');
    final minRating = d.iN('level_min_rating');
    final maxRating = d.iN('level_max_rating');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            Pill(style.label, color: style.color),
            if (d.sN('level_title') != null) Pill(d.s('level_title'), color: p.warning),
            if (d.sN('subject_title') != null) Pill(d.s('subject_title')),
            if (d.b('results_published')) Pill(s['results_published'], color: p.success),
          ],
        ),
        const SizedBox(height: 12),
        Text(d.s('title'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(s.f('organizer', [d.s('organizer_name')]), style: TextStyle(color: p.muted)),
        const SizedBox(height: 16),
        if (phase == 'upcoming' && start != null)
          Countdown(target: start, label: s['until_start'], onDone: widget.onChanged)
        else if (phase == 'running' && end != null)
          Countdown(target: end, label: s['until_end'], onDone: widget.onChanged),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _InfoRow(icon: Icons.play_circle_outline, label: s['starts'], value: start == null ? '—' : formatDateTime(start)),
                _InfoRow(icon: Icons.stop_circle_outlined, label: s['ends'], value: end == null ? '—' : formatDateTime(end)),
                _InfoRow(icon: Icons.people_alt_outlined, label: s['participants'], value: '${d.i('participants_count')}'),
                _InfoRow(icon: Icons.list_alt_rounded, label: s['problems'], value: '${d.i('tasks_count')}'),
                _InfoRow(icon: Icons.star_outline_rounded, label: s['max_score'], value: '${d.i('max_score')}'),
                if (minRating != null || maxRating != null)
                  _InfoRow(
                    icon: Icons.trending_up_rounded,
                    label: s['rated_for'],
                    value: '${minRating ?? 0} – ${maxRating == null ? '∞' : maxRating - 1}',
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (d.b('jury_invited')) ...[
          AppCard(
            color: p.warningSoft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s['jury_invite_text'], style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : () => _run(() => api.postJ('$base/jury-invitation/decline')),
                        child: Text(s['decline']),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy ? null : () => _run(() => api.postJ('$base/jury-invitation/accept')),
                        child: Text(s['accept']),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (canRegister)
          d.b('is_registered')
              ? (phase == 'upcoming'
                  ? OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              if (await confirm(context, s['unregister_confirm'])) await _run(() => api.delete('$base/register'));
                            },
                      icon: const Icon(Icons.close_rounded),
                      label: Text(s['unregister']),
                    )
                  : Pill(s['registered'], color: p.success, icon: Icons.check_rounded))
              : FilledButton.icon(
                  onPressed: _busy ? null : () => _run(() => api.postJ('$base/register')),
                  icon: const Icon(Icons.how_to_reg_rounded),
                  label: Text(s['register_olympiad']),
                ),
        if (staff)
          Text(d.b('can_manage') ? s['you_organizer'] : s['you_jury'], style: TextStyle(color: p.muted)),
        if (d.s('description').isNotEmpty) ...[
          const SizedBox(height: 16),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: RichContent(d.s('description')))),
        ],
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: p.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: TextStyle(color: p.muted))),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _ProblemsTab extends StatelessWidget {
  const _ProblemsTab({required this.detail, required this.onChanged});

  final J detail;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final tasks = detail.l('tasks');
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: tasks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final task = tasks[i];
        return AppCard(
          onTap: () => push(context, OlympiadProblemScreen(detail: detail, index: i)),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(12)),
                child: Text(taskLabel(i), style: TextStyle(color: p.primary, fontWeight: FontWeight.w900, fontSize: 18)),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(task.s('title'), style: const TextStyle(fontWeight: FontWeight.w600))),
              Pill(s.f('points_short', [task.i('max_points')])),
            ],
          ),
        );
      },
    );
  }
}

/// Условие задачи олимпиады и отправка решения (ответ + обязательное фото).
class OlympiadProblemScreen extends StatefulWidget {
  const OlympiadProblemScreen({super.key, required this.detail, required this.index});

  final J detail;
  final int index;

  @override
  State<OlympiadProblemScreen> createState() => _OlympiadProblemScreenState();
}

class _OlympiadProblemScreenState extends State<OlympiadProblemScreen> {
  final _answer = TextEditingController();
  String? _photo;
  bool _sending = false;
  List<J> _mine = const [];

  J get _task => widget.detail.l('tasks')[widget.index];
  String get _base => '/api/olympiads/${widget.detail.i('id')}';
  bool get _canSubmit => widget.detail.s('phase') == 'running' && widget.detail.b('is_registered');

  @override
  void initState() {
    super.initState();
    if (widget.detail.b('is_registered')) _loadMine();
  }

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  Future<void> _loadMine() async {
    try {
      final all = await AppScope.read(context).api.getList('$_base/my-submissions');
      if (mounted) setState(() => _mine = all.where((x) => x.i('task_id') == _task.i('id')).toList());
    } catch (_) {
      // Отправки — дополнительная информация, без них экран работает.
    }
  }

  Future<void> _submit() async {
    final s = S.of(context);
    final photo = _photo;
    if (photo == null) {
      showMessage(context, s['photo_required']);
      return;
    }
    final api = AppScope.read(context).api;
    setState(() => _sending = true);
    try {
      await api.upload('POST', '$_base/tasks/${_task.i('id')}/submit', fields: {'answer': _answer.text.trim()}, files: {'image': photo});
      if (!mounted) return;
      showMessage(context, s['submitted']);
      setState(() {
        _photo = null;
        _answer.clear();
      });
      await _loadMine();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final task = _task;
    final unit = task.sN('unit');
    return Scaffold(
      appBar: AppBar(title: Text('${taskLabel(widget.index)}. ${task.s('title')}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [Pill(s.f('points_short', [task.i('max_points')])), if (unit != null) ...[const SizedBox(width: 6), Pill(unit, color: p.muted)]]),
          const SizedBox(height: 12),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: RichContent(task.s('condition')))),
          if (_canSubmit) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _answer,
              decoration: fieldDecoration(context, s['answer_optional'], suffix: unit),
            ),
            const SizedBox(height: 10),
            PhotoPicker(path: _photo, onChanged: (path) => setState(() => _photo = path), required: true),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _sending ? null : _submit,
              icon: _sending
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send_rounded),
              label: Text(s['send']),
            ),
            const SizedBox(height: 6),
            Text(s['olympiad_submit_hint'], style: TextStyle(color: p.muted, fontSize: 12)),
          ],
          if (_mine.isNotEmpty) ...[
            SectionTitle(s['my_submissions']),
            for (final sub in _mine) ...[SubmissionCard(submission: sub), const SizedBox(height: 8)],
          ],
        ],
      ),
    );
  }
}

/// Отправка на олимпиаде: ответ, фото, баллы и комментарий жюри.
class SubmissionCard extends StatelessWidget {
  const SubmissionCard({super.key, required this.submission, this.showUser = false, this.trailing});

  final J submission;
  final bool showUser;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final graded = submission.has('graded_at');
    final points = submission.i('points');
    final max = submission.i('max_points');
    final color = !graded ? p.warning : (points >= max ? p.success : (points > 0 ? p.warning : p.danger));
    final submitted = submission.t('submitted_at');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    showUser
                        ? '${submission.s('user_name')} · ${taskLabel(submission.i('task_position') - 1)}'
                        : '${taskLabel(submission.i('task_position') - 1)}. ${submission.s('task_title')}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Pill(graded ? '$points / $max' : s['not_graded'], color: color),
              ],
            ),
            if (submitted != null) Text(formatDateTime(submitted), style: TextStyle(color: p.muted, fontSize: 12)),
            if (submission.s('answer').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(s.f('your_answer', ['${submission.s('answer')} ${submission.s('task_unit')}'.trim()])),
            ],
            if (submission.sN('correct_answer') != null)
              Text(s.f('correct_answer', [submission.s('correct_answer')]), style: TextStyle(color: p.success)),
            if (submission.sN('image_url') != null) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => showImage(context, submission.s('image_url')),
                child: NetImage(submission.s('image_url'), height: 160),
              ),
            ],
            if (submission.s('jury_comment').isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(10)),
                child: Text('💬 ${submission.s('jury_comment')}'),
              ),
            ],
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

/// Картинка на весь экран с масштабированием.
void showImage(BuildContext context, String url) {
  showDialog<void>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(child: InteractiveViewer(maxScale: 5, child: Center(child: NetImage(url)))),
          Positioned(
            top: 8,
            right: 8,
            child: SafeArea(child: IconButton.filledTonal(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
          ),
        ],
      ),
    ),
  );
}

class _StandingsTab extends StatelessWidget {
  const _StandingsTab({required this.olympiadId});

  final int olympiadId;

  @override
  Widget build(BuildContext context) {
    final api = AppScope.read(context).api;
    return AsyncView<J>(
      load: () => api.getJ('/api/olympiads/$olympiadId/standings'),
      builder: (context, standings, reload) => RefreshIndicator(
        onRefresh: reload,
        child: standings.l('rows').isEmpty ? const EmptyList() : StandingsTable(standings: standings),
      ),
    );
  }
}

/// Таблица результатов: место, участник, сумма и баллы по задачам.
class StandingsTable extends StatelessWidget {
  const StandingsTable({super.key, required this.standings});

  final J standings;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final tasks = standings.l('tasks');
    final rows = standings.l('rows');
    final me = AppScope.of(context).user?.id;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        if (standings.b('provisional'))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(s['standings_provisional'], style: TextStyle(color: p.warning, fontSize: 12)),
          ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              showCheckboxColumn: false,
              headingRowHeight: 40,
              dataRowMinHeight: 52,
              dataRowMaxHeight: 60,
              columnSpacing: 18,
              headingTextStyle: TextStyle(fontWeight: FontWeight.w700, color: p.muted),
              columns: [
                const DataColumn(label: Text('#')),
                DataColumn(label: Text(s['participant'])),
                const DataColumn(label: Text('Σ'), numeric: true),
                for (final task in tasks) DataColumn(label: Text(task.s('label')), numeric: true),
                if (standings.b('rated')) const DataColumn(label: Text('Δ'), numeric: true),
              ],
              rows: [
                for (final row in rows)
                  DataRow(
                    color: WidgetStatePropertyAll<Color?>(row.i('user_id') == me ? p.primarySoft : null),
                    onSelectChanged: (_) => push(context, UserScreen(userId: row.i('user_id'))),
                    cells: [
                      DataCell(_Place(place: row.iN('place'), official: row.b('official'))),
                      DataCell(
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${row.s('name')} ${flagEmoji(row.sN('country_code'))}', style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(
                              [row.sN('school'), row.sN('city')].whereType<String>().join(', '),
                              style: TextStyle(color: p.muted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      DataCell(Text('${row.i('total')}', style: const TextStyle(fontWeight: FontWeight.w800))),
                      for (final task in tasks) DataCell(_Cell(cell: row.o('cells').oN('${task.i('id')}'), max: task.i('max_points'))),
                      if (standings.b('rated')) DataCell(_RatingChange(change: row.oN('rating_change'))),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Place extends StatelessWidget {
  const _Place({required this.place, required this.official});

  final int? place;
  final bool official;

  @override
  Widget build(BuildContext context) {
    if (place == null) return const Text('—');
    final medal = switch (place) { 1 => '🥇', 2 => '🥈', 3 => '🥉', _ => null };
    return Text(medal ?? '$place${official ? '' : '*'}', style: TextStyle(fontSize: medal != null ? 18 : 14));
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.cell, required this.max});

  final J? cell;
  final int max;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = cell;
    if (c == null) return Text('·', style: TextStyle(color: p.muted));
    final points = c.i('points');
    final color = !c.b('graded') ? p.warning : (points >= max ? p.success : (points > 0 ? p.warning : p.danger));
    return Text(c.b('graded') ? '$points' : '?', style: TextStyle(color: color, fontWeight: FontWeight.w700));
  }
}

class _RatingChange extends StatelessWidget {
  const _RatingChange({required this.change});

  final J? change;

  @override
  Widget build(BuildContext context) {
    final c = change;
    if (c == null) return const Text('');
    final delta = c.i('new') - c.i('old');
    final p = context.palette;
    return Text(delta >= 0 ? '+$delta' : '$delta', style: TextStyle(color: delta >= 0 ? p.success : p.danger, fontWeight: FontWeight.w700));
  }
}

class _MySubmissionsTab extends StatelessWidget {
  const _MySubmissionsTab({required this.olympiadId});

  final int olympiadId;

  @override
  Widget build(BuildContext context) {
    final api = AppScope.read(context).api;
    return AsyncView<List<J>>(
      load: () => api.getList('/api/olympiads/$olympiadId/my-submissions'),
      builder: (context, items, reload) => RefreshIndicator(
        onRefresh: reload,
        child: items.isEmpty
            ? const EmptyList()
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) => SubmissionCard(submission: items[i]),
              ),
      ),
    );
  }
}

class _AnnouncementsTab extends StatelessWidget {
  const _AnnouncementsTab({required this.olympiadId});

  final int olympiadId;

  @override
  Widget build(BuildContext context) {
    final api = AppScope.read(context).api;
    final p = context.palette;
    return AsyncView<List<J>>(
      load: () => api.getList('/api/olympiads/$olympiadId/announcements'),
      builder: (context, items, reload) => RefreshIndicator(
        onRefresh: reload,
        child: items.isEmpty
            ? const EmptyList()
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final item = items[i];
                  final created = item.t('created_at');
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.campaign_outlined, color: p.primary, size: 20),
                              const SizedBox(width: 8),
                              if (created != null) Text(formatDateTime(created), style: TextStyle(color: p.muted, fontSize: 12)),
                            ],
                          ),
                          if (item.s('text').isNotEmpty) ...[const SizedBox(height: 8), RichContent(item.s('text'))],
                          for (final change in item.l('changes')) ...[
                            const SizedBox(height: 8),
                            Text(change.s('label'), style: const TextStyle(fontWeight: FontWeight.w700)),
                            if (change.l('diff').isNotEmpty)
                              Text.rich(
                                TextSpan(
                                  children: [
                                    for (final part in change.l('diff'))
                                      TextSpan(
                                        text: part.s('text'),
                                        style: switch (part.s('op')) {
                                          'insert' => TextStyle(backgroundColor: p.successSoft, color: p.success),
                                          'delete' => TextStyle(
                                              backgroundColor: p.dangerSoft,
                                              color: p.danger,
                                              decoration: TextDecoration.lineThrough,
                                            ),
                                          _ => null,
                                        },
                                      ),
                                  ],
                                ),
                              )
                            else if (change.sN('after') != null)
                              Text('${change.s('before')} → ${change.s('after')}'),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _EditorialTab extends StatelessWidget {
  const _EditorialTab({required this.olympiadId});

  final int olympiadId;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    return AsyncView<J>(
      load: () => api.getJ('/api/olympiads/$olympiadId/editorial'),
      builder: (context, editorial, reload) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (editorial.s('text').isNotEmpty)
            Card(child: Padding(padding: const EdgeInsets.all(16), child: RichContent(editorial.s('text')))),
          for (final task in editorial.l('tasks')) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${task.s('label')}. ${task.s('title')}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    if (task.sN('answer') != null) ...[
                      const SizedBox(height: 4),
                      Text(s.f('correct_answer', ['${task.s('answer')} ${task.s('unit')}'.trim()]), style: TextStyle(color: p.success)),
                    ],
                    const SizedBox(height: 8),
                    if (task.s('solution').isNotEmpty) RichContent(task.s('solution')) else Text('—', style: TextStyle(color: p.muted)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Виртуальное участие после окончания: свой таймер той же длительности.
class _VirtualTab extends StatefulWidget {
  const _VirtualTab({required this.detail});

  final J detail;

  @override
  State<_VirtualTab> createState() => _VirtualTabState();
}

class _VirtualTabState extends State<_VirtualTab> {
  J? _run;
  bool _loaded = false;
  int _maxDelay = 60;
  int _delay = 0;
  bool _busy = false;
  final _answers = <int, TextEditingController>{};

  String get _base => '/api/olympiads/${widget.detail.i('id')}/virtual';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _answers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final api = AppScope.read(context).api;
    try {
      final data = await api.send('GET', _base);
      final settings = await api.getJ('/api/settings');
      if (!mounted) return;
      setState(() {
        _run = data is Map ? J(data.cast<String, dynamic>()) : null;
        _maxDelay = settings.i('virtual_start_max_minutes');
        _loaded = true;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _loaded = true);
        showError(context, error);
      }
    }
  }

  Future<void> _act(Future<Object?> Function() action) async {
    setState(() => _busy = true);
    try {
      final result = await action();
      if (!mounted) return;
      if (result is J) {
        setState(() => _run = result);
      } else {
        await _load();
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const LoadingView();
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    final run = _run;

    if (run == null) {
      final options = <int>{0, 5, 10, 15, 30, 45, 60}.where((m) => m <= _maxDelay).toList();
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.sports_score_rounded, color: p.primary, size: 36),
                const SizedBox(height: 8),
                Text(s['virtual_title'], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(s['virtual_text'], style: TextStyle(color: p.muted)),
                const SizedBox(height: 16),
                if (options.length > 1)
                  DropdownButtonFormField<int>(
                    initialValue: _delay,
                    decoration: fieldDecoration(context, s['virtual_delay']),
                    items: [
                      for (final m in options)
                        DropdownMenuItem(value: m, child: Text(m == 0 ? s['start_now'] : s.f('in_minutes', [m]))),
                    ],
                    onChanged: (value) => setState(() => _delay = value ?? 0),
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy ? null : () => _act(() => api.postJ(_base, {'delay_minutes': _delay})),
                  child: Text(s['virtual_start']),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final start = run.t('started_at');
    final end = run.t('ends_at');
    if (run.b('scheduled') && start != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Countdown(target: start, label: s['until_start'], onDone: _load),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => _act(() async {
                      await api.delete(_base);
                      return null;
                    }),
            child: Text(s['virtual_cancel']),
          ),
        ],
      );
    }

    final submissions = {for (final sub in run.l('submissions')) sub.i('task_id'): sub};
    final tasks = widget.detail.l('tasks');
    final active = run.b('active');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (active && end != null) Countdown(target: end, label: s['until_end'], onDone: _load),
        if (!active)
          AppCard(
            color: p.primarySoft,
            child: Column(
              children: [
                Text(s['virtual_result'], style: TextStyle(color: p.primary, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text('${run.iN('total') ?? 0} / ${run.i('max_score')}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
                if (run.iN('would_place') != null)
                  Text(s.f('would_place', [run.i('would_place'), run.i('official_participants')]), style: TextStyle(color: p.muted)),
              ],
            ),
          ),
        const SizedBox(height: 12),
        for (var i = 0; i < tasks.length; i++) ...[
          _virtualTask(context, i, tasks[i], submissions[tasks[i].i('id')], active),
          const SizedBox(height: 10),
        ],
        if (active)
          FilledButton.tonal(
            onPressed: _busy
                ? null
                : () async {
                    if (await confirm(context, s['virtual_finish_confirm'])) await _act(() => api.postJ('$_base/finish'));
                  },
            child: Text(s['virtual_finish']),
          ),
      ],
    );
  }

  Widget _virtualTask(BuildContext context, int index, J task, J? submission, bool active) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    final controller = _answers.putIfAbsent(task.i('id'), () => TextEditingController(text: submission?.s('answer') ?? ''));
    final correct = submission?.bN('correct');
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        title: Text('${taskLabel(index)}. ${task.s('title')}', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: submission == null
            ? null
            : Text(
                correct == null ? s.f('your_answer', [submission.s('answer')]) : (correct ? s['st_correct'] : s['st_incorrect']),
                style: TextStyle(color: correct == null ? p.muted : (correct ? p.success : p.danger)),
              ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          RichContent(task.s('condition')),
          const SizedBox(height: 12),
          if (active)
            Row(
              children: [
                Expanded(child: TextField(controller: controller, decoration: fieldDecoration(context, s['answer'], suffix: task.sN('unit')))),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _busy
                      ? null
                      : () => _act(() => api.postJ('$_base/tasks/${task.i('id')}', {'answer': controller.text.trim()})),
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            )
          else if (submission?.sN('correct_answer') != null)
            Text(s.f('correct_answer', [submission!.s('correct_answer')]), style: TextStyle(color: p.success)),
        ],
      ),
    );
  }
}

/// Архив задач прошедших олимпиад.
class OlympiadArchiveScreen extends StatefulWidget {
  const OlympiadArchiveScreen({super.key});

  @override
  State<OlympiadArchiveScreen> createState() => _OlympiadArchiveScreenState();
}

class _OlympiadArchiveScreenState extends State<OlympiadArchiveScreen> {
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
    return Scaffold(
      appBar: AppBar(
        title: Text(s['olympiad_archive']),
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
      body: AsyncView<J>(
        key: ValueKey(_query),
        load: () => api.getJ('/api/olympiads/problems', {'q': _query.isEmpty ? null : _query, 'limit': 200}),
        builder: (context, data, reload) {
          final items = data.l('items');
          return RefreshIndicator(
            onRefresh: reload,
            child: items.isEmpty
                ? const EmptyList()
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final item = items[i];
                      final best = item.iN('my_best');
                      return AppCard(
                        padding: const EdgeInsets.all(14),
                        onTap: () => push(context, OlympiadScreen(olympiadId: item.i('olympiad_id'))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text('${item.s('label')}. ${item.s('title')}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                ),
                                if (item.iN('difficulty') != null) DifficultyBadge(item.i('difficulty')),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(item.s('olympiad_title'), style: TextStyle(color: p.muted, fontSize: 12)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: [
                                if (item.sN('level_title') != null) Pill(item.s('level_title'), color: p.warning),
                                Pill(s.f('solved_of', [item.i('solved'), item.i('tried')]), color: p.success),
                                if (best != null) Pill(s.f('my_best', [best, item.i('max_points')])),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}
