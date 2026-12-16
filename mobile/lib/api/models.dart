// Модели ответов API (поля — как в схемах FastAPI бэкенда).

typedef Json = Map<String, dynamic>;

int _int(Object? v) => (v as num?)?.toInt() ?? 0;
int? _intN(Object? v) => (v as num?)?.toInt();
String _str(Object? v) => v as String? ?? '';
String? _strN(Object? v) => v as String?;
bool _bool(Object? v) => v as bool? ?? false;

class User {
  const User({
    required this.id,
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.avatarUrl,
    this.city,
    this.school,
    this.regionName,
    this.regionId,
    this.countryCode = 'TJ',
    this.grade,
    this.goal,
    this.subjectIds = const [],
    this.onboardingNeeded = false,
    this.startDifficulty = 100,
  });

  factory User.fromJson(Json j) => User(
        id: _int(j['id']),
        username: _str(j['username']),
        firstName: _str(j['first_name']),
        lastName: _str(j['last_name']),
        role: _str(j['role']),
        avatarUrl: _strN(j['avatar_url']),
        city: _strN(j['city']),
        school: _strN(j['school']),
        regionName: _strN(j['region_name']),
        regionId: _intN(j['region_id']),
        countryCode: _strN(j['country_code']) ?? 'TJ',
        grade: _intN(j['grade']),
        goal: _strN(j['goal']),
        subjectIds: [for (final id in (j['subject_ids'] as List? ?? const [])) (id as num).toInt()],
        onboardingNeeded: j['onboarding_needed'] == true,
        startDifficulty: _intN(j['start_difficulty']) ?? 100,
      );

  final int id;
  final String username;
  final String firstName;
  final String lastName;
  final String role;
  final String? avatarUrl;
  final String? city;
  final String? school;
  final String? regionName;
  final int? regionId;
  final String countryCode;

  /// Первый вход: класс, цель (olympiad, exam, school) и выбранные предметы.
  final int? grade;
  final String? goal;
  final List<int> subjectIds;

  /// Ученику ещё не показывали знакомство с платформой.
  final bool onboardingNeeded;

  /// С какой сложности начинать в теме (по классу). Задачи других уровней не скрываются.
  final int startDifficulty;

  String get fullName => [firstName, lastName].where((p) => p.isNotEmpty).join(' ');
  bool get isStudent => role == 'student';
  bool get isAdmin => role == 'admin';
  bool get isTeacher => role == 'teacher';
}

class Subject {
  const Subject({required this.id, required this.title, required this.themesCount});

  factory Subject.fromJson(Json j) =>
      Subject(id: _int(j['id']), title: _str(j['title']), themesCount: _int(j['themes_count']));

  final int id;
  final String title;
  final int themesCount;
}

/// Тема задач (в API — theme; переименовано, чтобы не путать с Theme из Flutter).
class Topic {
  const Topic({required this.id, required this.title, required this.subjectTitle, required this.tasksCount});

  factory Topic.fromJson(Json j) => Topic(
        id: _int(j['id']),
        title: _str(j['title']),
        subjectTitle: _str(j['subject_title']),
        tasksCount: _int(j['tasks_count']),
      );

  final int id;
  final String title;
  final String subjectTitle;
  final int tasksCount;
}

class Task {
  const Task({
    required this.id,
    required this.themeTitle,
    required this.authorId,
    required this.title,
    required this.condition,
    required this.difficulty,
    required this.checkMode,
    required this.answerType,
    required this.solved,
    this.unit,
    this.sourceTitle,
    this.sourceNumber,
  });

  factory Task.fromJson(Json j) => Task(
        id: _int(j['id']),
        themeTitle: _str(j['theme_title']),
        authorId: _int(j['author_id']),
        title: _str(j['title']),
        condition: _str(j['condition']),
        difficulty: _int(j['difficulty']),
        checkMode: _str(j['check_mode']),
        answerType: _str(j['answer_type']),
        solved: _bool(j['solved']),
        unit: _strN(j['unit']),
        sourceTitle: _strN(j['source_title']),
        sourceNumber: _strN(j['source_number']),
      );

  final int id;
  final String themeTitle;
  final int authorId;
  final String title;
  final String condition;
  final int difficulty;

  /// auto — ответ проверяет система, manual — учитель.
  final String checkMode;

  /// number или text.
  final String answerType;
  final bool solved;
  final String? unit;
  final String? sourceTitle;
  final String? sourceNumber;
}

class TaskHelp {
  const TaskHelp({
    required this.hintsTotal,
    required this.hints,
    required this.points,
    required this.hintPenalty,
    required this.hasExplanation,
    required this.attemptsUntilExplanation,
    required this.canOpenHints,
    this.explanation,
  });

  factory TaskHelp.fromJson(Json j) => TaskHelp(
        hintsTotal: _int(j['hints_total']),
        hints: [for (final h in (j['hints'] as List? ?? const [])) '$h'],
        points: _int(j['points']),
        hintPenalty: _int(j['hint_penalty']),
        hasExplanation: _bool(j['has_explanation']),
        explanation: _strN(j['explanation']),
        attemptsUntilExplanation: _int(j['attempts_until_explanation']),
        canOpenHints: _bool(j['can_open_hints']),
      );

  final int hintsTotal;
  final List<String> hints;
  final int points;
  final int hintPenalty;
  final bool hasExplanation;
  final String? explanation;
  final int attemptsUntilExplanation;
  final bool canOpenHints;
}

class Attempt {
  const Attempt({
    required this.id,
    required this.taskId,
    required this.taskTitle,
    required this.themeTitle,
    required this.answer,
    required this.status,
    required this.feedback,
    required this.createdAt,
    required this.mistakeHintAvailable,
    this.imageUrl,
    this.teacherGrade,
    this.correctAnswer,
    this.taskUnit,
    this.mistakeHint,
  });

  factory Attempt.fromJson(Json j) => Attempt(
        id: _int(j['id']),
        taskId: _int(j['task_id']),
        taskTitle: _str(j['task_title']),
        themeTitle: _str(j['theme_title']),
        answer: _str(j['answer']),
        status: _str(j['status']),
        feedback: _str(j['feedback']),
        createdAt: DateTime.tryParse(_str(j['created_at']))?.toLocal() ?? DateTime.now(),
        mistakeHintAvailable: _bool(j['mistake_hint_available']),
        imageUrl: _strN(j['image_url']),
        teacherGrade: _intN(j['teacher_grade']),
        correctAnswer: _strN(j['correct_answer']),
        taskUnit: _strN(j['task_unit']),
        mistakeHint: _strN(j['mistake_hint']),
      );

  final int id;
  final int taskId;
  final String taskTitle;
  final String themeTitle;
  final String answer;

  /// correct, incorrect, pending (ждёт учителя), graded (учитель оценил).
  final String status;
  final String feedback;
  final DateTime createdAt;
  final bool mistakeHintAvailable;
  final String? imageUrl;
  final int? teacherGrade;
  final String? correctAnswer;
  final String? taskUnit;
  final String? mistakeHint;
}
