#!/usr/bin/env bash
# Создаёт платформенные папки (android/, ios/) рядом с кодом из lib/ и настраивает Android:
# разрешает http (бэкенд на ноутбуке в Wi‑Fi обычно без https) и задаёт название приложения.
# Существующие файлы flutter create не трогает, поэтому скрипт можно запускать повторно.
set -euo pipefail
cd "$(dirname "$0")/.."

flutter create . --org tj.donish --project-name donish --platforms android,ios --no-pub

# Шаблонный тест ссылается на MyApp, которого у нас нет.
if [ -f test/widget_test.dart ] && grep -q "MyApp" test/widget_test.dart; then
  rm test/widget_test.dart
fi

manifest=android/app/src/main/AndroidManifest.xml
if ! grep -q "android.permission.INTERNET" "$manifest"; then
  sed -i 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$manifest"
fi
if ! grep -q "usesCleartextTraffic" "$manifest"; then
  sed -i 's#<application#<application android:usesCleartextTraffic="true"#' "$manifest"
fi
sed -i 's#android:label="donish"#android:label="Donish"#' "$manifest"

# Android Lint падает внутри плагинов (image_picker) при release-сборке — это не наш код, отключаем lintVital.
root_gradle=android/build.gradle.kts
[ -f "$root_gradle" ] || root_gradle=android/build.gradle
if ! grep -q "lintVital" "$root_gradle"; then
  cat >> "$root_gradle" <<'GRADLE'

subprojects {
    tasks.matching { it.name.startsWith("lintVital") }.configureEach { enabled = false }
}
GRADLE
fi

flutter pub get
echo "Готово: flutter run"
