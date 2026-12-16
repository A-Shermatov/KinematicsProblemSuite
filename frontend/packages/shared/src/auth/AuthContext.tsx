import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from "react";
import { ApiError, api, tokenStore, type User } from "../api";
import { setSessionExpiredHandler } from "../api/client";
import { t } from "../i18n";
import { clearUserDataCache } from "../lib/offlineCache";

interface AuthState {
  user: User | null;
  loading: boolean;
  login: (username: string, password: string) => Promise<User>;
  logout: () => Promise<void>;
  setUser: (user: User) => void;
}

const AuthContext = createContext<AuthState | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    setSessionExpiredHandler(() => {
      void clearUserDataCache();
      setUser(null);
    });
    if (!tokenStore.access) {
      setLoading(false);
      return () => setSessionExpiredHandler(null);
    }
    api.users
      .me()
      .then(setUser)
      // Без связи не разлогиниваем: токены нужны, когда интернет вернётся.
      .catch((error: unknown) => {
        if (error instanceof ApiError && (error.status === 401 || error.status === 403)) tokenStore.clear();
      })
      .finally(() => setLoading(false));
    return () => setSessionExpiredHandler(null);
  }, []);

  const login = useCallback(async (username: string, password: string) => {
    const tokens = await api.auth.login(username, password);
    // Сохранённое для прошлого пользователя этого телефона новому не показываем.
    await clearUserDataCache();
    tokenStore.set(tokens.access_token, tokens.refresh_token);
    setUser(tokens.user);
    return tokens.user;
  }, []);

  const logout = useCallback(async () => {
    const refresh = tokenStore.refresh;
    tokenStore.clear();
    setUser(null);
    await clearUserDataCache();
    if (refresh) await api.auth.logout(refresh).catch(() => undefined);
  }, []);

  const value = useMemo(() => ({ user, loading, login, logout, setUser }), [user, loading, login, logout]);
  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthState {
  const context = useContext(AuthContext);
  if (!context) throw new Error("useAuth must be used inside <AuthProvider>");
  return context;
}

export function displayName(user: Pick<User, "first_name" | "last_name" | "username">): string {
  const full = `${user.first_name} ${user.last_name}`.trim();
  return full || user.username;
}

export const roleLabel: Record<User["role"], string> = {
  student: t("Ученик"),
  teacher: t("Учитель"),
  admin: t("Администратор"),
};
