import { fileURLToPath } from "node:url";
import { searchForWorkspaceRoot } from "vite";
import { defineConfig } from "vitest/config";

export default defineConfig({
  server: {
    fs: {
      // howItWorks.test.ts сверяет тексты с mobile/lib/help_content.dart — он вне папки фронтенда.
      allow: [searchForWorkspaceRoot(process.cwd()), fileURLToPath(new URL("../../../mobile/lib", import.meta.url))],
    },
  },
  test: {
    environment: "jsdom",
    setupFiles: ["./src/test/setup.ts"],
    css: false,
  },
});
