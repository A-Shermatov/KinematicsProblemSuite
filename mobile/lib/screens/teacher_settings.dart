import 'package:flutter/material.dart';

import '../api/client.dart';
import '../api/json.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/markdown_field.dart';
import '../widgets/photo_picker.dart';
import 'teachers.dart';

/// Профиль учителя: о себе, предметы, сертификаты, ответы на отзывы.
class TeacherSettingsScreen extends StatefulWidget {
  const TeacherSettingsScreen({super.key});

  @override
  State<TeacherSettingsScreen> createState() => _TeacherSettingsScreenState();
}

class _TeacherSettingsScreenState extends State<TeacherSettingsScreen> {
  J? _profile;
  List<J> _subjects = const [];
  List<J> _reviews = const [];
  final _headline = TextEditingController();
  final _bio = TextEditingController();
  final _experience = TextEditingController();
  Set<int> _subjectIds = {};
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _headline.dispose();
    _bio.dispose();
    _experience.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final api = AppScope.read(context).api;
    try {
      final profile = await api.getJ('/api/teachers/me');
      final subjects = await api.getList('/api/subjects');
      final reviews = await api.getList('/api/teachers/${profile.i('id')}/reviews');
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _subjects = subjects;
        _reviews = reviews;
        _headline.text = profile.s('headline');
        _bio.text = profile.s('bio');
        _experience.text = profile.sN('experience_years') ?? '';
        _subjectIds = profile.li('subject_ids').toSet();
      });
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Future<void> _save() async {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    setState(() => _busy = true);
    try {
      await api.putJ('/api/teachers/me', {
        'headline': _headline.text.trim(),
        'bio': _bio.text,
        'experience_years': int.tryParse(_experience.text.trim()),
        'subject_ids': _subjectIds.toList(),
      });
      if (mounted) showMessage(context, s['saved']);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addCertificate() async {
    final s = S.of(context);
    final title = TextEditingController();
    final issuer = TextEditingController();
    final year = TextEditingController();
    String? file;
    final ok = await showModalBottomSheet<bool>(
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
              Text(s['add_certificate'], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              TextField(controller: title, decoration: fieldDecoration(context, s['title'])),
              const SizedBox(height: 10),
              TextField(controller: issuer, decoration: fieldDecoration(context, s['issuer'])),
              const SizedBox(height: 10),
              TextField(controller: year, keyboardType: TextInputType.number, decoration: fieldDecoration(context, s['year'])),
              const SizedBox(height: 10),
              PhotoPicker(path: file, onChanged: (path) => setSheet(() => file = path), required: true),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s['save'])),
            ],
          ),
        ),
      ),
    );
    final fields = {'title': title.text.trim(), 'issuer': issuer.text.trim(), if (year.text.trim().isNotEmpty) 'year': year.text.trim()};
    title.dispose();
    issuer.dispose();
    year.dispose();
    if (ok != true || file == null || !mounted) return;
    try {
      await AppScope.read(context).api.upload('POST', '/api/teachers/me/certificates', fields: fields, files: {'file': file!});
      await _load();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _reply(J review) async {
    final s = S.of(context);
    final text = TextEditingController(text: review.s('reply'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s['reply']),
        content: TextField(controller: text, maxLines: 4, decoration: fieldDecoration(context, s['reply'])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s['cancel'])),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s['send'])),
        ],
      ),
    );
    final value = text.text.trim();
    text.dispose();
    if (ok != true || !mounted) return;
    try {
      await AppScope.read(context).api.postJ('/api/teachers/me/reviews/${review.i('id')}/reply', {'text': value});
      await _load();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final profile = _profile;
    if (profile == null) {
      return Scaffold(appBar: AppBar(), body: _error != null ? ErrorView(message: _error!, onRetry: _load) : const LoadingView());
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(s['teacher_profile']),
        actions: [
          IconButton(
            tooltip: s['open_page'],
            icon: const Icon(Icons.visibility_outlined),
            onPressed: () => push(context, TeacherScreen(teacherId: profile.i('id'))),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(controller: _headline, decoration: fieldDecoration(context, s['headline'], hint: s['headline_hint'])),
            const SizedBox(height: 12),
            TextField(controller: _experience, keyboardType: TextInputType.number, decoration: fieldDecoration(context, s['experience_years'])),
            const SizedBox(height: 12),
            MarkdownField(controller: _bio, label: s['about_me'], minLines: 4),
            const SizedBox(height: 12),
            Text(s['subjects'], style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final subject in _subjects)
                  FilterChip(
                    label: Text(subject.s('title')),
                    selected: _subjectIds.contains(subject.i('id')),
                    onSelected: (on) => setState(() => on ? _subjectIds.add(subject.i('id')) : _subjectIds.remove(subject.i('id'))),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _save, child: Text(s['save'])),
            SectionTitle(s['certificates'], action: s['add'], onAction: _addCertificate),
            for (final c in profile.l('certificates'))
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(Icons.workspace_premium_rounded, color: p.primary),
                  title: Text(c.s('title')),
                  subtitle: Text(
                    switch (c.s('status')) {
                      'verified' => s['cert_verified'],
                      'rejected' => '${s['cert_rejected']}: ${c.s('reject_reason')}',
                      _ => s['cert_pending'],
                    },
                    style: TextStyle(
                      color: switch (c.s('status')) { 'verified' => p.success, 'rejected' => p.danger, _ => p.warning },
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (!await confirm(context, s['delete_confirm'], ok: s['delete'])) return;
                      if (!context.mounted) return;
                      try {
                        await AppScope.read(context).api.delete('/api/teachers/me/certificates/${c.i('id')}');
                        await _load();
                      } catch (error) {
                        if (context.mounted) showError(context, error);
                      }
                    },
                  ),
                ),
              ),
            SectionTitle(s['reviews']),
            if (_reviews.isEmpty) Text('—', style: TextStyle(color: p.muted)),
            for (final r in _reviews)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(r.s('student_name'), style: const TextStyle(fontWeight: FontWeight.w700))),
                          Text('★' * r.i('rating'), style: const TextStyle(color: Palette.gold)),
                        ],
                      ),
                      if (r.s('text').isNotEmpty) Text(r.s('text')),
                      if (r.s('reply').isNotEmpty) Text('↪ ${r.s('reply')}', style: TextStyle(color: p.muted)),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(onPressed: () => _reply(r), child: Text(r.s('reply').isEmpty ? s['reply'] : s['edit'])),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
