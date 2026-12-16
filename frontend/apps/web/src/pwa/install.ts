import { useSyncExternalStore } from "react";

/**
 * Предложение поставить сайт на телефон. Chrome на Android присылает событие beforeinstallprompt,
 * когда сайт можно установить; его нужно поймать сразу при загрузке, поэтому слушаем с main.tsx.
 */

interface BeforeInstallPromptEvent extends Event {
  prompt: () => Promise<void>;
  userChoice: Promise<{ outcome: "accepted" | "dismissed" }>;
}

const DISMISSED_KEY = "kps.installDismissedAt";
/** После «Не сейчас» снова предложим через две недели. */
const DISMISS_FOR_MS = 14 * 24 * 60 * 60 * 1000;

let deferred: BeforeInstallPromptEvent | null = null;
const listeners = new Set<() => void>();
const emit = () => listeners.forEach((listener) => listener());

function dismissedRecently(): boolean {
  try {
    const at = Number(localStorage.getItem(DISMISSED_KEY));
    return Number.isFinite(at) && at > 0 && Date.now() - at < DISMISS_FOR_MS;
  } catch {
    return false;
  }
}

export function listenForInstallPrompt(): void {
  if (typeof window === "undefined") return;
  window.addEventListener("beforeinstallprompt", (event) => {
    event.preventDefault(); // своё предложение покажем сами, в баннере
    deferred = event as BeforeInstallPromptEvent;
    emit();
  });
  window.addEventListener("appinstalled", () => {
    deferred = null;
    emit();
  });
}

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

const canInstallNow = () => deferred !== null && !dismissedRecently();

export function useInstallPrompt(): { canInstall: boolean; install: () => Promise<void>; dismiss: () => void } {
  const canInstall = useSyncExternalStore(subscribe, canInstallNow, () => false);
  return {
    canInstall,
    install: async () => {
      const event = deferred;
      if (!event) return;
      deferred = null; // событие можно использовать только один раз
      emit();
      await event.prompt();
      await event.userChoice.catch(() => undefined);
    },
    dismiss: () => {
      try {
        localStorage.setItem(DISMISSED_KEY, String(Date.now()));
      } catch {
        /* приватный режим */
      }
      emit();
    },
  };
}
