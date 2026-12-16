/**
 * Собирает сервис-воркер (src/pwa/sw.ts) после основной сборки сайта.
 *
 * В dist/sw.js подставляется список файлов оболочки (index.html, скрипты, стили, иконки, основные
 * шрифты формул) и версия — хеш их содержимого. Новая сборка → новая версия → телефоны обновят оболочку.
 */
import { createHash } from "node:crypto";
import { readFile, readdir } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { build, type Plugin, type ResolvedConfig } from "vite";
import { shouldPrecache } from "./src/pwa/rules";

const here = path.dirname(fileURLToPath(import.meta.url));

async function listFiles(dir: string, base = dir): Promise<string[]> {
  const entries = await readdir(dir, { withFileTypes: true });
  const nested = await Promise.all(
    entries.map((entry) => {
      const full = path.join(dir, entry.name);
      return entry.isDirectory() ? listFiles(full, base) : Promise.resolve([path.relative(base, full).split(path.sep).join("/")]);
    }),
  );
  return nested.flat();
}

export function serviceWorkerPlugin(): Plugin {
  let config: ResolvedConfig;
  return {
    name: "donish-service-worker",
    apply: "build",
    configResolved(resolved) {
      config = resolved;
    },
    async closeBundle() {
      const outDir = path.resolve(config.root, config.build.outDir);
      const files = (await listFiles(outDir)).filter(shouldPrecache).sort();
      if (!files.includes("index.html")) throw new Error("PWA: в сборке нет index.html");

      const hash = createHash("sha256");
      for (const file of files) {
        hash.update(file);
        hash.update(await readFile(path.join(outDir, file)));
      }
      const version = hash.digest("hex").slice(0, 12);
      const precache = files.map((file) => `/${file}`);

      await build({
        configFile: false,
        logLevel: "warn",
        publicDir: false,
        define: {
          __PRECACHE__: JSON.stringify(precache),
          __SW_VERSION__: JSON.stringify(version),
        },
        build: {
          outDir,
          emptyOutDir: false,
          copyPublicDir: false,
          minify: true,
          target: "es2020",
          lib: {
            entry: path.join(here, "src/pwa/sw.ts"),
            formats: ["iife"],
            name: "donishServiceWorker",
            fileName: () => "sw.js",
          },
        },
      });
      config.logger.info(`PWA: sw.js (версия ${version}, в оболочке ${precache.length} файлов)`);
    },
  };
}
