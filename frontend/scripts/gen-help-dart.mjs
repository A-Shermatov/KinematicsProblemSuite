// Генерирует mobile/lib/help_content.dart из frontend/packages/shared/src/content/howItWorks.ts.
// Запуск: cd frontend && node scripts/gen-help-dart.mjs   (Node 22.18+: TypeScript без сборки)
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { helpToDart } from "../packages/shared/src/content/howItWorks.ts";

const target = fileURLToPath(new URL("../../mobile/lib/help_content.dart", import.meta.url));
writeFileSync(target, helpToDart());
console.log(`Записано: ${target}`);
