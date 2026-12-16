import 'package:flutter/material.dart';

import '../api/client.dart';
import '../api/json.dart';
import '../api/models.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/photo_picker.dart';
import 'collections.dart';
import 'grading.dart';
import 'help.dart';
import 'login.dart' show PasswordField;
import 'manage_olympiads.dart';
import 'manage_tasks.dart';
import 'server_setup.dart';
import 'task.dart';
import 'teacher_settings.dart';
import 'teachers.dart';
import 'user.dart';

/// Профиль: данные, разделы по роли, язык, тема, сервер, выход.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _changeAvatar(BuildContext context) async {
    final state = AppScope.read(context);
    final path = await pickPhoto(context);
    if (path == null) return;
    try {
      final user = await state.api.upload('PUT', '/api/users/me/avatar', files: {'file': path});
      if (user != null) state.updateUser(User.fromJson(user.map));
    } catch (error) {
      if (context.mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final state = AppScope.of(context);
    final user = state.user;
    if (user == null) return const SizedBox.shrink();
    final role = switch (user.role) { 'admin' => s['role_admin'], 'teacher' => s['role_teacher'], _ => s['role_student'] };
    final place = [user.school, user.city ?? user.regionName].whereType<String>().where((x) => x.isNotEmpty).join(', ');

    return Scaffold(
      appBar: AppBar(title: Text(s['tab_profile']), actions: const [ThemeToggleButton()]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          AppCard(
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _changeAvatar(context),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      UserAvatar(name: user.fullName, url: user.avatarUrl, radius: 34),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle),
                        child: Icon(Icons.camera_alt_rounded, size: 14, color: Theme.of(context).colorScheme.onPrimary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${user.fullName} ${flagEmoji(user.countryCode)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      Text('@${user.username}', style: TextStyle(color: p.muted)),
                      const SizedBox(height: 4),
                      Text(place.isEmpty ? '—' : place, style: TextStyle(color: p.muted, fontSize: 12)),
                      const SizedBox(height: 6),
                      Pill(role, color: user.isAdmin ? p.danger : (user.isTeacher ? p.success : p.primary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (user.isTeacher) ...[
            SectionTitle(s['teacher_tools']),
            _Menu(items: [
              _MenuItem(Icons.library_books_outlined, s['my_tasks'], () => push(context, const ManageTasksScreen())),
              _MenuItem(Icons.rate_review_outlined, s['grading'], () => push(context, const GradingScreen())),
              _MenuItem(Icons.emoji_events_outlined, s['my_olympiads'], () => push(context, const ManageOlympiadsScreen())),
              _MenuItem(Icons.collections_bookmark_outlined, s['my_collections'], () => push(context, const CollectionsScreen(mine: true))),
              _MenuItem(Icons.badge_outlined, s['teacher_profile'], () => push(context, const TeacherSettingsScreen())),
            ]),
          ],
          SectionTitle(s['sections']),
          _Menu(items: [
            if (!user.isAdmin) _MenuItem(Icons.history_rounded, s['my_solutions'], () => push(context, const AttemptsScreen())),
            _MenuItem(Icons.insights_rounded, s['my_achievements'], () => push(context, UserScreen(userId: user.id))),
            _MenuItem(Icons.collections_bookmark_outlined, s['collections'], () => push(context, const CollectionsScreen())),
            _MenuItem(Icons.school_outlined, s['teachers'], () => push(context, const TeachersScreen())),
            _MenuItem(Icons.help_outline_rounded, s['how_it_works'], () => push(context, const HelpScreen())),
          ]),
          SectionTitle(s['account']),
          _Menu(items: [
            _MenuItem(Icons.edit_outlined, s['edit_profile'], () => push(context, const EditProfileScreen())),
            _MenuItem(Icons.lock_outline_rounded, s['change_password'], () => push(context, const ChangePasswordScreen())),
            _MenuItem(Icons.dns_outlined, s['server'], () => push(context, const ServerSetupScreen(initial: false)), subtitle: state.baseUrl),
          ]),
          SectionTitle(s['appearance']),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s['theme'], style: TextStyle(color: p.muted, fontSize: 12)),
                  const SizedBox(height: 6),
                  SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: ThemeMode.light, icon: const Icon(Icons.light_mode_outlined), label: Text(s['theme_light'])),
                      ButtonSegment(value: ThemeMode.system, icon: const Icon(Icons.phone_android_rounded), label: Text(s['theme_system'])),
                      ButtonSegment(value: ThemeMode.dark, icon: const Icon(Icons.dark_mode_outlined), label: Text(s['theme_dark'])),
                    ],
                    selected: {state.themeMode},
                    onSelectionChanged: (value) => state.setThemeMode(value.first),
                  ),
                  const SizedBox(height: 14),
                  Text(s['language'], style: TextStyle(color: p.muted, fontSize: 12)),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: [for (final e in languages.entries) ButtonSegment(value: e.key, label: Text(e.value))],
                    selected: {state.lang},
                    onSelectionChanged: (value) => state.setLang(value.first),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: p.danger, side: BorderSide(color: p.danger.withValues(alpha: 0.4))),
            onPressed: () async {
              if (await confirm(context, s['logout_confirm'])) await state.logout();
            },
            icon: const Icon(Icons.logout_rounded),
            label: Text(s['logout']),
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  const _MenuItem(this.icon, this.title, this.onTap, {this.subtitle});

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String? subtitle;
}

class _Menu extends StatelessWidget {
  const _Menu({required this.items});

  final List<_MenuItem> items;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(indent: 56),
            ListTile(
              leading: Icon(items[i].icon, color: p.primary),
              title: Text(items[i].title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: items[i].subtitle == null ? null : Text(items[i].subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
              onTap: items[i].onTap,
            ),
          ],
        ],
      ),
    );
  }
}

/// Мои решения (ученик и учитель — свои попытки).
class AttemptsScreen extends StatelessWidget {
  const AttemptsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(title: Text(s['my_solutions'])),
      body: AsyncView<List<Attempt>>(
        load: () => api.attempts(),
        builder: (context, attempts, reload) => RefreshIndicator(
          onRefresh: reload,
          child: attempts.isEmpty
              ? const EmptyList()
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: attempts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final attempt = attempts[i];
                    final style = attemptStatusStyle(context, attempt.status);
                    return AppCard(
                      padding: const EdgeInsets.all(12),
                      onTap: () async {
                        await push<void>(context, TaskScreen(taskId: attempt.taskId, title: attempt.taskTitle));
                        await reload();
                      },
                      child: Row(
                        children: [
                          Icon(style.icon, color: style.color),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(attempt.taskTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(
                                  '${attempt.themeTitle} · ${formatDateTime(attempt.createdAt)}',
                                  style: TextStyle(color: p.muted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          if (attempt.answer.isNotEmpty)
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 90),
                              child: Text(attempt.answer, overflow: TextOverflow.ellipsis, style: TextStyle(color: style.color)),
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

/// Имя, логин, область, город, школа.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final User _user = AppScope.read(context).user!;
  late final _firstName = TextEditingController(text: _user.firstName);
  late final _lastName = TextEditingController(text: _user.lastName);
  late final _username = TextEditingController(text: _user.username);
  late final _city = TextEditingController(text: _user.city ?? '');
  late final _school = TextEditingController(text: _user.school ?? '');
  late int? _regionId = _user.regionId;
  List<J> _regions = const [];
  TextEditingController? _cityField;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRegions();
  }

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _username, _city, _school]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadRegions() async {
    try {
      final regions = await AppScope.read(context).api.getList('/api/geo/regions', {'country': _user.countryCode});
      if (mounted) setState(() => _regions = regions);
    } catch (_) {
      // Без справочника областей можно ввести город вручную.
    }
  }

  String get _cityText => (_cityField?.text ?? _city.text).trim();

  Future<void> _save() async {
    final state = AppScope.read(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await state.api.patchJ('/api/users/me', {
        'username': _username.text.trim(),
        'first_name': _firstName.text.trim(),
        'last_name': _lastName.text.trim(),
        'country_code': _user.countryCode,
        'region_id': _regionId,
        'city': _cityText.isEmpty ? null : _cityText,
        'school': _school.text.trim().isEmpty ? null : _school.text.trim(),
      });
      if (updated != null) state.updateUser(User.fromJson(updated.map));
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final cities = _regions.where((r) => r.i('id') == _regionId).expand((r) => r.l('cities')).map((c) => c.s('name')).toList();
    return Scaffold(
      appBar: AppBar(title: Text(s['edit_profile'])),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _firstName, decoration: fieldDecoration(context, s['first_name'], icon: Icons.badge_outlined)),
          const SizedBox(height: 12),
          TextField(controller: _lastName, decoration: fieldDecoration(context, s['last_name'], icon: Icons.badge_outlined)),
          const SizedBox(height: 12),
          TextField(controller: _username, autocorrect: false, decoration: fieldDecoration(context, s['username'], icon: Icons.alternate_email)),
          const SizedBox(height: 12),
          if (_regions.isNotEmpty) ...[
            DropdownButtonFormField<int?>(
              initialValue: _regions.any((r) => r.i('id') == _regionId) ? _regionId : null,
              isExpanded: true,
              decoration: fieldDecoration(context, s['region'], icon: Icons.map_outlined),
              items: [
                DropdownMenuItem<int?>(value: null, child: Text('—')),
                for (final r in _regions) DropdownMenuItem<int?>(value: r.i('id'), child: Text(r.s('name'))),
              ],
              onChanged: (value) => setState(() => _regionId = value),
            ),
            const SizedBox(height: 12),
          ],
          Autocomplete<String>(
            initialValue: TextEditingValue(text: _city.text),
            optionsBuilder: (value) => cities.where((c) => c.toLowerCase().contains(value.text.toLowerCase())),
            fieldViewBuilder: (context, controller, focusNode, onSubmit) {
              _cityField = controller;
              return TextField(
                controller: controller,
                focusNode: focusNode,
                decoration: fieldDecoration(context, s['city'], icon: Icons.location_city_outlined),
              );
            },
          ),
          const SizedBox(height: 12),
          TextField(controller: _school, decoration: fieldDecoration(context, s['school'], icon: Icons.school_outlined)),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: context.palette.danger)),
          ],
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy ? null : _save, child: Text(s['save'])),
        ],
      ),
    );
  }
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _hideCurrent = true;
  bool _hideNext = true;
  bool _busy = false;
  String? _error;
  int _minLength = 8;

  @override
  void initState() {
    super.initState();
    AppScope.read(context).api.getJ('/api/settings').then((settings) {
      if (mounted) setState(() => _minLength = settings.i('password_min_length'));
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final state = AppScope.read(context);
    final s = S(state.lang);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await state.api.postJ('/api/users/me/password', {'current_password': _current.text, 'new_password': _next.text});
      if (!mounted) return;
      showMessage(context, s['password_changed']);
      Navigator.pop(context);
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
    final value = _next.text;
    final checks = [
      (s.f('pw_length', [_minLength]), value.length >= _minLength),
      (s['pw_letter'], RegExp(r'[^\W\d_]', unicode: true).hasMatch(value)),
      (s['pw_digit'], RegExp(r'\d').hasMatch(value)),
      (s['pw_not_username'], value.isNotEmpty && !value.toLowerCase().contains((AppScope.of(context).user?.username ?? '').toLowerCase())),
    ];
    final ok = checks.every((c) => c.$2);
    return Scaffold(
      appBar: AppBar(title: Text(s['change_password'])),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PasswordField(
            controller: _current,
            obscure: _hideCurrent,
            label: s['current_password'],
            onToggle: () => setState(() => _hideCurrent = !_hideCurrent),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          PasswordField(
            controller: _next,
            obscure: _hideNext,
            label: s['new_password'],
            onToggle: () => setState(() => _hideNext = !_hideNext),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          for (final (label, passed) in checks)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(passed ? Icons.check_circle_rounded : Icons.circle_outlined, size: 18, color: passed ? p.success : p.muted),
                  const SizedBox(width: 8),
                  Text(label, style: TextStyle(color: passed ? p.success : p.muted)),
                ],
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: p.danger)),
          ],
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy || !ok || _current.text.isEmpty ? null : _save, child: Text(s['save'])),
        ],
      ),
    );
  }
}
