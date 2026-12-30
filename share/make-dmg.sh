#!/bin/bash
# Файл для раздачи: программа, ярлык «Программы», инструкции на трёх языках. Берёт сборку из dist/.
# Если есть сертификат Developer ID и сохранённый вход для notarytool (профиль uamba), заверяет образ у Apple.
set -euo pipefail
cd "$(dirname "$0")/.."; APP=dist/UAmba.app; V=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" $APP/Contents/Info.plist)
python3 share/guide.py > /dev/null
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; mkdir "$T/d"; ditto $APP "$T/d/UAmba.app"; ln -s /Applications "$T/d/Applications"; cp share/out/*.pdf "$T/d/"
D="share/UAmba-$V.dmg"; rm -f "$D"; hdiutil create -quiet -volname UAmba -srcfolder "$T/d" -fs HFS+ -format UDZO "$D"
CERT="$(security find-identity -v -p codesigning | grep -o '"Developer ID Application: [^"]*"' | head -1 | tr -d '"' || true)"
if [ -n "$CERT" ]; then
  codesign --timestamp --sign "$CERT" "$D"
  xcrun notarytool submit "$D" --keychain-profile uamba --wait && xcrun stapler staple "$D" && spctl -a -t open --context context:primary-signature -vv "$D"
else echo "ВНИМАНИЕ: сертификата Developer ID нет, образ не заверен Apple и для раздачи не годится"; fi
echo "$D $(du -h "$D" | cut -f1)"
