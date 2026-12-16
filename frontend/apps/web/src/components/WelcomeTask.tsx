import { useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { Button, ButtonLink, HOW_IT_WORKS_PATH, api, t } from "@kps/shared";
import type { WelcomeTaskState } from "../pages/Welcome";

/** Состояние страницы задачи, если ученик пришёл со знакомства с платформой. */
export function welcomeState(state: unknown): WelcomeTaskState | null {
  const value = state as Partial<WelcomeTaskState> | null;
  return value?.welcome && typeof value.next === "string" ? (value as WelcomeTaskState) : null;
}

/** Подсказка над первой задачей: что делать и как взять другую, если эта не нравится. */
export function WelcomeHint({ taskId, state }: { taskId: number; state: WelcomeTaskState }) {
  const navigate = useNavigate();
  const [busy, setBusy] = useState(false);
  const [none, setNone] = useState(false);
  const another = async () => {
    setBusy(true);
    const task = await api.users.starterTask(taskId).catch(() => null);
    setBusy(false);
    if (task) navigate(`/tasks/${task.id}`, { replace: true, state });
    else setNone(true);
  };
  return (
    <div className="flex flex-wrap items-center gap-3 rounded-xl border border-primary/30 bg-primary-soft px-4 py-3 text-sm text-fg" role="note">
      <span className="text-xl" aria-hidden>
        👋
      </span>
      <p className="min-w-0 flex-1">
        {t("Ваша первая задача — лёгкая. Введите ответ ниже и отправьте на проверку.")}
      </p>
      {none ? (
        <span className="text-xs text-muted">{t("Других лёгких задач пока нет")}</span>
      ) : (
        <Button variant="secondary" size="sm" onClick={another} loading={busy}>
          {t("Другая задача")}
        </Button>
      )}
    </div>
  );
}

/** Поздравление с первой решённой задачей. */
export function FirstSolved({ taskId, state }: { taskId: number; state: WelcomeTaskState }) {
  const navigate = useNavigate();
  const [busy, setBusy] = useState(false);
  const more = async () => {
    setBusy(true);
    const task = await api.users.starterTask(taskId).catch(() => null);
    setBusy(false);
    navigate(task ? `/tasks/${task.id}` : "/catalog");
  };
  const toClass = state.next.startsWith("/classes/");
  return (
    <div className="rounded-2xl border border-success/30 bg-success-soft p-5 text-center" role="status">
      <p className="text-4xl" aria-hidden>
        🎉
      </p>
      <p className="mt-2 text-lg font-bold text-fg">{t("Поздравляем! Первая задача решена")}</p>
      <p className="mt-1 text-sm text-muted">{t("Отличное начало! Следующие задачи будут чуть сложнее.")}</p>
      <div className="mt-4 flex flex-wrap justify-center gap-2">
        <Button onClick={more} loading={busy}>
          {t("Ещё задача")}
        </Button>
        <ButtonLink to={state.next} variant="secondary">
          {toClass ? t("Перейти в класс") : t("В личный кабинет")}
        </ButtonLink>
      </div>
      <p className="mt-3 text-sm">
        <Link to={HOW_IT_WORKS_PATH} className="text-primary hover:underline">
          {t("Как устроены подсказки, классы, олимпиады и рейтинг")} →
        </Link>
      </p>
    </div>
  );
}
