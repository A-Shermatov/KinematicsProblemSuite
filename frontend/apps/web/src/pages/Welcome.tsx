import { useEffect, useRef, useState, type FormEvent, type ReactNode } from "react";
import { Navigate, useLocation, useNavigate } from "react-router-dom";
import {
  APP_NAME,
  Button,
  Card,
  ErrorMessage,
  Input,
  Loading,
  ONBOARDING_GOALS,
  ONBOARDING_GRADES,
  api,
  cx,
  errorText,
  gradeFromTitle,
  joinCodeFrom,
  onboardingNext,
  taskIdFrom,
  useAsync,
  useAuth,
  useDocumentTitle,
  type Goal,
  type SchoolClass,
  t,
} from "@kps/shared";

/** Что передаём странице задачи, чтобы она показала подсказку новичку и поздравление. */
export interface WelcomeTaskState {
  welcome: true;
  next: string;
}

const GOAL_META: Record<Goal, { icon: string; title: string; text: string }> = {
  olympiad: { icon: "🏆", title: t("Олимпиады"), text: t("Готовиться к олимпиадам и решать задачи посложнее") },
  exam: { icon: "🎯", title: t("Экзамены"), text: t("Готовиться к экзаменам и тестам") },
  school: { icon: "📚", title: t("Школьная программа"), text: t("Разобраться в темах из учебника") },
};

function Choice({ selected, onClick, children, className }: { selected: boolean; onClick: () => void; children: ReactNode; className?: string }) {
  return (
    <button
      type="button"
      onClick={onClick}
      aria-pressed={selected}
      className={cx(
        "rounded-xl border-2 text-left transition-colors focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-[var(--ring)]",
        selected ? "border-primary bg-primary-soft text-primary" : "border-border bg-surface text-fg hover:border-primary/50",
        className,
      )}
    >
      {children}
    </button>
  );
}

/** Поле «Есть код класса от учителя?» — на случай, если ученик пришёл не по ссылке. */
function JoinByCode({ onJoined }: { onJoined: (joined: SchoolClass) => void }) {
  const [open, setOpen] = useState(false);
  const [code, setCode] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  if (!open) {
    return (
      <button type="button" className="text-sm text-primary hover:underline" onClick={() => setOpen(true)}>
        {t("Есть код класса от учителя?")}
      </button>
    );
  }
  const submit = async (event: FormEvent) => {
    event.preventDefault();
    if (!code.trim()) return;
    setBusy(true);
    setError(null);
    try {
      onJoined(await api.classes.join(code));
    } catch (err) {
      setError(errorText(err));
    } finally {
      setBusy(false);
    }
  };
  return (
    <form onSubmit={submit} className="flex flex-col gap-2 sm:flex-row sm:items-start">
      <div className="flex-1">
        <Input
          value={code}
          onChange={(e) => setCode(e.target.value)}
          placeholder="ABCD2345"
          aria-label={t("Код класса")}
          className="font-mono uppercase tracking-widest"
          error={error}
          autoFocus
          maxLength={32}
        />
      </div>
      <Button type="submit" variant="secondary" loading={busy} disabled={!code.trim()}>
        {t("Вступить")}
      </Button>
    </form>
  );
}

/** Знакомство с платформой: 3 шага (класс, предметы, цель), потом — одна лёгкая задача. */
export function Welcome() {
  useDocumentTitle(t("Добро пожаловать"));
  const { user, setUser } = useAuth();
  const navigate = useNavigate();
  const from = (useLocation().state as { from?: string } | null)?.from;
  const joinCode = joinCodeFrom(from);

  const subjects = useAsync(() => api.subjects.list(), []);
  const [step, setStep] = useState(0);
  const [grade, setGrade] = useState<number | null>(user?.grade ?? null);
  const [subjectIds, setSubjectIds] = useState<number[]>(user?.subject_ids ?? []);
  const [goal, setGoal] = useState<Goal | null>(user?.goal ?? null);
  const [joined, setJoined] = useState<SchoolClass | null>(null);
  const [joinError, setJoinError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const joinStarted = useRef(false);

  const onJoined = (klass: SchoolClass) => {
    setJoined(klass);
    // Класс учителя обычно называется «9 «Б»» — подставим номер, если ученик ещё не выбрал сам.
    setGrade((current) => current ?? gradeFromTitle(klass.title));
  };

  // Пришёл по ссылке-приглашению — сразу вступаем в класс, ради этого ученик и открыл ссылку.
  useEffect(() => {
    if (!joinCode || joinStarted.current || user?.role !== "student") return;
    joinStarted.current = true;
    api.classes.join(joinCode).then(onJoined, (err: unknown) => setJoinError(errorText(err)));
  }, [joinCode, user?.role]);

  // Если предмет на платформе один — выбирать нечего.
  useEffect(() => {
    if (subjects.data?.length === 1 && subjectIds.length === 0) setSubjectIds([subjects.data[0].id]);
  }, [subjects.data]);

  if (!user) return null;
  if (user.role !== "student") return <Navigate to="/dashboard" replace />;

  const next = onboardingNext(from, joined?.id ?? null);

  const save = async () => {
    setSaving(true);
    setError(null);
    try {
      const updated = await api.users.saveOnboarding({ grade, subject_ids: subjectIds, goal });
      setUser(updated);
      return true;
    } catch (err) {
      setError(errorText(err));
      return false;
    } finally {
      setSaving(false);
    }
  };

  const finish = async () => {
    if (!(await save())) return;
    const state: WelcomeTaskState = { welcome: true, next };
    // Шёл по ссылке на задачу — она и будет первой.
    const wanted = taskIdFrom(from);
    if (wanted) return navigate(`/tasks/${wanted}`, { replace: true, state });
    const task = await api.users.starterTask().catch(() => null);
    navigate(task ? `/tasks/${task.id}` : next, { replace: true, state: task ? state : undefined });
  };

  const skip = async () => {
    if (await save()) navigate(next, { replace: true });
  };

  const toggleSubject = (id: number) =>
    setSubjectIds((current) => (current.includes(id) ? current.filter((x) => x !== id) : [...current, id]));

  const canContinue = step === 0 ? grade !== null : step === 1 ? subjectIds.length > 0 : goal !== null;
  const titles = [t("В каком вы классе?"), t("Какие предметы вам интересны?"), t("Какая у вас цель?")];

  return (
    <div className="mx-auto flex max-w-xl flex-col gap-6 py-6">
      <div className="space-y-2 text-center">
        <p className="text-sm font-medium text-primary">{t("Добро пожаловать в {0}, {1}!", [APP_NAME, user.first_name || user.username])}</p>
        <h1 className="text-2xl font-bold tracking-tight text-fg">{titles[step]}</h1>
        <p className="text-sm text-muted">{t("Шаг {0} из {1}", [step + 1, 3])}</p>
        <div className="mx-auto flex max-w-xs gap-1.5" aria-hidden>
          {[0, 1, 2].map((i) => (
            <span key={i} className={cx("h-1.5 flex-1 rounded-full", i <= step ? "bg-primary" : "bg-border")} />
          ))}
        </div>
      </div>

      {joined && (
        <div className="rounded-xl bg-success-soft px-4 py-3 text-sm text-success" role="status">
          {t("Вы вступили в класс «{0}» · {1}", [joined.title, joined.teacher_name])}
        </div>
      )}
      {joinError && <ErrorMessage>{t("Не удалось вступить в класс по ссылке: {0}", [joinError])}</ErrorMessage>}
      {error && <ErrorMessage>{error}</ErrorMessage>}

      <Card className="space-y-5 p-6 sm:p-8">
        {step === 0 && (
          <>
            <div className="grid grid-cols-5 gap-2">
              {ONBOARDING_GRADES.map((value) => (
                <Choice key={value} selected={grade === value} onClick={() => setGrade(value)} className="py-4 text-center text-xl font-bold">
                  {value}
                </Choice>
              ))}
            </div>
            <p className="text-xs text-muted">{t("Ответ поможет подбирать вам задачи.")}</p>
            {!joined && !joinCode && <JoinByCode onJoined={onJoined} />}
          </>
        )}

        {step === 1 &&
          (subjects.loading ? (
            <Loading />
          ) : subjects.error ? (
            <ErrorMessage>{subjects.error}</ErrorMessage>
          ) : (
            <div className="grid gap-2 sm:grid-cols-2">
              {(subjects.data ?? []).map((subject) => (
                <Choice key={subject.id} selected={subjectIds.includes(subject.id)} onClick={() => toggleSubject(subject.id)} className="flex items-center gap-3 px-4 py-3 font-medium">
                  <span className={cx("flex h-5 w-5 items-center justify-center rounded-md border text-xs", subjectIds.includes(subject.id) ? "border-primary bg-primary text-primary-fg" : "border-border")}>
                    {subjectIds.includes(subject.id) ? "✓" : ""}
                  </span>
                  {subject.title}
                </Choice>
              ))}
            </div>
          ))}

        {step === 2 && (
          <div className="space-y-2">
            {ONBOARDING_GOALS.map((value) => (
              <Choice key={value} selected={goal === value} onClick={() => setGoal(value)} className="flex w-full items-center gap-4 px-4 py-3">
                <span className="text-2xl" aria-hidden>
                  {GOAL_META[value].icon}
                </span>
                <span>
                  <span className="block font-semibold">{GOAL_META[value].title}</span>
                  <span className="block text-sm text-muted">{GOAL_META[value].text}</span>
                </span>
              </Choice>
            ))}
          </div>
        )}

        <div className="flex items-center justify-between gap-3 pt-2">
          {step > 0 ? (
            <Button variant="ghost" onClick={() => setStep(step - 1)} disabled={saving}>
              ← {t("Назад")}
            </Button>
          ) : (
            <span />
          )}
          {step < 2 ? (
            <Button size="lg" onClick={() => setStep(step + 1)} disabled={!canContinue}>
              {t("Дальше")} →
            </Button>
          ) : (
            <Button size="lg" onClick={finish} loading={saving} disabled={!canContinue}>
              {t("Решить первую задачу")}
            </Button>
          )}
        </div>
      </Card>

      <button type="button" onClick={skip} disabled={saving} className="mx-auto text-sm text-muted hover:text-fg hover:underline">
        {t("Пропустить знакомство")}
      </button>
    </div>
  );
}
