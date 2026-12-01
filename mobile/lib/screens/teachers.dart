import 'dart:async';

import 'package:flutter/material.dart';

import '../api/json.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/rich_content.dart';
import 'catalog.dart';
import 'olympiads.dart' show showImage;

/// Каталог учителей: поиск, сортировка.
class TeachersScreen extends StatefulWidget {
  const TeachersScreen({super.key});

  @override
  State<TeachersScreen> createState() => _TeachersScreenState();
}

class _TeachersScreenState extends State<TeachersScreen> {
  String _query = '';
  String _sort = 'rating';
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
    return Scaffold(
      appBar: AppBar(
        title: Text(s['teachers']),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort,
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (context) => [
              PopupMenuItem(value: 'rating', child: Text(s['sort_rating'])),
              PopupMenuItem(value: 'tasks', child: Text(s['sort_tasks'])),
              PopupMenuItem(value: 'new', child: Text(s['sort_new'])),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              onChanged: (value) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), () => setState(() => _query = value.trim()));
              },
              decoration: fieldDecoration(context, s['search'], icon: Icons.search),
            ),
          ),
        ),
      ),
      body: AsyncView<List<J>>(
        key: ValueKey('$_query$_sort'),
        load: () => api.getList('/api/teachers', {'search': _query, 'sort': _sort}),
        builder: (context, teachers, reload) => RefreshIndicator(
          onRefresh: reload,
          child: teachers.isEmpty
              ? const EmptyList()
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: teachers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _TeacherCard(teacher: teachers[i]),
                ),
        ),
      ),
    );
  }
}

class _TeacherCard extends StatelessWidget {
  const _TeacherCard({required this.teacher});

  final J teacher;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final rating = teacher.dN('rating');
    return AppCard(
      onTap: () => push(context, TeacherScreen(teacherId: teacher.i('id'))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(name: teacher.s('name'), url: teacher.sN('avatar_url'), radius: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(teacher.s('name'), style: const TextStyle(fontWeight: FontWeight.w800))),
                    if (teacher.i('verified_certificates') > 0) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.verified_rounded, size: 16, color: p.primary),
                    ],
                  ],
                ),
                if (teacher.s('headline').isNotEmpty)
                  Text(teacher.s('headline'), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (rating != null) Pill('★ ${rating.toStringAsFixed(1)} (${teacher.i('reviews_count')})', color: Palette.gold),
                    Pill(s.f('tasks_count', [teacher.i('tasks_count')])),
                    for (final subject in teacher.ls('subjects').take(3)) Pill(subject, color: p.muted),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Профиль учителя: о себе, сертификаты, задачи, отзывы (ученик может оставить свой).
class TeacherScreen extends StatefulWidget {
  const TeacherScreen({super.key, required this.teacherId});

  final int teacherId;

  @override
  State<TeacherScreen> createState() => _TeacherScreenState();
}

class _TeacherScreenState extends State<TeacherScreen> {
  int _version = 0;

  Future<void> _writeReview(J? existing) async {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    final text = TextEditingController(text: existing?.s('text') ?? '');
    var rating = existing?.i('rating') ?? 5;
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s['your_review'], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var star = 1; star <= 5; star++)
                    IconButton(
                      onPressed: () => setSheet(() => rating = star),
                      icon: Icon(star <= rating ? Icons.star_rounded : Icons.star_outline_rounded, color: Palette.gold, size: 34),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: text, maxLines: 4, decoration: fieldDecoration(context, s['review_text'])),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s['save'])),
              if (existing != null)
                TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s['delete_review'])),
            ],
          ),
        ),
      ),
    );
    final reviewText = text.text.trim();
    text.dispose();
    if (result == null) return;
    try {
      final path = '/api/teachers/${widget.teacherId}/reviews/me';
      if (result) {
        await api.putJ(path, {'rating': rating, 'text': reviewText});
      } else {
        await api.delete(path);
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
      appBar: AppBar(),
      body: AsyncView<(J, List<J>)>(
        key: ValueKey(_version),
        load: () async {
          final profile = await api.getJ('/api/teachers/${widget.teacherId}');
          final reviews = await api.getList('/api/teachers/${widget.teacherId}/reviews');
          return (profile, reviews);
        },
        builder: (context, data, reload) {
          final (t, reviews) = data;
          final rating = t.dN('rating');
          final certificates = t.l('certificates').where((c) => c.s('status') == 'verified').toList();
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(child: UserAvatar(name: t.s('name'), url: t.sN('avatar_url'), radius: 44)),
                const SizedBox(height: 12),
                Text(t.s('name'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                if (t.s('headline').isNotEmpty) Text(t.s('headline'), textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (rating != null) Pill('★ ${rating.toStringAsFixed(1)} (${t.i('reviews_count')})', color: Palette.gold),
                    if (t.iN('experience_years') != null) Pill(s.f('experience', [t.i('experience_years')]), color: p.success),
                    Pill(s.f('tasks_count', [t.i('tasks_count')])),
                    Pill(s.f('students_count', [t.i('students_count')]), color: p.warning),
                  ],
                ),
                const SizedBox(height: 16),
                if (t.s('bio').isNotEmpty) Card(child: Padding(padding: const EdgeInsets.all(16), child: RichContent(t.s('bio')))),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => push(context, TasksScreen(title: t.s('name'), load: () => api.tasks(authorId: widget.teacherId))),
                  icon: const Icon(Icons.library_books_outlined),
                  label: Text(s['teacher_tasks']),
                ),
                if (certificates.isNotEmpty) ...[
                  SectionTitle(s['certificates']),
                  for (final c in certificates)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        padding: const EdgeInsets.all(12),
                        onTap: c.b('is_pdf') ? null : () => showImage(context, c.s('file_url')),
                        child: Row(
                          children: [
                            Icon(Icons.workspace_premium_rounded, color: p.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.s('title'), style: const TextStyle(fontWeight: FontWeight.w600)),
                                  Text([c.s('issuer'), c.sN('year')].whereType<String>().join(', '), style: TextStyle(color: p.muted, fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                SectionTitle(
                  s['reviews'],
                  action: t.b('can_review') ? (t.oN('my_review') == null ? s['write_review'] : s['edit']) : null,
                  onAction: () => _writeReview(t.oN('my_review')),
                ),
                if (reviews.isEmpty) Text('—', style: TextStyle(color: p.muted)),
                for (final r in reviews) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              UserAvatar(name: r.s('student_name'), url: r.sN('student_avatar_url'), radius: 16),
                              const SizedBox(width: 8),
                              Expanded(child: Text(r.s('student_name'), style: const TextStyle(fontWeight: FontWeight.w600))),
                              Text('★' * r.i('rating'), style: const TextStyle(color: Palette.gold)),
                            ],
                          ),
                          if (r.s('text').isNotEmpty) ...[const SizedBox(height: 8), Text(r.s('text'))],
                          if (r.s('reply').isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(10)),
                              child: Text('↪ ${r.s('reply')}'),
                            ),
                          ],
                        ],
                      ),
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
