import 'api/models.dart';

/// С какой задачи начать в теме. Задачи по классам не делятся: класс из первого входа
/// задаёт только стартовую сложность (её считает сервер — поле start_difficulty у пользователя).

/// Самый лёгкий уровень — для тех, кто не выбрал класс.
const defaultStartDifficulty = 100;

/// Задача, с которой продолжить в теме. Уровень — стартовый по классу, а если ученик уже решил
/// в теме задачу посложнее — от неё. Берём самую лёгкую нерешённую не ниже уровня, а если таких
/// нет — самую сложную из тех, что легче. Всё решено — null.
Task? pickNextTask(List<Task> tasks, [int startDifficulty = defaultStartDifficulty]) {
  var level = startDifficulty;
  for (final task in tasks) {
    if (task.solved && task.difficulty > level) level = task.difficulty;
  }
  final open = tasks.where((task) => !task.solved).toList()
    ..sort((a, b) => a.difficulty != b.difficulty ? a.difficulty.compareTo(b.difficulty) : a.id.compareTo(b.id));
  for (final task in open) {
    if (task.difficulty >= level) return task;
  }
  return open.isEmpty ? null : open.last;
}
