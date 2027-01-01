#!/bin/bash
# H4 Miragem Godot nativo -> IPA sem assinatura (assinar no ESign).
# Roda no macOS (GitHub Actions): baixa assets CC0 1GB+, Godot 4.3 + templates,
# exporta projeto Xcode, compila iphoneos sem assinatura e empacota Payload/.
set -euo pipefail
exec > >(tee /tmp/h4-build.log) 2>&1
trap 'MSG=$(tail -25 /tmp/h4-build.log | sed "s/%/%25/g" | awk "{printf \"%s%%0A\", \$0}"); echo "::error::BUILD FALHOU%0A$MSG"' ERR
cd "$(dirname "$0")/.."   # raiz do projeto Godot (godot/)

GODOT_VER="4.3-stable"
WORK="$(mktemp -d)"
echo "::notice::ETAPA Godot $GODOT_VER + export templates =="
curl -fL -sS --retry 5 --retry-all-errors --retry-delay 5 -o "$WORK/godot.zip" \
  "https://github.com/godotengine/godot/releases/download/$GODOT_VER/Godot_v${GODOT_VER}_macos.universal.zip"
unzip -q "$WORK/godot.zip" -d "$WORK"
GODOT="$WORK/Godot.app/Contents/MacOS/Godot"
curl -fL -sS --retry 5 --retry-all-errors --retry-delay 5 -o "$WORK/templates.tpz" \
  "https://github.com/godotengine/godot/releases/download/$GODOT_VER/Godot_v${GODOT_VER}_export_templates.tpz"
TPL_DIR="$HOME/Library/Application Support/Godot/export_templates/4.3.stable"
mkdir -p "$TPL_DIR"
unzip -q -o "$WORK/templates.tpz" "templates/ios.zip" "templates/version.txt" -d "$WORK/tpz"
rm -f "$WORK/templates.tpz" "$WORK/godot.zip"
cp "$WORK/tpz/templates/"* "$TPL_DIR/" 2>/dev/null || cp "$WORK/tpz/"* "$TPL_DIR/"
ls "$TPL_DIR"

cp -f ../iOS/AppIcon1024.png icon.png 2>/dev/null || true
echo "::notice::ETAPA importar + exportar projeto Xcode =="
"$GODOT" --headless --path . --import || true
rm -rf ../build-ios && mkdir -p ../build-ios
df -h . | tail -1; du -sh assets 2>/dev/null || true
set +e
"$GODOT" --headless --verbose --path . --export-release "iOS" ../build-ios/H4Miragem.ipa
EXPORT_EXIT=$?
set -e
echo "export exit=$EXPORT_EXIT"
ls -la ../build-ios; du -sh ../build-ios/* 2>/dev/null | head
test "$EXPORT_EXIT" -eq 0
rm -rf assets  # assets entram soltos no .app depois do Xcode
ls -la ../build-ios
XCODEPROJ="$(find ../build-ios -maxdepth 2 -name '*.xcodeproj' | head -1)"
test -n "$XCODEPROJ"
SCHEME="$(basename "$XCODEPROJ" .xcodeproj)"
echo "projeto: $XCODEPROJ  scheme: $SCHEME"

echo "::notice::ETAPA xcodebuild iphoneos sem assinatura =="
xcodebuild -project "$XCODEPROJ" -scheme "$SCHEME" -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath ../build-ios/derived build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM=
APP="$(find ../build-ios/derived -name '*.app' -path '*Release-iphoneos*' | head -1)"
test -n "$APP"
echo "app: $APP"

echo "::notice::ETAPA empacotar IPA =="
rm -rf ../build-ios/Payload ../build-ios/H4Miragem-Godot-iOS-unsigned.ipa
mkdir -p ../build-ios/Payload
cp -R "$APP" ../build-ios/Payload/H4Miragem.app
echo "::notice::ETAPA assets reais (Poly Haven CC0 4K) dentro do .app =="
python3 tools/download_assets.py --min-gb 1.0
mkdir -p ../build-ios/Payload/H4Miragem.app/assets
mv assets/texturas-4k ../build-ios/Payload/H4Miragem.app/assets/
df -h . | tail -1
# o .pck com os assets fica dentro do .app (Godot embute); conferir tamanho
du -sh ../build-ios/Payload/H4Miragem.app
(cd ../build-ios && zip -r -q -0 H4Miragem-Godot-iOS-unsigned.ipa Payload)
ls -lh ../build-ios/H4Miragem-Godot-iOS-unsigned.ipa
SIZE=$(stat -f%z ../build-ios/H4Miragem-Godot-iOS-unsigned.ipa)
echo "IPA bytes: $SIZE"
if [ "$SIZE" -lt 1000000000 ]; then
  echo "ERRO: IPA abaixo de 1GB ($SIZE bytes)" >&2
  exit 1
fi
cp ../build-ios/H4Miragem-Godot-iOS-unsigned.ipa ../iOS/H4Miragem-iOS-unsigned.ipa
echo "OK IPA >= 1GB em iOS/H4Miragem-iOS-unsigned.ipa"
