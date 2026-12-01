import 'package:flutter/material.dart';

import '../api/json.dart';
import '../api/models.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/rich_content.dart';
import 'catalog.dart';
import 'manage_collections.dart';

/// Подборки задач от учителей.
class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({super.key, this.mine = false});

  /// Только мои подборки (учитель) — с кнопкой создания.
  final bool mine;

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  int _version = 0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final api = AppScope.read(context).api;
    return Scaffold(
      appBar: AppBar(title: Text(widget.mine ? s['my_collections'] : s['collections'])),
      floatingActionButton: widget.mine
          ? FloatingActionButton.extended(
              onPressed: () async {
                await push<void>(context, const CollectionEditorScreen());
                setState(() => _version++);
              },
              icon: const Icon(Icons.add),
              label: Text(s['create']),
            )
          : null,
      body: AsyncView<List<J>>(
        key: ValueKey(_version),
        load: () => api.getList('/api/collections', {'mine': widget.mine ? true : null}),
        builder: (context, items, reload) => RefreshIndicator(
          onRefresh: reload,
          child: items.isEmpty
              ? const EmptyList()
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final c = items[i];
                    final total = c.i('tasks_count');
                    final solved = c.i('solved_count');
                    return AppCard(
                      onTap: () async {
                        await push<void>(context, CollectionScreen(collectionId: c.i('id')));
                        await reload();
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(c.s('title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                              if (!c.b('is_public')) Pill(s['private'], color: p.muted, icon: Icons.lock_outline),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(c.s('author_name'), style: TextStyle(color: p.muted, fontSize: 12)),
                          if (c.s('description').isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(c.s('description'), maxLines: 2, overflow: TextOverflow.ellipsis),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: total == 0 ? 0 : solved / total,
                                    minHeight: 6,
                                    backgroundColor: p.surface2,
                                    color: p.success,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text('$solved / $total', style: TextStyle(color: p.muted, fontSize: 12)),
                            ],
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

class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key, required this.collectionId});

  final int collectionId;

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  int _version = 0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final api = AppScope.read(context).api;
    return AsyncView<J>(
      key: ValueKey(_version),
      load: () => api.getJ('/api/collections/${widget.collectionId}'),
      builder: (context, c, reload) {
        final tasks = [for (final t in c.l('tasks')) Task.fromJson(t.map)];
        return Scaffold(
          appBar: AppBar(
            title: Text(c.s('title')),
            actions: [
              if (c.b('can_edit'))
                IconButton(
                  tooltip: s['edit'],
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () async {
                    final changed = await push<bool>(context, CollectionEditorScreen(collection: c));
                    if (!context.mounted) return;
                    if (changed == false) {
                      Navigator.pop(context);
                    } else {
                      setState(() => _version++);
                    }
                  },
                ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (c.s('description').isNotEmpty) ...[
                  Card(child: Padding(padding: const EdgeInsets.all(16), child: RichContent(c.s('description')))),
                  const SizedBox(height: 12),
                ],
                for (final task in tasks) ...[TaskTile(task: task, onReturn: reload), const SizedBox(height: 8)],
                if (tasks.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Icon(Icons.inbox_outlined))),
              ],
            ),
          ),
        );
      },
    );
  }
}
