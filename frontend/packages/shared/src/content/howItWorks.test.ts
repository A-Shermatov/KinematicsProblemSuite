import { describe, expect, it } from "vitest";
import dartFile from "../../../../../mobile/lib/help_content.dart?raw";
import { HOW_IT_WORKS, helpToDart } from "./howItWorks";

const pages = Object.entries(HOW_IT_WORKS);

describe("страница «Как это работает»", () => {
  it("на всех языках одни и те же разделы в одном порядке", () => {
    const ids = HOW_IT_WORKS.ru.sections.map((s) => s.id);
    expect(new Set(ids).size).toBe(ids.length);
    for (const [, page] of pages) expect(page.sections.map((s) => s.id)).toEqual(ids);
  });

  it("тексты заполнены и не используют разметку, которую не понимает приложение", () => {
    for (const [lang, page] of pages) {
      expect(page.title, lang).not.toBe("");
      expect(page.intro, lang).not.toBe("");
      for (const section of page.sections) {
        const where = `${lang}/${section.id}`;
        expect(section.title, where).not.toBe("");
        expect(section.body.trim(), where).not.toBe("");
        expect(section.body, where).not.toMatch(/\$/); // формулы
        expect(section.body, where).not.toMatch(/\]\(/); // ссылки
        expect(section.body, where).not.toMatch(/^\s*\|/m); // таблицы
      }
    }
  });

  it("числа в примерах ответов одинаковые на всех языках", () => {
    const examples = (lang: keyof typeof HOW_IT_WORKS) =>
      [...HOW_IT_WORKS[lang].sections[0].body.matchAll(/`([^`]+)`/g)].map((m) => m[1].match(/^[\d,.]+/)?.[0]).filter(Boolean);
    expect(examples("en")).toEqual(examples("ru"));
    expect(examples("tg")).toEqual(examples("ru"));
  });

  it("mobile/lib/help_content.dart сгенерирован из этих текстов (cd frontend && node scripts/gen-help-dart.mjs)", () => {
    expect(dartFile).toBe(helpToDart());
  });

  it("в Dart-строках экранированы кавычки, обратные слэши и $", () => {
    const dart = helpToDart({ ru: { title: 'a"b\\c$d', intro: "x", sections: [] }, en: HOW_IT_WORKS.en, tg: HOW_IT_WORKS.tg });
    expect(dart).toContain('"a\\"b\\\\c\\$d"');
  });
});
