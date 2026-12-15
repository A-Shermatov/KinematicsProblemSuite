import { useEffect, useState, type FormEvent } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import {
  Avatar,
  Badge,
  Button,
  ButtonLink,
  Card,
  Difficulty,
  EmptyState,
  ErrorMessage,
  Input,
  Loading,
  PageHeader,
  ProgressBar,
  Select,
  Textarea,
  api,
  cx,
  displayName,
  errorText,
  formatDate,
  formatDateTime,
  fromLocalInput,
  plural,
  t,
  toLocalInput,
  useAsync,
  useAuth,
  useDocumentTitle,
  type Collection,
  type Homework,
  type HomeworkCellStatus,
  type HomeworkProgress,
  type Task,
} from "@kps/shared";
import { TaskRow } from "./Catalog";
import { TaskSearch } from "./manage/ManageCollections";

const TASK_FORMS: [string, string, string] = ["задача", "задачи", "задач"];
const STUDENT_FORMS: [string, string, string] = ["ученик", "ученика", "учеников"];
const DAY_MS = 24 * 60 * 60 * 1000;

/** Ссылка-приглашение: ученик открывает её, входит и сразу попадает в класс. */
export const inviteLink = (code: string) => `${window.location.origin}/classes/join/${code}`;

/** Срок сдачи с подсветкой: выполнено, просрочено, осталось меньше суток. */
function DueBadge({ homework }: { homework: Homework }) {
  const left = new Date(homework.due_at).getTime() - Date.now();
  const done = !homework.can_edit && homework.tasks_count > 0 && homework.solved_count >= homework.tasks_count;
  if (done) return <Badge tone="success">✓ {t("Выполнено")}</Badge>;
  if (homework.is_overdue) return <Badge tone="danger">{t("Просрочено")}</Badge>;
  if (left < 0) return <Badge>{t("Срок прошёл")}</Badge>;
  return <Badge tone={left < DAY_MS ? "warning" : "primary"}>{t("до {0}", [formatDateTime(homework.due_at)])}</Badge>;
}

function HomeworkRow({ homework, showClass }: { homework: Homework; showClass?: boolean }) {
  return (
    <Link to={`/homeworks/${homework.id}`} className="group flex flex-wrap items-center gap-3 px-5 py-4 transition hover:bg-surface-2">
      <div className="min-w-0 flex-1">
        <p className="truncate font-medium text-fg group-hover:text-primary">{homework.title}</p>
        <p className="truncate text-sm text-muted">
          {showClass && `${homework.class_title} · `}
          {homework.tasks_count} {plural(homework.tasks_count, TASK_FORMS)}
        </p>
      </div>
      <div className="w-40 space-y-1">
        {homework.can_edit ? (
          <>
            <ProgressBar value={homework.completed_count ?? 0} max={homework.students_count} />
            <p className="text-xs text-muted">{t("Выполнили {0} из {1}", [homework.completed_count ?? 0, homework.students_count])}</p>
          </>
        ) : (
          <>
            <ProgressBar value={homework.solved_count} max={homework.tasks_count} />
            <p className="text-xs text-muted">{t("Решено {0} из {1}", [homework.solved_count, homework.tasks_count])}</p>
          </>
        )}
      </div>
      <DueBadge homework={homework} />
    </Link>
  );
}

function HomeworkList({ homeworks, showClass, empty }: { homeworks: Homework[]; showClass?: boolean; empty: string }) {
  const now = Date.now();
  const current = homeworks.filter((homework) => new Date(homework.due_at).getTime() >= now);
  const past = homeworks.filter((homework) => new Date(homework.due_at).getTime() < now);
  if (homeworks.length === 0) return <EmptyState icon="📚" title={empty} />;
  return (
    <div className="space-y-6">
      {current.length > 0 && (
        <Card className="divide-y divide-border overflow-hidden">
          {current.map((homework) => (
            <HomeworkRow key={homework.id} homework={homework} showClass={showClass} />
          ))}
        </Card>
      )}
      {past.length > 0 && (
        <div className="space-y-2">
          <h3 className="text-sm font-medium text-muted">{t("Прошедшие")}</h3>
          <Card className="divide-y divide-border overflow-hidden">
            {past.map((homework) => (
              <HomeworkRow key={homework.id} homework={homework} showClass={showClass} />
            ))}
          </Card>
        </div>
      )}
    </div>
  );
}

function JoinClassForm({ initialCode = "" }: { initialCode?: string }) {
  const navigate = useNavigate();
  const [code, setCode] = useState(initialCode);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const submit = async (event?: FormEvent) => {
    event?.preventDefault();
    if (!code.trim()) return;
    setSaving(true);
    setError(null);
    try {
      const joined = await api.classes.join(code);
      navigate(`/classes/${joined.id}`);
    } catch (err) {
      setError(errorText(err));
    } finally {
      setSaving(false);
    }
  };
  return (
    <Card className="p-5">
      <form onSubmit={submit} className="flex flex-wrap items-end gap-3">
        <div className="min-w-48 flex-1">
          <Input
            label={t("Вступить в класс")}
            hint={t("Код из 8 символов даёт учитель")}
            value={code}
            onChange={(e) => setCode(e.target.value.toUpperCase())}
            placeholder="ABCD2345"
            maxLength={16}
            className="font-mono tracking-widest"
            error={error}
          />
        </div>
        <Button type="submit" loading={saving} className="mb-6">
          {t("Вступить")}
        </Button>
      </form>
    </Card>
  );
}

function CreateClassForm() {
  const navigate = useNavigate();
  const [title, setTitle] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setSaving(true);
    setError(null);
    try {
      const created = await api.classes.create({ title, description: "" });
      navigate(`/classes/${created.id}`);
    } catch (err) {
      setError(errorText(err));
    } finally {
      setSaving(false);
    }
  };
  return (
    <Card className="p-5">
      <form onSubmit={submit} className="flex flex-wrap items-end gap-3">
        <div className="min-w-48 flex-1">
          <Input label={t("Новый класс")} value={title} onChange={(e) => setTitle(e.target.value)} placeholder={t("9 «Б», физика")} maxLength={100} required error={error} />
        </div>
        <Button type="submit" loading={saving} className={error ? "mb-6" : undefined}>
          {t("Создать класс")}
        </Button>
      </form>
    </Card>
  );
}

/** Мои классы: ученик вступает по коду, учитель создаёт класс. Ниже — все домашние задания. */
export function ClassesPage() {
  const { code } = useParams();
  const { user } = useAuth();
  const isStudent = user?.role === "student";
  useDocumentTitle(t("Классы"));
  const classes = useAsync(() => api.classes.list(), [user?.id]);
  const homeworks = useAsync(() => api.homeworks.list(), [user?.id]);
  return (
    <>
      <PageHeader
        title={t("Мои классы")}
        subtitle={isStudent ? t("Домашние задания от ваших учителей") : t("Соберите учеников в класс и выдавайте домашние задания со сроком сдачи")}
      />
      <div className="space-y-8">
        {isStudent ? <JoinClassForm key={code} initialCode={code?.toUpperCase() ?? ""} /> : <CreateClassForm />}
        <section className="space-y-3">
          <h2 className="font-semibold text-fg">{t("Домашние задания")}</h2>
          {homeworks.loading && <Loading />}
          {homeworks.error && <ErrorMessage>{homeworks.error}</ErrorMessage>}
          {homeworks.data && (
            <HomeworkList homeworks={homeworks.data} showClass empty={isStudent ? t("Домашних заданий пока нет") : t("Вы ещё не выдавали домашних заданий")} />
          )}
        </section>
        <section className="space-y-3">
          <h2 className="font-semibold text-fg">{t("Классы")}</h2>
          {classes.loading && <Loading />}
          {classes.error && <ErrorMessage>{classes.error}</ErrorMessage>}
          {classes.data && classes.data.length === 0 && (
            <EmptyState icon="🏫" title={isStudent ? t("Вы пока не состоите ни в одном классе") : t("Классов пока нет")} />
          )}
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
            {classes.data?.map((klass) => (
              <Link key={klass.id} to={`/classes/${klass.id}`} className="group">
                <Card className="flex h-full flex-col gap-2 p-5 transition-all group-hover:-translate-y-0.5 group-hover:border-primary/40">
                  <p className="font-semibold text-fg group-hover:text-primary">{klass.title}</p>
                  <p className="text-sm text-muted">
                    {klass.is_teacher
                      ? `${klass.students_count} ${plural(klass.students_count, STUDENT_FORMS)}`
                      : t("Учитель: {0}", [klass.teacher_name])}
                  </p>
                  <p className="mt-auto text-sm text-muted">{t("Заданий: {0}", [klass.homeworks_count])}</p>
                </Card>
              </Link>
            ))}
          </div>
        </section>
      </div>
    </>
  );
}

function InviteCard({ classId, code, onChange }: { classId: number; code: string; onChange: (code: string) => void }) {
  const [copied, setCopied] = useState<"code" | "link" | null>(null);
  const [busy, setBusy] = useState(false);
  const copy = async (what: "code" | "link") => {
    try {
      await navigator.clipboard.writeText(what === "code" ? code : inviteLink(code));
      setCopied(what);
      window.setTimeout(() => setCopied(null), 2000);
    } catch {
      /* буфер обмена недоступен — код виден на экране */
    }
  };
  const renew = async () => {
    if (!window.confirm(t("Создать новый код? Старый перестанет работать, ученики останутся в классе."))) return;
    setBusy(true);
    try {
      onChange((await api.classes.newInviteCode(classId)).invite_code ?? code);
    } finally {
      setBusy(false);
    }
  };
  return (
    <Card className="flex flex-wrap items-center gap-4 p-5">
      <div className="min-w-0 flex-1">
        <p className="text-sm text-muted">{t("Код-приглашение для учеников")}</p>
        <p className="font-mono text-3xl font-bold tracking-[0.3em] text-fg">{code}</p>
        <p className="mt-1 text-xs text-muted">{t("Ученик вводит код в разделе «Классы» или открывает ссылку-приглашение.")}</p>
      </div>
      <div className="flex flex-wrap gap-2">
        <Button variant="secondary" size="sm" onClick={() => copy("code")}>
          {copied === "code" ? t("Скопировано") : t("Копировать код")}
        </Button>
        <Button variant="secondary" size="sm" onClick={() => copy("link")}>
          {copied === "link" ? t("Скопировано") : t("Копировать ссылку")}
        </Button>
        <Button variant="ghost" size="sm" loading={busy} onClick={renew}>
          {t("Новый код")}
        </Button>
      </div>
    </Card>
  );
}

export function ClassPage() {
  const classId = Number(useParams().classId);
  const navigate = useNavigate();
  const { user } = useAuth();
  const { data, error, loading, reload } = useAsync(() => api.classes.get(classId), [classId, user?.id]);
  const [code, setCode] = useState<string | null>(null);
  const [editing, setEditing] = useState(false);
  const [title, setTitle] = useState("");
  const [description, setDescription] = useState("");
  const [actionError, setActionError] = useState<string | null>(null);
  useDocumentTitle(data?.title);
  useEffect(() => {
    if (!data) return;
    setCode(data.invite_code);
    setTitle(data.title);
    setDescription(data.description);
  }, [data]);

  if (loading) return <Loading />;
  if (error || !data) return <ErrorMessage>{error ?? t("Класс не найден")}</ErrorMessage>;

  const run = async (action: () => Promise<unknown>) => {
    setActionError(null);
    try {
      await action();
    } catch (err) {
      setActionError(errorText(err));
    }
  };
  const saveClass = (event: FormEvent) => {
    event.preventDefault();
    run(async () => {
      await api.classes.update(classId, { title, description });
      setEditing(false);
      reload();
    });
  };
  const removeClass = () =>
    window.confirm(t("Удалить класс вместе с домашними заданиями? Решения учеников останутся.")) &&
    run(async () => {
      await api.classes.remove(classId);
      navigate("/classes");
    });
  const leave = () =>
    user &&
    window.confirm(t("Выйти из класса? Вернуться можно по коду учителя.")) &&
    run(async () => {
      await api.classes.removeStudent(classId, user.id);
      navigate("/classes");
    });
  const removeStudent = (studentId: number, name: string) =>
    window.confirm(t("Исключить ученика {0} из класса?", [name])) &&
    run(async () => {
      await api.classes.removeStudent(classId, studentId);
      reload();
    });

  return (
    <>
      <PageHeader
        title={data.title}
        subtitle={data.is_teacher ? `${data.students_count} ${plural(data.students_count, STUDENT_FORMS)}` : t("Учитель: {0}", [data.teacher_name])}
        breadcrumbs={[{ label: t("Классы"), to: "/classes" }, { label: data.title }]}
        actions={
          data.is_teacher ? (
            <>
              <Button variant="secondary" onClick={() => setEditing((value) => !value)}>
                {t("Изменить")}
              </Button>
              <ButtonLink to={`/classes/${classId}/homeworks/new`}>{t("+ Домашнее задание")}</ButtonLink>
            </>
          ) : (
            <Button variant="ghost" onClick={leave}>
              {t("Выйти из класса")}
            </Button>
          )
        }
      />
      {actionError && <ErrorMessage>{actionError}</ErrorMessage>}
      {data.description && !editing && <p className="mb-6 max-w-3xl whitespace-pre-line text-fg">{data.description}</p>}
      <div className="space-y-8">
        {editing && (
          <Card className="p-5">
            <form onSubmit={saveClass} className="space-y-4">
              <Input label={t("Название")} value={title} onChange={(e) => setTitle(e.target.value)} maxLength={100} required />
              <Textarea label={t("Описание")} value={description} onChange={(e) => setDescription(e.target.value)} rows={2} maxLength={1000} />
              <div className="flex flex-wrap justify-end gap-2">
                <Button variant="danger" onClick={removeClass} className="mr-auto">
                  {t("Удалить класс")}
                </Button>
                <Button variant="ghost" onClick={() => setEditing(false)}>
                  {t("Отмена")}
                </Button>
                <Button type="submit">{t("Сохранить")}</Button>
              </div>
            </form>
          </Card>
        )}
        {data.is_teacher && code && <InviteCard classId={classId} code={code} onChange={setCode} />}
        <section className="space-y-3">
          <h2 className="font-semibold text-fg">{t("Домашние задания")}</h2>
          <HomeworkList homeworks={data.homeworks} empty={data.is_teacher ? t("Выдайте классу первое домашнее задание") : t("Домашних заданий пока нет")} />
        </section>
        {data.is_teacher && (
          <section className="space-y-3">
            <h2 className="font-semibold text-fg">
              {t("Ученики")} <span className="text-sm font-normal text-muted">{data.students.length}</span>
            </h2>
            {data.students.length === 0 ? (
              <EmptyState icon="👋" title={t("Пока никто не вступил — поделитесь кодом с учениками")} />
            ) : (
              <Card className="divide-y divide-border overflow-hidden">
                {data.students.map((student) => {
                  const name = displayName(student);
                  return (
                    <div key={student.id} className="flex flex-wrap items-center gap-3 px-5 py-3">
                      <Avatar src={student.avatar_url} name={name} size={36} />
                      <div className="min-w-0 flex-1">
                        <Link to={`/users/${student.id}`} className="block truncate font-medium text-fg hover:text-primary">
                          {name}
                        </Link>
                        <p className="truncate text-xs text-muted">
                          @{student.username} · {t("в классе с {0}", [formatDate(student.joined_at)])}
                        </p>
                      </div>
                      <span className="text-sm text-muted">{t("Выполнено заданий: {0} из {1}", [student.completed_homeworks, data.homeworks_count])}</span>
                      <Button variant="ghost" size="sm" onClick={() => removeStudent(student.id, name)} aria-label={t("Исключить")}>
                        ✕
                      </Button>
                    </div>
                  );
                })}
              </Card>
            )}
          </section>
        )}
      </div>
    </>
  );
}

const CELL_META: Record<HomeworkCellStatus, { symbol: string; className: string; label: string }> = {
  solved: { symbol: "✓", className: "bg-success-soft text-success", label: t("Решено в срок") },
  late: { symbol: "✓", className: "bg-warning-soft text-warning", label: t("Решено после срока") },
  pending: { symbol: "⏳", className: "bg-primary-soft text-primary", label: t("Ждёт проверки") },
  tried: { symbol: "✗", className: "bg-danger-soft text-danger", label: t("Есть неверные попытки") },
  none: { symbol: "·", className: "bg-surface-2 text-muted", label: t("Не начато") },
};

function ProgressTable({ progress }: { progress: HomeworkProgress }) {
  if (progress.students.length === 0) return <EmptyState icon="👋" title={t("В классе пока нет учеников")} />;
  return (
    <Card className="overflow-x-auto">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b border-border text-left text-muted">
            <th className="px-4 py-3 font-medium">{t("Ученик")}</th>
            {progress.tasks.map((task, index) => (
              <th key={task.id} className="px-2 py-3 text-center font-medium" title={task.title}>
                <Link to={`/tasks/${task.id}`} className="hover:text-primary">
                  {index + 1}
                </Link>
              </th>
            ))}
            <th className="px-4 py-3 text-right font-medium">{t("Решено")}</th>
          </tr>
        </thead>
        <tbody className="divide-y divide-border">
          {progress.students.map((student) => (
            <tr key={student.id}>
              <td className="px-4 py-2.5">
                <Link to={`/users/${student.id}`} className="font-medium text-fg hover:text-primary">
                  {displayName(student)}
                </Link>
              </td>
              {student.cells.map((cell) => {
                const meta = CELL_META[cell.status];
                const when = cell.solved_at ? ` · ${formatDateTime(cell.solved_at)}` : "";
                const tries = cell.attempts_count ? ` · ${t("попыток: {0}", [cell.attempts_count])}` : "";
                return (
                  <td key={cell.task_id} className="px-2 py-2.5 text-center">
                    <span className={cx("inline-flex h-7 w-7 items-center justify-center rounded-full text-sm font-bold", meta.className)} title={`${meta.label}${when}${tries}`} aria-label={meta.label}>
                      {meta.symbol}
                    </span>
                  </td>
                );
              })}
              <td className="whitespace-nowrap px-4 py-2.5 text-right tabular-nums text-fg">
                {student.solved_count} / {progress.tasks.length}
                {student.late_count > 0 && <span className="ml-1 text-xs text-warning">({t("после срока: {0}", [student.late_count])})</span>}
              </td>
            </tr>
          ))}
        </tbody>
      </table>
      <div className="flex flex-wrap gap-4 border-t border-border px-4 py-3 text-xs text-muted">
        {(Object.keys(CELL_META) as HomeworkCellStatus[]).map((key) => (
          <span key={key} className="flex items-center gap-1.5">
            <span className={cx("inline-flex h-5 w-5 items-center justify-center rounded-full font-bold", CELL_META[key].className)}>{CELL_META[key].symbol}</span>
            {CELL_META[key].label}
          </span>
        ))}
      </div>
    </Card>
  );
}

export function HomeworkPage() {
  const homeworkId = Number(useParams().homeworkId);
  const navigate = useNavigate();
  const { user } = useAuth();
  const { data, error, loading } = useAsync(() => api.homeworks.get(homeworkId), [homeworkId, user?.id]);
  const progress = useAsync(async () => (data?.can_edit ? api.homeworks.progress(homeworkId) : null), [data?.can_edit, homeworkId]);
  const [actionError, setActionError] = useState<string | null>(null);
  useDocumentTitle(data?.title);
  if (loading) return <Loading />;
  if (error || !data) return <ErrorMessage>{error ?? t("Задание не найдено")}</ErrorMessage>;
  const next = data.tasks.find((task) => !task.solved);
  const remove = async () => {
    if (!window.confirm(t("Удалить домашнее задание? Решения учеников останутся."))) return;
    try {
      await api.homeworks.remove(homeworkId);
      navigate(`/classes/${data.class_id}`);
    } catch (err) {
      setActionError(errorText(err));
    }
  };
  return (
    <>
      <PageHeader
        title={data.title}
        subtitle={
          <span className="flex flex-wrap items-center gap-2">
            {data.class_title} · {t("срок сдачи {0}", [formatDateTime(data.due_at)])}
            <DueBadge homework={data} />
          </span>
        }
        breadcrumbs={[
          { label: t("Классы"), to: "/classes" },
          { label: data.class_title, to: `/classes/${data.class_id}` },
          { label: data.title },
        ]}
        actions={
          data.can_edit ? (
            <>
              <Button variant="ghost" onClick={remove}>
                {t("Удалить")}
              </Button>
              <ButtonLink to={`/homeworks/${data.id}/edit`} variant="secondary">
                {t("Изменить")}
              </ButtonLink>
            </>
          ) : (
            next && <ButtonLink to={`/tasks/${next.id}`}>{data.solved_count ? t("Продолжить") : t("Начать")} →</ButtonLink>
          )
        }
      />
      {actionError && <ErrorMessage>{actionError}</ErrorMessage>}
      {data.description && <p className="mb-6 max-w-3xl whitespace-pre-line text-fg">{data.description}</p>}
      <div className="space-y-8">
        {data.can_edit ? (
          <section className="space-y-3">
            <h2 className="font-semibold text-fg">{t("Прогресс учеников")}</h2>
            {progress.loading && <Loading />}
            {progress.error && <ErrorMessage>{progress.error}</ErrorMessage>}
            {progress.data && <ProgressTable progress={progress.data} />}
          </section>
        ) : (
          data.tasks_count > 0 && (
            <Card className="space-y-2 p-5">
              <div className="flex justify-between text-sm">
                <span className="font-medium text-fg">{t("Ваш прогресс")}</span>
                <span className="text-muted">
                  {data.solved_count} / {data.tasks_count}
                </span>
              </div>
              <ProgressBar value={data.solved_count} max={data.tasks_count} />
            </Card>
          )
        )}
        <section className="space-y-3">
          <h2 className="font-semibold text-fg">{t("Задачи")}</h2>
          {data.tasks.length === 0 ? (
            <EmptyState title={t("В задании пока нет задач")} />
          ) : (
            <Card className="divide-y divide-border overflow-hidden">
              {data.tasks.map((task) => (
                <TaskRow key={task.id} task={task} to={`/tasks/${task.id}`} />
              ))}
            </Card>
          )}
        </section>
      </div>
    </>
  );
}

/** Срок по умолчанию — через неделю в 20:00 по местному времени. */
function defaultDue(): string {
  const date = new Date(Date.now() + 7 * DAY_MS);
  date.setHours(20, 0, 0, 0);
  return toLocalInput(date.toISOString());
}

/** Добавить в задание все задачи одной из своих подборок. */
function CollectionImport({ onAdd }: { onAdd: (tasks: Task[]) => void }) {
  const { data } = useAsync(() => api.collections.list({ mine: true }), []);
  const [busy, setBusy] = useState(false);
  if (!data || data.length === 0) return null;
  const pick = async (id: number) => {
    setBusy(true);
    try {
      onAdd((await api.collections.get(id)).tasks);
    } finally {
      setBusy(false);
    }
  };
  return (
    <Select label={t("Добавить задачи из подборки")} value="" disabled={busy} onChange={(e) => e.target.value && pick(Number(e.target.value))}>
      <option value="">{t("Выберите подборку…")}</option>
      {data.map((collection: Collection) => (
        <option key={collection.id} value={collection.id}>
          {collection.title} ({collection.tasks_count})
        </option>
      ))}
    </Select>
  );
}

export function HomeworkEditor() {
  const params = useParams();
  const homeworkId = params.homeworkId ? Number(params.homeworkId) : null;
  const [classId, setClassId] = useState<number | null>(params.classId ? Number(params.classId) : null);
  const [classTitle, setClassTitle] = useState("");
  const navigate = useNavigate();
  useDocumentTitle(homeworkId ? t("Изменить задание") : t("Новое домашнее задание"));
  const [title, setTitle] = useState("");
  const [description, setDescription] = useState("");
  const [due, setDue] = useState(defaultDue);
  const [tasks, setTasks] = useState<Task[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const { loading, error: loadError } = useAsync(async () => {
    if (homeworkId) {
      const homework = await api.homeworks.get(homeworkId);
      setTitle(homework.title);
      setDescription(homework.description);
      setDue(toLocalInput(homework.due_at));
      setTasks(homework.tasks);
      setClassId(homework.class_id);
      setClassTitle(homework.class_title);
    } else if (classId) {
      setClassTitle((await api.classes.get(classId)).title);
    }
    return true;
  }, [homeworkId]);

  const addTasks = (added: Task[]) => {
    const have = new Set(tasks.map((task) => task.id));
    setTasks([...tasks, ...added.filter((task) => !have.has(task.id))]);
  };
  const move = (index: number, delta: number) => {
    const next = [...tasks];
    const [item] = next.splice(index, 1);
    next.splice(index + delta, 0, item);
    setTasks(next);
  };

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    if (tasks.length === 0) {
      setError(t("Добавьте хотя бы одну задачу"));
      return;
    }
    setSaving(true);
    setError(null);
    const payload = { title, description, due_at: fromLocalInput(due), task_ids: tasks.map((task) => task.id) };
    try {
      const saved = homeworkId ? await api.homeworks.update(homeworkId, payload) : await api.classes.addHomework(classId!, payload);
      navigate(`/homeworks/${saved.id}`);
    } catch (err) {
      setError(errorText(err));
    } finally {
      setSaving(false);
    }
  };

  if (loading) return <Loading />;
  if (loadError) return <ErrorMessage>{loadError}</ErrorMessage>;
  const heading = homeworkId ? t("Изменить задание") : t("Новое домашнее задание");
  return (
    <form onSubmit={submit} className="mx-auto max-w-5xl space-y-6">
      <PageHeader
        title={heading}
        subtitle={classTitle}
        breadcrumbs={[{ label: t("Классы"), to: "/classes" }, { label: classTitle, to: classId ? `/classes/${classId}` : undefined }, { label: heading }]}
      />
      {error && <ErrorMessage>{error}</ErrorMessage>}
      <Card className="space-y-4 p-6">
        <Input label={t("Название")} value={title} onChange={(e) => setTitle(e.target.value)} required maxLength={150} placeholder={t("Равномерное движение")} />
        <Textarea label={t("Комментарий для учеников")} value={description} onChange={(e) => setDescription(e.target.value)} rows={3} maxLength={2000} />
        <Input label={t("Срок сдачи")} type="datetime-local" value={due} onChange={(e) => setDue(e.target.value)} required className="sm:w-72" />
      </Card>
      <Card className="space-y-4 p-6">
        <h2 className="font-semibold text-fg">
          {t("Задачи")} <span className="text-sm font-normal text-muted">{tasks.length}</span>
        </h2>
        <div className="grid gap-4 md:grid-cols-2">
          <TaskSearch exclude={new Set(tasks.map((task) => task.id))} onAdd={(task) => addTasks([task])} />
          <CollectionImport onAdd={addTasks} />
        </div>
        {tasks.length === 0 ? (
          <p className="text-sm text-muted">{t("Найдите задачи по названию или добавьте целую подборку.")}</p>
        ) : (
          <ol className="divide-y divide-border rounded-xl border border-border">
            {tasks.map((task, index) => (
              <li key={task.id} className="flex items-center gap-3 px-4 py-2.5">
                <span className="w-6 text-right text-sm text-muted">{index + 1}.</span>
                <span className="min-w-0 flex-1">
                  <span className="block truncate font-medium text-fg">{task.title}</span>
                  <span className="block truncate text-xs text-muted">{task.theme_title}</span>
                </span>
                <Difficulty value={task.difficulty} />
                <Button variant="ghost" size="sm" disabled={index === 0} onClick={() => move(index, -1)} aria-label={t("Выше")}>
                  ↑
                </Button>
                <Button variant="ghost" size="sm" disabled={index === tasks.length - 1} onClick={() => move(index, 1)} aria-label={t("Ниже")}>
                  ↓
                </Button>
                <Button variant="ghost" size="sm" onClick={() => setTasks(tasks.filter((item) => item.id !== task.id))} aria-label={t("Удалить")}>
                  ✕
                </Button>
              </li>
            ))}
          </ol>
        )}
      </Card>
      <div className="flex flex-wrap justify-end gap-2">
        <ButtonLink to={homeworkId ? `/homeworks/${homeworkId}` : `/classes/${classId}`} variant="ghost">
          {t("Отмена")}
        </ButtonLink>
        <Button type="submit" loading={saving}>
          {homeworkId ? t("Сохранить") : t("Выдать классу")}
        </Button>
      </div>
    </form>
  );
}
