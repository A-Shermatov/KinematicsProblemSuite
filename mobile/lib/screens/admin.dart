import 'dart:async';

import 'package:flutter/material.dart';

import '../api/client.dart';
import '../api/json.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'catalog.dart';
import 'grading.dart';
import 'manage_olympiads.dart' show olympiadStatusStyle;
import 'manage_tasks.dart';
import 'olympiads.dart';
import 'user.dart';

/// Обзор для администратора: показатели и разделы управления.
class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    final links = [
      (Icons.account_tree_outlined, s['catalog_structure'], () => push(context, const AdminCatalogScreen())),
      (Icons.library_books_outlined, s['all_tasks'], () => push(context, const ManageTasksScreen(all: true))),
      (Icons.fact_check_outlined, s['all_solutions'], () => push(context, const GradingScreen(admin: true))),
      (Icons.menu_book_outlined, s['tab_tasks'], () => push(context, const SubjectsScreen())),
      (Icons.military_tech_outlined, s['olympiad_levels'], () => push(context, const LevelsScreen())),
      (Icons.place_outlined, s['places'], () => push(context, const PlacesScreen())),
      (Icons.tune_rounded, s['settings'], () => push(context, const AdminSettingsScreen())),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(s['admin_panel']), actions: const [ThemeToggleButton()]),
      body: AsyncView<J>(
        load: () => api.getJ('/api/admin/stats'),
        builder: (context, stats, reload) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.45,
                children: [
                  StatTile(icon: Icons.school_rounded, value: '${stats.i('students')}', label: s['students']),
                  StatTile(icon: Icons.co_present_rounded, value: '${stats.i('teachers')}', label: s['teachers'], color: p.success),
                  StatTile(icon: Icons.library_books_rounded, value: '${stats.i('tasks')}', label: s['tasks_label'], color: p.warning),
                  StatTile(icon: Icons.send_rounded, value: '${stats.i('attempts')}', label: s['stat_attempts']),
                  StatTile(icon: Icons.hourglass_top_rounded, value: '${stats.i('pending')}', label: s['stat_to_check'], color: p.danger),
                  StatTile(icon: Icons.block_rounded, value: '${stats.i('blocked')}', label: s['blocked'], color: p.muted),
                ],
              ),
              SectionTitle(s['management']),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < links.length; i++) ...[
                      if (i > 0) const Divider(indent: 56),
                      ListTile(
                        leading: Icon(links[i].$1, color: p.primary),
                        title: Text(links[i].$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                        trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
                        onTap: links[i].$3,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  if (!await confirm(context, s['recompute_confirm'])) return;
                  if (!context.mounted) return;
                  try {
                    final result = await api.postJ('/api/admin/rating/recompute');
                    if (context.mounted) showMessage(context, s.f('recomputed', [result?.i('olympiads') ?? 0]));
                  } catch (error) {
                    if (context.mounted) showError(context, error);
                  }
                },
                icon: const Icon(Icons.refresh_rounded),
                label: Text(s['recompute_rating']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Модерация: олимпиады на проверке, сертификаты учителей, отзывы.
class ModerationScreen extends StatelessWidget {
  const ModerationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s['moderation']),
          actions: const [ThemeToggleButton()],
          bottom: TabBar(isScrollable: true, tabs: [Tab(text: s['tab_olympiads']), Tab(text: s['certificates']), Tab(text: s['reviews'])]),
        ),
        body: const TabBarView(children: [_OlympiadModeration(), _CertificateModeration(), _ReviewModeration()]),
      ),
    );
  }
}

Future<String?> _askReason(BuildContext context) async {
  final s = S.of(context);
  final text = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(s['reject_reason']),
      content: TextField(controller: text, maxLines: 3, autofocus: true, decoration: fieldDecoration(context, s['reject_reason'])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s['cancel'])),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s['reject'])),
      ],
    ),
  );
  final value = text.text.trim();
  text.dispose();
  return ok == true ? value : null;
}

class _OlympiadModeration extends StatefulWidget {
  const _OlympiadModeration();

  @override
  State<_OlympiadModeration> createState() => _OlympiadModerationState();
}

class _OlympiadModerationState extends State<_OlympiadModeration> {
  String? _status = 'pending';
  int _version = 0;

  Future<void> _review(J o, bool approve) async {
    final api = AppScope.read(context).api;
    String reason = '';
    if (!approve) {
      final value = await _askReason(context);
      if (value == null) return;
      reason = value;
    }
    try {
      await api.postJ('/api/admin/olympiads/${o.i('id')}/review', {'status': approve ? 'published' : 'rejected', 'reason': reason});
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
    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            children: [
              for (final status in [null, 'pending', 'published', 'rejected', 'draft'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(status == null ? s['all'] : olympiadStatusStyle(context, status).label),
                    selected: _status == status,
                    onSelected: (_) => setState(() => _status = status),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: AsyncView<List<J>>(
            key: ValueKey('$_status$_version'),
            load: () => api.getList('/api/admin/olympiads', {'status': _status}),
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
                        final o = items[i];
                        final style = olympiadStatusStyle(context, o.s('status'));
                        return AppCard(
                          onTap: () => push(context, OlympiadScreen(olympiadId: o.i('id'))),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(children: [Pill(style.label, color: style.color), const Spacer(), Text(o.s('organizer_name'), style: TextStyle(color: p.muted, fontSize: 12))]),
                              const SizedBox(height: 8),
                              Text(o.s('title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                              if (o.t('starts_at') != null)
                                Text(formatDateTime(o.t('starts_at')!), style: TextStyle(color: p.muted, fontSize: 12)),
                              if (o.s('status') == 'pending') ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(child: OutlinedButton(onPressed: () => _review(o, false), child: Text(s['reject']))),
                                    const SizedBox(width: 10),
                                    Expanded(child: FilledButton(onPressed: () => _review(o, true), child: Text(s['publish']))),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CertificateModeration extends StatefulWidget {
  const _CertificateModeration();

  @override
  State<_CertificateModeration> createState() => _CertificateModerationState();
}

class _CertificateModerationState extends State<_CertificateModeration> {
  int _version = 0;

  Future<void> _review(J c, bool approve) async {
    final api = AppScope.read(context).api;
    String reason = '';
    if (!approve) {
      final value = await _askReason(context);
      if (value == null) return;
      reason = value;
    }
    try {
      await api.postJ('/api/admin/certificates/${c.i('id')}/review', {'status': approve ? 'verified' : 'rejected', 'reason': reason});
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
    return AsyncView<List<J>>(
      key: ValueKey(_version),
      load: () => api.getList('/api/admin/certificates', {'status': 'pending'}),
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
                  final c = items[i];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(c.s('teacher_name'), style: TextStyle(color: p.muted, fontSize: 12)),
                          Text(c.s('title'), style: const TextStyle(fontWeight: FontWeight.w800)),
                          Text([c.s('issuer'), c.sN('year')].whereType<String>().join(', '), style: TextStyle(color: p.muted)),
                          const SizedBox(height: 8),
                          if (!c.b('is_pdf'))
                            GestureDetector(
                              onTap: () => showImage(context, c.s('file_url')),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.network(AppScope.read(context).resolveUrl(c.s('file_url')), height: 180, fit: BoxFit.cover),
                              ),
                            )
                          else
                            Text('PDF: ${AppScope.read(context).resolveUrl(c.s('file_url'))}', style: TextStyle(color: p.primary)),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: OutlinedButton(onPressed: () => _review(c, false), child: Text(s['reject']))),
                              const SizedBox(width: 10),
                              Expanded(child: FilledButton(onPressed: () => _review(c, true), child: Text(s['verify']))),
                            ],
                          ),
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

class _ReviewModeration extends StatefulWidget {
  const _ReviewModeration();

  @override
  State<_ReviewModeration> createState() => _ReviewModerationState();
}

class _ReviewModerationState extends State<_ReviewModeration> {
  int _version = 0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    return AsyncView<List<J>>(
      key: ValueKey(_version),
      load: () => api.getList('/api/admin/reviews'),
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
                  final r = items[i];
                  final hidden = r.b('is_hidden');
                  return Opacity(
                    opacity: hidden ? 0.55 : 1,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text('${r.s('student_name')} → ${r.s('teacher_name')}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                ),
                                Text('★' * r.i('rating'), style: const TextStyle(color: Palette.gold)),
                              ],
                            ),
                            if (r.s('text').isNotEmpty) ...[const SizedBox(height: 6), Text(r.s('text'))],
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () async {
                                  try {
                                    await api.patchJ('/api/admin/reviews/${r.i('id')}', {'is_hidden': !hidden});
                                    if (context.mounted) setState(() => _version++);
                                  } catch (error) {
                                    if (context.mounted) showError(context, error);
                                  }
                                },
                                icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: p.muted),
                                label: Text(hidden ? s['show'] : s['hide']),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// Пользователи: поиск, фильтр по роли, смена роли, блокировка.
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  String _query = '';
  String? _role;
  int _version = 0;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _actions(J user) async {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(user.s('first_name').isEmpty ? user.s('username') : '${user.s('first_name')} ${user.s('last_name')}', style: const TextStyle(fontWeight: FontWeight.w800))),
            ListTile(leading: const Icon(Icons.person_outline), title: Text(s['open_profile']), onTap: () => Navigator.pop(context, 'open')),
            for (final role in ['student', 'teacher', 'admin'])
              if (role != user.s('role'))
                ListTile(
                  leading: const Icon(Icons.swap_horiz_rounded),
                  title: Text(s.f('make_role', [s['role_$role']])),
                  onTap: () => Navigator.pop(context, 'role:$role'),
                ),
            ListTile(
              leading: Icon(user.b('is_active') ? Icons.block_rounded : Icons.check_circle_outline),
              title: Text(user.b('is_active') ? s['block'] : s['unblock']),
              onTap: () => Navigator.pop(context, 'active'),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    try {
      if (action == 'open') {
        await push<void>(context, UserScreen(userId: user.i('id')));
        return;
      }
      if (action.startsWith('role:')) {
        await api.patchJ('/api/admin/users/${user.i('id')}/role', {'role': action.substring(5)});
      } else {
        await api.patchJ('/api/admin/users/${user.i('id')}/active', {'is_active': !user.b('is_active')});
      }
      if (mounted) setState(() => _version++);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(
        title: Text(s['users']),
        actions: const [ThemeToggleButton()],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(112),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  onChanged: (value) {
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 400), () => setState(() => _query = value.trim()));
                  },
                  decoration: fieldDecoration(context, s['search'], icon: Icons.search),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final role in [null, 'student', 'teacher', 'admin'])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(role == null ? s['all'] : s['role_$role']),
                          selected: _role == role,
                          onSelected: (_) => setState(() => _role = role),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: AsyncView<List<J>>(
        key: ValueKey('$_query$_role$_version'),
        load: () => api.getList('/api/admin/users', {'search': _query, 'role': _role, 'limit': 500}),
        builder: (context, users, reload) => RefreshIndicator(
          onRefresh: reload,
          child: users.isEmpty
              ? const EmptyList()
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final u = users[i];
                    final name = '${u.s('first_name')} ${u.s('last_name')}'.trim();
                    final role = u.s('role');
                    return AppCard(
                      padding: const EdgeInsets.all(12),
                      onTap: () => _actions(u),
                      child: Opacity(
                        opacity: u.b('is_active') ? 1 : 0.5,
                        child: Row(
                          children: [
                            UserAvatar(name: name, url: u.sN('avatar_url')),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('$name ${flagEmoji(u.sN('country_code'))}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Text('@${u.s('username')}', style: TextStyle(color: p.muted, fontSize: 12)),
                                  Text('${u.sN('school') ?? '—'}, ${u.sN('city') ?? '—'}', style: TextStyle(color: p.muted, fontSize: 12)),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Pill(s['role_$role'], color: role == 'admin' ? p.danger : (role == 'teacher' ? p.success : p.primary)),
                                if (!u.b('is_active')) ...[const SizedBox(height: 4), Pill(s['blocked'], color: p.muted)],
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

/// Предметы и темы: добавление, переименование, удаление.
class AdminCatalogScreen extends StatefulWidget {
  const AdminCatalogScreen({super.key});

  @override
  State<AdminCatalogScreen> createState() => _AdminCatalogScreenState();
}

class _AdminCatalogScreenState extends State<AdminCatalogScreen> {
  int _version = 0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(title: Text(s['catalog_structure'])),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          if (await editTitled(context, title: s['new_subject'], path: '/api/admin/subjects')) setState(() => _version++);
        },
        icon: const Icon(Icons.add),
        label: Text(s['subject']),
      ),
      body: AsyncView<List<J>>(
        key: ValueKey(_version),
        load: () => api.getList('/api/subjects'),
        builder: (context, subjects, reload) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          itemCount: subjects.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final subject = subjects[i];
            return NavCard(
              icon: Icons.science_outlined,
              title: subject.s('title'),
              subtitle: s.f('themes_count', [subject.i('themes_count')]),
              onTap: () => push(context, _AdminTopicsScreen(subject: subject)),
              trailing: _EditMenu(
                onEdit: () async {
                  if (await editTitled(context, title: s['edit'], path: '/api/admin/subjects/${subject.i('id')}', item: subject)) {
                    setState(() => _version++);
                  }
                },
                onDelete: () async {
                  if (await deleteItem(context, '/api/admin/subjects/${subject.i('id')}')) setState(() => _version++);
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AdminTopicsScreen extends StatefulWidget {
  const _AdminTopicsScreen({required this.subject});

  final J subject;

  @override
  State<_AdminTopicsScreen> createState() => _AdminTopicsScreenState();
}

class _AdminTopicsScreenState extends State<_AdminTopicsScreen> {
  int _version = 0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    final subjectId = widget.subject.i('id');
    return Scaffold(
      appBar: AppBar(title: Text(widget.subject.s('title'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          if (await editTitled(context, title: s['new_topic'], path: '/api/admin/themes', extra: {'subject_id': subjectId})) {
            setState(() => _version++);
          }
        },
        icon: const Icon(Icons.add),
        label: Text(s['topic']),
      ),
      body: AsyncView<List<J>>(
        key: ValueKey(_version),
        load: () => api.getList('/api/themes', {'subject_id': subjectId}),
        builder: (context, topics, reload) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          itemCount: topics.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final topic = topics[i];
            return NavCard(
              icon: Icons.topic_outlined,
              title: topic.s('title'),
              subtitle: s.f('tasks_count', [topic.i('tasks_count')]),
              onTap: () => push(context, TasksScreen(title: topic.s('title'), load: () => api.tasks(topicId: topic.i('id')))),
              trailing: _EditMenu(
                onEdit: () async {
                  if (await editTitled(context,
                      title: s['edit'], path: '/api/admin/themes/${topic.i('id')}', item: topic, extra: {'subject_id': subjectId})) {
                    setState(() => _version++);
                  }
                },
                onDelete: () async {
                  if (await deleteItem(context, '/api/admin/themes/${topic.i('id')}')) setState(() => _version++);
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EditMenu extends StatelessWidget {
  const _EditMenu({required this.onEdit, required this.onDelete});

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return PopupMenuButton<String>(
      onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
      itemBuilder: (context) => [
        PopupMenuItem(value: 'edit', child: Text(s['edit'])),
        PopupMenuItem(value: 'delete', child: Text(s['delete'])),
      ],
    );
  }
}

/// Диалог «название, описание, позиция» для предмета или темы. true — сохранено.
Future<bool> editTitled(BuildContext context, {required String title, required String path, J? item, Map<String, dynamic> extra = const {}}) async {
  final s = S.of(context);
  final api = AppScope.read(context).api;
  final name = TextEditingController(text: item?.s('title') ?? '');
  final description = TextEditingController(text: item?.s('description') ?? '');
  final position = TextEditingController(text: '${item?.i('position') ?? 0}');
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: name, autofocus: true, decoration: fieldDecoration(context, s['title'])),
          const SizedBox(height: 10),
          TextField(controller: description, maxLines: 2, decoration: fieldDecoration(context, s['description'])),
          const SizedBox(height: 10),
          TextField(controller: position, keyboardType: TextInputType.number, decoration: fieldDecoration(context, s['position'])),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s['cancel'])),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s['save'])),
      ],
    ),
  );
  final body = {
    ...extra,
    'title': name.text.trim(),
    'description': description.text.trim(),
    'position': int.tryParse(position.text) ?? 0,
  };
  name.dispose();
  description.dispose();
  position.dispose();
  if (ok != true) return false;
  try {
    if (item == null) {
      await api.postJ(path, body);
    } else {
      await api.putJ(path, body);
    }
    return true;
  } catch (error) {
    if (context.mounted) showError(context, error);
    return false;
  }
}

Future<bool> deleteItem(BuildContext context, String path) async {
  final s = S.of(context);
  if (!await confirm(context, s['delete_confirm'], ok: s['delete'])) return false;
  if (!context.mounted) return false;
  try {
    await AppScope.read(context).api.delete(path);
    return true;
  } catch (error) {
    if (context.mounted) showError(context, error);
    return false;
  }
}

/// Уровни олимпиад: рейтинг участников и предел длительности.
class LevelsScreen extends StatefulWidget {
  const LevelsScreen({super.key});

  @override
  State<LevelsScreen> createState() => _LevelsScreenState();
}

class _LevelsScreenState extends State<LevelsScreen> {
  int _version = 0;

  Future<void> _edit(J? level) async {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    final c = {
      'title': TextEditingController(text: level?.s('title') ?? ''),
      'description': TextEditingController(text: level?.s('description') ?? ''),
      'min_rating': TextEditingController(text: level?.sN('min_rating') ?? ''),
      'max_rating': TextEditingController(text: level?.sN('max_rating') ?? ''),
      'max_duration_minutes': TextEditingController(text: level?.sN('max_duration_minutes') ?? ''),
      'position': TextEditingController(text: '${level?.i('position') ?? 0}'),
    };
    final labels = {
      'title': s['title'],
      'description': s['description'],
      'min_rating': s['min_rating'],
      'max_rating': s['max_rating'],
      'max_duration_minutes': s['max_duration'],
      'position': s['position'],
    };
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final e in c.entries) ...[
              TextField(
                controller: e.value,
                keyboardType: e.key == 'title' || e.key == 'description' ? TextInputType.text : TextInputType.number,
                decoration: fieldDecoration(context, labels[e.key]!),
              ),
              const SizedBox(height: 10),
            ],
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s['save'])),
          ],
        ),
      ),
    );
    int? n(String key) => int.tryParse(c[key]!.text.trim());
    final body = {
      'title': c['title']!.text.trim(),
      'description': c['description']!.text.trim(),
      'min_rating': n('min_rating'),
      'max_rating': n('max_rating'),
      'max_duration_minutes': n('max_duration_minutes'),
      'position': n('position') ?? 0,
    };
    for (final controller in c.values) {
      controller.dispose();
    }
    if (ok != true || !mounted) return;
    try {
      if (level == null) {
        await api.postJ('/api/admin/olympiad-levels', body);
      } else {
        await api.putJ('/api/admin/olympiad-levels/${level.i('id')}', body);
      }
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
      appBar: AppBar(title: Text(s['olympiad_levels'])),
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(null), child: const Icon(Icons.add)),
      body: AsyncView<List<J>>(
        key: ValueKey(_version),
        load: () => api.getList('/api/olympiads/levels'),
        builder: (context, levels, reload) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          itemCount: levels.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final l = levels[i];
            return AppCard(
              onTap: () => _edit(l),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.s('title'), style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(
                          '${s['rating_range']}: ${l.sN('min_rating') ?? '0'} – ${l.sN('max_rating') ?? '∞'} · '
                          '${s['max_duration']}: ${l.sN('max_duration_minutes') ?? '—'}',
                          style: TextStyle(color: p.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (await deleteItem(context, '/api/admin/olympiad-levels/${l.i('id')}')) setState(() => _version++);
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Настройки платформы.
class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  Map<String, dynamic>? _settings;
  final _fields = {
    'difficulty_max': TextEditingController(),
    'password_min_length': TextEditingController(),
    'olympiad_max_duration_minutes': TextEditingController(),
    'virtual_start_max_minutes': TextEditingController(),
  };
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final settings = await AppScope.read(context).api.getJ('/api/admin/settings');
      if (!mounted) return;
      setState(() {
        _settings = Map<String, dynamic>.from(settings.map);
        for (final e in _fields.entries) {
          e.value.text = settings.s(e.key);
        }
      });
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _save() async {
    final s = S.of(context);
    final settings = _settings!;
    for (final e in _fields.entries) {
      final value = int.tryParse(e.value.text.trim());
      if (value != null) settings[e.key] = value;
    }
    setState(() => _busy = true);
    try {
      await AppScope.read(context).api.putJ('/api/admin/settings', settings);
      if (mounted) showMessage(context, s['saved']);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final settings = _settings;
    return Scaffold(
      appBar: AppBar(title: Text(s['settings'])),
      body: settings == null
          ? const LoadingView()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final e in _fields.entries) ...[
                  TextField(
                    controller: e.value,
                    keyboardType: TextInputType.number,
                    decoration: fieldDecoration(context, s['setting_${e.key}']),
                  ),
                  const SizedBox(height: 12),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s['setting_show_country_field']),
                  value: settings['show_country_field'] == true,
                  onChanged: (value) => setState(() => settings['show_country_field'] = value),
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _busy ? null : _save, child: Text(s['save'])),
              ],
            ),
    );
  }
}

/// Справочник мест: области и города.
class PlacesScreen extends StatefulWidget {
  const PlacesScreen({super.key});

  @override
  State<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends State<PlacesScreen> {
  int _version = 0;

  Future<String?> _ask(String title) async {
    final s = S.of(context);
    final text = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(controller: text, autofocus: true, decoration: fieldDecoration(context, s['title'])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s['cancel'])),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s['add'])),
        ],
      ),
    );
    final value = text.text.trim();
    text.dispose();
    return ok == true && value.isNotEmpty ? value : null;
  }

  Future<void> _run(Future<Object?> Function() action) async {
    try {
      await action();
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
      appBar: AppBar(title: Text(s['places'])),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final name = await _ask(s['new_region']);
          if (name != null) await _run(() => api.postJ('/api/admin/geo/regions', {'country_code': 'TJ', 'name': name}));
        },
        icon: const Icon(Icons.add),
        label: Text(s['region']),
      ),
      body: AsyncView<List<J>>(
        key: ValueKey(_version),
        load: () => api.getList('/api/geo/regions', {'country': 'TJ'}),
        builder: (context, regions, reload) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            for (final r in regions)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ExpansionTile(
                  shape: const Border(),
                  title: Text(r.s('name'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(s.f('cities_count', [r.l('cities').length]), style: TextStyle(color: p.muted)),
                  children: [
                    for (final c in r.l('cities'))
                      ListTile(
                        dense: true,
                        title: Text(c.s('name')),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () async {
                            if (await confirm(context, s['delete_confirm'])) {
                              await _run(() async {
                                await api.delete('/api/admin/geo/cities/${c.i('id')}');
                                return null;
                              });
                            }
                          },
                        ),
                      ),
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: p.danger),
                          onPressed: () async {
                            if (await confirm(context, s['delete_confirm'])) {
                              await _run(() async {
                                await api.delete('/api/admin/geo/regions/${r.i('id')}');
                                return null;
                              });
                            }
                          },
                          child: Text(s['delete']),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final name = await _ask(s['new_city']);
                            if (name != null) await _run(() => api.postJ('/api/admin/geo/cities', {'region_id': r.i('id'), 'name': name}));
                          },
                          icon: const Icon(Icons.add),
                          label: Text(s['city']),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
