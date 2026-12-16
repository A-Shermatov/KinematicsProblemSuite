import { APP_NAME, Button, t, useConnection } from "@kps/shared";
import { useInstallPrompt } from "../pwa/install";

/**
 * Полоса под шапкой: «нет связи» (видны только сохранённые страницы) и предложение поставить сайт на телефон.
 */
export function ConnectionBanner() {
  const { online, stale } = useConnection();
  if (online && !stale) return null;
  return (
    <div role="status" aria-live="polite" className="border-b border-border bg-warning-soft px-4 py-2.5 text-center text-sm text-warning print:hidden">
      {online
        ? t("Сервер сейчас недоступен или связь плохая. Показываем то, что сохранено на телефоне.")
        : t("Нет связи с интернетом. Открытые раньше задачи можно читать, а ответ получится отправить, когда связь вернётся.")}
    </div>
  );
}

export function InstallBanner() {
  const { canInstall, install, dismiss } = useInstallPrompt();
  if (!canInstall) return null;
  return (
    <div className="flex flex-wrap items-center justify-center gap-x-3 gap-y-2 border-b border-border bg-primary-soft px-4 py-2.5 text-sm text-fg print:hidden">
      <span>{t("Поставьте {0} на телефон: задачи откроются одним нажатием, даже без интернета.", [APP_NAME])}</span>
      <span className="flex gap-2">
        <Button size="sm" onClick={() => void install()}>
          {t("Установить")}
        </Button>
        <Button size="sm" variant="ghost" onClick={dismiss}>
          {t("Не сейчас")}
        </Button>
      </span>
    </div>
  );
}
