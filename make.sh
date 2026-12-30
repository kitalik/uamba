#!/bin/bash
# Сборка программы. Если на маке есть сертификат «Developer ID Application», подписывает им, иначе локально (ad-hoc).
#   ./make.sh            готовая программа для Apple Silicon и Intel → dist/
#   DEBUG=1 ./make.sh    быстрая отладочная сборка: печатает меню и выходит
set -euo pipefail
cd "$(dirname "$0")"
NAME="UAmba"; ID="io.github.kitalik.uamba"; VERSION="${VERSION:-1.5}"
[ -f Resources/ru.bin ] || python3 tools/build_data.py
# У отладочной сборки свой идентификатор: иначе macOS перепишет на неё автозапуск и настройки рабочей программы.
if [ -n "${DEBUG:-}" ]; then ARGS=(-c debug); OUT="dist/debug"; ID="$ID.debug"; else ARGS=(-c release --arch arm64 --arch x86_64); OUT="dist"; fi
swift build "${ARGS[@]}" --product SwitchApp 2>&1 | grep -E "error|warning:|Build comp" || true
BIN="$(swift build "${ARGS[@]}" --show-bin-path)/SwitchApp"
APP="$OUT/$NAME.app"; rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$NAME"; cp Resources/*.bin LICENSE THIRD-PARTY.md "$APP/Contents/Resources/"
strip -Sx "$APP/Contents/MacOS/$NAME" 2>/dev/null   # без служебных путей сборки
xcrun actool "$PWD/icon/AppIcon.icon" --compile "$PWD/$APP/Contents/Resources" --app-icon AppIcon --platform macosx --minimum-deployment-target 13.0 \
  --output-partial-info-plist "$PWD/$OUT/icon.plist" --output-format human-readable-text > "$OUT/icon.log" 2>&1 || { cat "$OUT/icon.log"; exit 1; }
cat > "$APP/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>$NAME</string><key>CFBundleDisplayName</key><string>$NAME</string>
<key>CFBundleIconFile</key><string>AppIcon</string><key>CFBundleIconName</key><string>AppIcon</string>
<key>CFBundleExecutable</key><string>$NAME</string><key>CFBundleIdentifier</key><string>$ID</string>
<key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>$VERSION</string><key>CFBundleVersion</key><string>$VERSION</string>
<key>CFBundleDevelopmentRegion</key><string>en</string><key>CFBundleLocalizations</key><array><string>en</string><string>uk</string><string>ru</string></array>
<key>NSHumanReadableCopyright</key><string>MIT License. Dictionaries: see THIRD-PARTY.md</string><key>LSMinimumSystemVersion</key><string>13.0</string><key>LSUIElement</key><true/>
</dict></plist>
P
CERT="$(security find-identity -v -p codesigning | grep -o '"Developer ID Application: [^"]*"' | head -1 | tr -d '"' || true)"
[ -z "${DEBUG:-}" ] || CERT=""   # отладочной сборке ключ не нужен, иначе macOS лишний раз спросит пароль
if [ -n "$CERT" ]; then codesign --force --options runtime --timestamp --sign "$CERT" "$APP"; else codesign --force --sign - "$APP" 2>&1 | grep -v "replacing existing" || true; fi
echo "подпись: ${CERT:-локальная, для раздачи не годится}"
codesign --verify --strict "$APP" && echo "готово: $APP ($(du -sh "$APP" | cut -f1 | tr -d ' '), $(lipo -archs "$APP/Contents/MacOS/$NAME"))"
