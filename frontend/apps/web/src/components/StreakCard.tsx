import { Link } from "react-router-dom";
import { Card, buttonClass, cx, daysCount, intlLocale, streakDayLabel, streakMessage, t, type Streak } from "@kps/shared";

const weekday = new Intl.DateTimeFormat(intlLocale(), { weekday: "short", timeZone: "UTC" });
const fullDate = new Intl.DateTimeFormat(intlLocale(), { day: "numeric", month: "long", timeZone: "UTC" });

const DAY_STYLE: Record<Streak["week"][number]["status"], { icon: string; className: string }> = {
  solved: { icon: "🔥", className: "bg-orange-100 dark:bg-orange-950" },
  frozen: { icon: "❄️", className: "bg-sky-100 dark:bg-sky-950" },
  missed: { icon: "", className: "bg-surface-2" },
  today: { icon: "", className: "border-2 border-dashed border-orange-400 bg-surface" },
};

/** Серия дней подряд с решённой задачей, заморозки и последние 7 дней. */
export function StreakCard({ streak }: { streak: Streak }) {
  return (
    <Card className={cx("space-y-4 p-6", streak.at_risk && "border-orange-400/60")}>
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div className="flex items-center gap-3">
          <span className={cx("text-4xl", streak.current === 0 && "opacity-40 grayscale")} aria-hidden>
            🔥
          </span>
          <div>
            <h2 className="text-xl font-bold text-fg">
              {streak.current > 0 ? t("{0} подряд", [daysCount(streak.current)]) : t("Серии пока нет")}
            </h2>
            <p className="text-sm text-muted">{streakMessage(streak)}</p>
          </div>
        </div>
        {!streak.solved_today && (
          <Link to="/catalog" className={buttonClass(streak.at_risk ? "primary" : "secondary", "sm")}>
            {t("Решать задачи")}
          </Link>
        )}
      </div>
      <ol className="grid grid-cols-7 gap-2">
        {streak.week.map(({ day, status }) => {
          const date = new Date(`${day}T00:00:00Z`);
          return (
            <li key={day} className="flex flex-col items-center gap-1" title={`${fullDate.format(date)}: ${streakDayLabel[status]}`}>
              <span className={cx("flex h-10 w-10 items-center justify-center rounded-full text-lg", DAY_STYLE[status].className)}>
                {DAY_STYLE[status].icon}
              </span>
              <span className="text-xs text-muted">{weekday.format(date)}</span>
              <span className="sr-only">{streakDayLabel[status]}</span>
            </li>
          );
        })}
      </ol>
      <div className="flex flex-wrap gap-x-6 gap-y-1 text-sm">
        <span className="text-fg">
          ❄️ {t("Заморозки: {0} из {1}", [streak.freezes, streak.max_freezes])}
        </span>
        {streak.next_freeze_in !== null && streak.current > 0 && (
          <span className="text-muted">{t("Новая заморозка через {0}", [daysCount(streak.next_freeze_in)])}</span>
        )}
        {streak.best > 0 && <span className="text-muted">{t("Лучшая серия: {0}", [daysCount(streak.best)])}</span>}
      </div>
      <p className="text-xs text-muted">
        {t("Заморозка спасает серию, если вы пропустили день. Новая даётся за каждые 7 дней серии, всего не больше двух.")}
      </p>
    </Card>
  );
}
