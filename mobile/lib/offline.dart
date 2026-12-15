import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Ответ, который ученик отправил без связи с сервером. Уйдёт на сервер после подключения.
class PendingAnswer {
  const PendingAnswer({required this.id, required this.taskId, required this.answer, required this.createdAt});

  factory PendingAnswer.fromJson(Map<String, dynamic> json) => PendingAnswer(
        id: '${json['id']}',
        taskId: (json['task_id'] as num).toInt(),
        answer: '${json['answer'] ?? ''}',
        createdAt: DateTime.tryParse('${json['created_at']}')?.toLocal() ?? DateTime.now(),
      );

  final String id;
  final int taskId;
  final String answer;
  final DateTime createdAt;

  Map<String, dynamic> toJson() =>
      {'id': id, 'task_id': taskId, 'answer': answer, 'created_at': createdAt.toUtc().toIso8601String()};
}

/// Офлайн-хранилище: последние ответы сервера на GET-запросы и очередь неотправленных ответов.
/// Всё лежит в SharedPreferences и стирается при выходе из аккаунта или смене сервера.
class OfflineStore {
  OfflineStore(this._prefs);

  static const _cachePrefix = 'offline_cache:';
  static const _indexKey = 'offline_cache_index';
  static const _queueKey = 'offline_queue';

  /// Сколько ответов сервера хранить (самые старые вытесняются).
  static const maxEntries = 300;

  /// Слишком большие ответы (например, весь каталог) не кэшируем, чтобы не раздувать хранилище.
  static const maxEntryLength = 512 * 1024;

  final SharedPreferences _prefs;

  // ---------- Кэш ----------

  /// Сохранённый ответ сервера или null, если его нет.
  Object? read(String key) {
    final raw = _prefs.getString('$_cachePrefix$key');
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  bool has(String key) => _prefs.containsKey('$_cachePrefix$key');

  Future<void> write(String key, Object? data) async {
    final String raw;
    try {
      raw = jsonEncode(data);
    } on JsonUnsupportedObjectError {
      return;
    }
    if (raw.length > maxEntryLength) return;
    final index = _prefs.getStringList(_indexKey) ?? <String>[];
    index
      ..remove(key)
      ..add(key);
    while (index.length > maxEntries) {
      await _prefs.remove('$_cachePrefix${index.removeAt(0)}');
    }
    await _prefs.setString('$_cachePrefix$key', raw);
    await _prefs.setStringList(_indexKey, index);
  }

  // ---------- Очередь ответов ----------

  List<PendingAnswer> get queue {
    final raw = _prefs.getString(_queueKey);
    if (raw == null) return const [];
    try {
      return [
        for (final item in jsonDecode(raw) as List)
          if (item is Map) PendingAnswer.fromJson(item.cast<String, dynamic>()),
      ];
    } on FormatException {
      return const [];
    }
  }

  List<PendingAnswer> pendingFor(int taskId) => [for (final a in queue) if (a.taskId == taskId) a];

  Future<PendingAnswer> enqueue(int taskId, String answer) async {
    final now = DateTime.now();
    final item = PendingAnswer(id: '${now.microsecondsSinceEpoch}', taskId: taskId, answer: answer, createdAt: now);
    await _saveQueue([...queue, item]);
    return item;
  }

  Future<void> remove(String id) => _saveQueue([for (final a in queue) if (a.id != id) a]);

  Future<void> _saveQueue(List<PendingAnswer> items) async {
    if (items.isEmpty) {
      await _prefs.remove(_queueKey);
    } else {
      await _prefs.setString(_queueKey, jsonEncode([for (final a in items) a.toJson()]));
    }
  }

  /// Стирает кэш и очередь: они принадлежат текущему аккаунту на текущем сервере.
  Future<void> clear() async {
    for (final key in _prefs.getStringList(_indexKey) ?? const <String>[]) {
      await _prefs.remove('$_cachePrefix$key');
    }
    await _prefs.remove(_indexKey);
    await _prefs.remove(_queueKey);
  }
}
