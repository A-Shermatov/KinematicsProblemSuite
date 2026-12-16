import { BrowserRouter, Route, Routes } from "react-router-dom";
import { APP_NAME, AuthProvider, SettingsProvider, ButtonLink, EmptyState, ThemeProvider, setDocumentTitleSuffix, t } from "@kps/shared";
import { Layout, RequireAuth } from "./components/Layout";
import { Attempts } from "./pages/Attempts";
import { Login, Register } from "./pages/Auth";
import { Catalog, SourceTasksPage, SourcesPage, ThemeTasks } from "./pages/Catalog";
import { Dashboard } from "./pages/Dashboard";
import { Home } from "./pages/Home";
import { Leaderboard } from "./pages/Leaderboard";
import { ManageOlympiads, OlympiadEditor, OlympiadJury } from "./pages/manage/ManageOlympiads";
import { ManageTasks, TaskEditorPage } from "./pages/manage/ManageTasks";
import { OlympiadArchive } from "./pages/OlympiadArchive";
import { DiplomaPage, OlympiadEditorialPage, OlympiadMySubmissions, OlympiadPage, OlympiadProblem, OlympiadProblems, OlympiadStandingsTab, Olympiads } from "./pages/Olympiads";
import { Profile, UserPage } from "./pages/Profile";
import { TaskPage } from "./pages/TaskPage";
import { TeacherPage, TeacherSettings, Teachers } from "./pages/Teachers";
import { ImportTasks } from "./pages/manage/ImportTasks";
import { CollectionEditor, ManageCollections } from "./pages/manage/ManageCollections";
import { CollectionPage, CollectionsPage, PracticePage } from "./pages/Collections";
import { ClassPage, ClassesPage, HomeworkEditor, HomeworkPage } from "./pages/Classes";
import { Welcome } from "./pages/Welcome";
import { HowItWorks } from "./pages/HowItWorks";

setDocumentTitleSuffix(APP_NAME);

function NotFound() {
  return (
    <EmptyState icon="🔭" title={t("Страница не найдена")}>
      <ButtonLink to="/" variant="secondary" size="sm" className="mt-3">
        {t("На главную")}
      </ButtonLink>
    </EmptyState>
  );
}

export function AppRoutes() {
  return (
    <Routes>
      <Route element={<Layout />}>
        <Route index element={<Home />} />
        <Route path="login" element={<Login />} />
        <Route path="register" element={<Register />} />
        <Route path="welcome" element={<RequireAuth><Welcome /></RequireAuth>} />
        <Route path="how-it-works" element={<HowItWorks />} />
        <Route path="catalog" element={<Catalog />} />
        <Route path="collections" element={<CollectionsPage />} />
        <Route path="collections/:collectionId" element={<CollectionPage />} />
        <Route path="practice" element={<RequireAuth><PracticePage /></RequireAuth>} />
        <Route path="practice/:progress" element={<RequireAuth><PracticePage /></RequireAuth>} />
        <Route path="classes" element={<RequireAuth><ClassesPage /></RequireAuth>} />
        <Route path="classes/join/:code" element={<RequireAuth><ClassesPage /></RequireAuth>} />
        <Route path="classes/:classId" element={<RequireAuth><ClassPage /></RequireAuth>} />
        <Route path="classes/:classId/homeworks/new" element={<RequireAuth roles={["teacher", "admin"]}><HomeworkEditor /></RequireAuth>} />
        <Route path="homeworks/:homeworkId" element={<RequireAuth><HomeworkPage /></RequireAuth>} />
        <Route path="homeworks/:homeworkId/edit" element={<RequireAuth roles={["teacher", "admin"]}><HomeworkEditor /></RequireAuth>} />
        <Route path="themes/:themeId" element={<ThemeTasks />} />
        <Route path="sources" element={<SourcesPage />} />
        <Route path="sources/:sourceId" element={<SourceTasksPage />} />
        <Route path="tasks/:taskId" element={<TaskPage />} />
        <Route path="leaderboard" element={<Leaderboard />} />
        <Route path="olympiads" element={<Olympiads />} />
        <Route path="olympiads/problems" element={<OlympiadArchive />} />
        <Route path="olympiads/:olympiadId" element={<OlympiadPage />}>
          <Route index element={<OlympiadProblems />} />
          <Route path="problems/:label" element={<OlympiadProblem />} />
          <Route path="standings" element={<OlympiadStandingsTab />} />
          <Route path="editorial" element={<OlympiadEditorialPage />} />
          <Route path="submissions" element={<RequireAuth><OlympiadMySubmissions /></RequireAuth>} />
          <Route path="jury" element={<RequireAuth roles={["teacher", "admin"]}><OlympiadJury embedded /></RequireAuth>} />
        </Route>
        <Route path="olympiads/:olympiadId/diploma" element={<RequireAuth><DiplomaPage /></RequireAuth>} />
        <Route path="manage/olympiads" element={<RequireAuth roles={["teacher"]}><ManageOlympiads /></RequireAuth>} />
        <Route path="manage/olympiads/new" element={<RequireAuth roles={["teacher"]}><OlympiadEditor /></RequireAuth>} />
        <Route path="manage/olympiads/:olympiadId" element={<RequireAuth roles={["teacher", "admin"]}><OlympiadEditor /></RequireAuth>} />
        <Route path="manage/olympiads/:olympiadId/jury" element={<RequireAuth roles={["teacher", "admin"]}><OlympiadJury /></RequireAuth>} />
        <Route path="teachers" element={<Teachers />} />
        <Route path="teachers/:teacherId" element={<TeacherPage />} />
        <Route path="profile/teacher" element={<RequireAuth roles={["teacher"]}><TeacherSettings /></RequireAuth>} />
        <Route path="dashboard" element={<RequireAuth><Dashboard /></RequireAuth>} />
        <Route path="profile" element={<RequireAuth><Profile /></RequireAuth>} />
        <Route path="attempts" element={<RequireAuth><Attempts /></RequireAuth>} />
        <Route path="users/:userId" element={<RequireAuth><UserPage /></RequireAuth>} />
        <Route path="manage/tasks" element={<RequireAuth roles={["teacher", "admin"]}><ManageTasks /></RequireAuth>} />
        <Route path="manage/tasks/new" element={<RequireAuth roles={["teacher", "admin"]}><TaskEditorPage /></RequireAuth>} />
        <Route path="manage/tasks/import" element={<RequireAuth roles={["teacher", "admin"]}><ImportTasks /></RequireAuth>} />
        <Route path="manage/collections" element={<RequireAuth roles={["teacher", "admin"]}><ManageCollections /></RequireAuth>} />
        <Route path="manage/collections/new" element={<RequireAuth roles={["teacher", "admin"]}><CollectionEditor /></RequireAuth>} />
        <Route path="manage/collections/:collectionId/edit" element={<RequireAuth roles={["teacher", "admin"]}><CollectionEditor /></RequireAuth>} />
        <Route path="manage/tasks/:taskId/edit" element={<RequireAuth roles={["teacher", "admin"]}><TaskEditorPage /></RequireAuth>} />
        <Route path="*" element={<NotFound />} />
      </Route>
    </Routes>
  );
}

export function App() {
  return (
    <ThemeProvider>
      <BrowserRouter>
        <AuthProvider>
          <SettingsProvider>
          <AppRoutes />
          </SettingsProvider>
        </AuthProvider>
      </BrowserRouter>
    </ThemeProvider>
  );
}
