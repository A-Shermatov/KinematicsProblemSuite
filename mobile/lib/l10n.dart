import 'package:flutter/widgets.dart';

import 'app_state.dart';

/// Строки интерфейса на трёх языках платформы. Язык содержимого (условия задач)
/// сервер выбирает по заголовку X-Lang — тот же язык.
class S {
  const S(this.lang);

  final String lang;

  static S of(BuildContext context) => S(AppScope.of(context).lang);

  String operator [](String key) => _strings[key]?[lang] ?? _strings[key]?['ru'] ?? key;

  /// Подставляет аргументы вместо {0}, {1}, …
  String f(String key, List<Object?> args) {
    var text = this[key];
    for (var i = 0; i < args.length; i++) {
      text = text.replaceAll('{$i}', '${args[i]}');
    }
    return text;
  }
}

const languages = {'ru': 'Русский', 'en': 'English', 'tg': 'Тоҷикӣ'};

const Map<String, Map<String, String>> _strings = {
  'server_title': {'ru': 'Адрес сервера', 'en': 'Server address', 'tg': 'Суроғаи сервер'},
  'server_intro': {
    'ru': 'Укажите адрес сервера Donish, к которому подключаться.',
    'en': 'Enter the address of the Donish server to connect to.',
    'tg': 'Суроғаи сервери Donish-ро нишон диҳед.',
  },
  'server_help': {
    'ru': 'Если бэкенд запущен на ноутбуке: телефон и ноутбук в одной Wi‑Fi-сети, сервер запущен с --host 0.0.0.0, а в адресе — IP ноутбука.',
    'en': 'If the backend runs on a laptop: the phone and laptop must share a Wi‑Fi network, the server must run with --host 0.0.0.0, and the address must use the laptop IP.',
    'tg': 'Агар бэкенд дар ноутбук бошад: телефон ва ноутбук дар як шабакаи Wi‑Fi, сервер бо --host 0.0.0.0 ва дар суроға IP-и ноутбук.',
  },
  'connect': {'ru': 'Подключиться', 'en': 'Connect', 'tg': 'Пайваст шудан'},
  'server_invalid': {'ru': 'Неверный адрес', 'en': 'Invalid address', 'tg': 'Суроғаи нодуруст'},
  'server_unreachable': {
    'ru': 'Не удалось подключиться к {0}',
    'en': 'Could not connect to {0}',
    'tg': 'Ба {0} пайваст шуда натавонист',
  },
  'server_not_donish': {
    'ru': 'По этому адресу нет сервера Donish',
    'en': 'There is no Donish server at this address',
    'tg': 'Дар ин суроға сервери Donish нест',
  },
  'server': {'ru': 'Сервер', 'en': 'Server', 'tg': 'Сервер'},
  'change_server': {'ru': 'Сменить сервер', 'en': 'Change server', 'tg': 'Иваз кардани сервер'},
  'login': {'ru': 'Войти', 'en': 'Sign in', 'tg': 'Ворид шудан'},
  'username': {'ru': 'Логин', 'en': 'Username', 'tg': 'Номи корбар'},
  'password': {'ru': 'Пароль', 'en': 'Password', 'tg': 'Парол'},
  'no_account': {'ru': 'Нет аккаунта? Зарегистрироваться', 'en': 'No account? Sign up', 'tg': 'Ҳисоб надоред? Бақайдгирӣ'},
  'register': {'ru': 'Регистрация', 'en': 'Sign up', 'tg': 'Бақайдгирӣ'},
  'create_account': {'ru': 'Создать аккаунт', 'en': 'Create account', 'tg': 'Эҷоди ҳисоб'},
  'first_name': {'ru': 'Имя', 'en': 'First name', 'tg': 'Ном'},
  'last_name': {'ru': 'Фамилия', 'en': 'Last name', 'tg': 'Насаб'},
  'required': {'ru': 'Заполните поле', 'en': 'Required', 'tg': 'Майдонро пур кунед'},
  'tab_tasks': {'ru': 'Задачи', 'en': 'Tasks', 'tg': 'Масъалаҳо'},
  'tab_attempts': {'ru': 'Решения', 'en': 'Solutions', 'tg': 'Ҳалҳо'},
  'tab_profile': {'ru': 'Профиль', 'en': 'Profile', 'tg': 'Профил'},
  'subjects': {'ru': 'Предметы', 'en': 'Subjects', 'tg': 'Фанҳо'},
  'themes_count': {'ru': 'Тем: {0}', 'en': 'Themes: {0}', 'tg': 'Мавзӯъҳо: {0}'},
  'tasks_count': {'ru': 'Задач: {0}', 'en': 'Tasks: {0}', 'tg': 'Масъалаҳо: {0}'},
  'all': {'ru': 'Все', 'en': 'All', 'tg': 'Ҳама'},
  'unsolved': {'ru': 'Не решённые', 'en': 'Unsolved', 'tg': 'Ҳалнашуда'},
  'solved': {'ru': 'Решённые', 'en': 'Solved', 'tg': 'Ҳалшуда'},
  'empty': {'ru': 'Здесь пока пусто', 'en': 'Nothing here yet', 'tg': 'Ҳоло холӣ аст'},
  'retry': {'ru': 'Повторить', 'en': 'Retry', 'tg': 'Такрор'},
  'answer': {'ru': 'Ответ', 'en': 'Answer', 'tg': 'Ҷавоб'},
  'send': {'ru': 'Отправить', 'en': 'Submit', 'tg': 'Фиристодан'},
  'photo': {'ru': 'Фото решения', 'en': 'Solution photo', 'tg': 'Акси ҳал'},
  'camera': {'ru': 'Камера', 'en': 'Camera', 'tg': 'Камера'},
  'gallery': {'ru': 'Галерея', 'en': 'Gallery', 'tg': 'Галерея'},
  'remove': {'ru': 'Убрать', 'en': 'Remove', 'tg': 'Хориҷ кардан'},
  'enter_answer': {
    'ru': 'Введите ответ или приложите фото решения',
    'en': 'Enter an answer or attach a photo',
    'tg': 'Ҷавоб ворид кунед ё акси ҳалро замима кунед',
  },
  'st_correct': {'ru': 'Верно!', 'en': 'Correct!', 'tg': 'Дуруст!'},
  'st_incorrect': {'ru': 'Неверно', 'en': 'Incorrect', 'tg': 'Нодуруст'},
  'st_pending': {'ru': 'На проверке у учителя', 'en': 'Waiting for the teacher', 'tg': 'Дар санҷиши муаллим'},
  'st_graded': {'ru': 'Проверено', 'en': 'Graded', 'tg': 'Санҷида шуд'},
  'grade': {'ru': 'Оценка: {0}', 'en': 'Grade: {0}', 'tg': 'Баҳо: {0}'},
  'correct_answer': {'ru': 'Ответ: {0}', 'en': 'Answer: {0}', 'tg': 'Ҷавоб: {0}'},
  'mistake_hint': {
    'ru': 'Подсказка к этому ответу · −{0}% очков',
    'en': 'Hint for this answer · −{0}% points',
    'tg': 'Маслиҳат ба ин ҷавоб · −{0}% хол',
  },
  'hints': {'ru': 'Подсказки', 'en': 'Hints', 'tg': 'Маслиҳатҳо'},
  'open_hint': {'ru': 'Открыть подсказку · −{0}% очков', 'en': 'Open a hint · −{0}% points', 'tg': 'Кушодани маслиҳат · −{0}% хол'},
  'points': {'ru': 'Очков за задачу: {0}', 'en': 'Points for this task: {0}', 'tg': 'Хол барои масъала: {0}'},
  'explanation': {'ru': 'Разбор', 'en': 'Explanation', 'tg': 'Шарҳ'},
  'explanation_later': {
    'ru': 'Разбор откроется после верного ответа или ещё {0} попыток',
    'en': 'The explanation opens after a correct answer or {0} more attempts',
    'tg': 'Шарҳ пас аз ҷавоби дуруст ё боз {0} кӯшиш кушода мешавад',
  },
  'my_attempts': {'ru': 'Мои попытки ({0})', 'en': 'My attempts ({0})', 'tg': 'Кӯшишҳои ман ({0})'},
  'own_task': {'ru': 'Это ваша задача — решать её нельзя', 'en': 'This is your task — you cannot solve it', 'tg': 'Ин масъалаи шумост'},
  'admin_cannot': {
    'ru': 'Администратор не отправляет решения',
    'en': 'Administrators do not submit solutions',
    'tg': 'Маъмур ҳал намефиристад',
  },
  'language': {'ru': 'Язык', 'en': 'Language', 'tg': 'Забон'},
  'logout': {'ru': 'Выйти', 'en': 'Sign out', 'tg': 'Баромадан'},
  'role_student': {'ru': 'Ученик', 'en': 'Student', 'tg': 'Хонанда'},
  'role_teacher': {'ru': 'Учитель', 'en': 'Teacher', 'tg': 'Муаллим'},
  'role_admin': {'ru': 'Администратор', 'en': 'Administrator', 'tg': 'Маъмур'},
  'admin_web': {
    'ru': 'Управление платформой пока доступно в веб-версии.',
    'en': 'Platform management is available in the web version for now.',
    'tg': 'Идоракунии платформа ҳоло дар версияи веб дастрас аст.',
  },
  'no_connection': {'ru': 'Нет связи с сервером', 'en': 'No connection to the server', 'tg': 'Пайвастшавӣ бо сервер нест'},
};
