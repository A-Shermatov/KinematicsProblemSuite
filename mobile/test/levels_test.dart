import 'package:donish/api/models.dart';
import 'package:donish/levels.dart';
import 'package:flutter_test/flutter_test.dart';

Task _task(int id, int difficulty, {bool solved = false}) => Task(
      id: id,
      themeTitle: 'Кинематика',
      authorId: 1,
      title: 'Задача $id',
      condition: '',
      difficulty: difficulty,
      checkMode: 'auto',
      answerType: 'number',
      solved: solved,
    );

void main() {
  final theme = [_task(1, 100), _task(2, 100), _task(3, 200), _task(4, 300), _task(5, 500)];

  test('без класса — самая лёгкая', () {
    expect(pickNextTask(theme)?.id, 1);
  });

  test('класс задаёт только, с чего начать', () {
    expect(pickNextTask(theme, 200)?.id, 3);
    expect(pickNextTask(theme, 400)?.id, 5);
    expect(pickNextTask([_task(1, 100), _task(2, 200)], 300)?.id, 2);
  });

  test('после решённых — дальше от самой сложной решённой', () {
    expect(pickNextTask([_task(1, 100), _task(3, 200, solved: true), _task(4, 300)])?.id, 4);
    expect(pickNextTask([_task(1, 100, solved: true), _task(2, 100), _task(4, 300)], 300)?.id, 4);
    expect(pickNextTask([_task(1, 100), _task(4, 300, solved: true)])?.id, 1);
  });

  test('всё решено — null', () {
    expect(pickNextTask([_task(1, 100, solved: true)]), isNull);
    expect(pickNextTask(const []), isNull);
  });
}
