import { useEffect } from "react";
import { useLocation } from "react-router-dom";
import { ButtonLink, Card, HOW_IT_WORKS, Markdown, PageHeader, getLang, t, useAuth, useDocumentTitle } from "@kps/shared";

/** «Как это работает»: ответ с единицами, подсказки, разбор, классы, олимпиады и рейтинг. Тексты — в @kps/shared. */
export function HowItWorks() {
  const page = HOW_IT_WORKS[getLang()];
  const { user } = useAuth();
  const { hash } = useLocation();
  useDocumentTitle(page.title);

  // Ссылка вида /how-it-works#answer ведёт сразу к разделу.
  useEffect(() => {
    if (hash) document.getElementById(decodeURIComponent(hash.slice(1)))?.scrollIntoView({ block: "start" });
  }, [hash]);

  return (
    <div className="mx-auto max-w-3xl space-y-6">
      <PageHeader title={page.title} subtitle={page.intro} />
      <nav aria-label={page.title} className="flex flex-wrap gap-2">
        {page.sections.map((section) => (
          <a
            key={section.id}
            href={`#${section.id}`}
            className="rounded-full border border-border bg-surface px-3 py-1.5 text-sm text-muted hover:border-primary/50 hover:text-fg"
          >
            <span aria-hidden>{section.icon}</span> {section.title}
          </a>
        ))}
      </nav>
      {page.sections.map((section) => (
        <section key={section.id} id={section.id} className="scroll-mt-24">
          <Card className="p-6 sm:p-8">
            <h2 className="mb-3 flex items-center gap-2 text-xl font-bold text-fg">
              <span aria-hidden>{section.icon}</span>
              {section.title}
            </h2>
            <Markdown source={section.body} className="text-[15px] text-fg" />
          </Card>
        </section>
      ))}
      <div className="flex flex-wrap justify-center gap-3 pt-2">
        <ButtonLink to="/catalog">{t("Начать решать")}</ButtonLink>
        {!user && (
          <ButtonLink to="/register" variant="secondary">
            {t("Создать аккаунт")}
          </ButtonLink>
        )}
      </div>
    </div>
  );
}
