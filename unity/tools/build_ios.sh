#!/bin/bash
# H4 Miragem Unity nativo -> IPA sem assinatura (assinar no ESign).
# Requer macOS + Xcode + Unity 2022.3 com modulo iOS e licenca ativada.
# Sem licenca Unity o build para aqui com o motivo (nao gera IPA falso).
set -euo pipefail
cd "$(dirname "$0")/.."   # raiz do projeto Unity (unity/)

echo "== assets reais 5 GB (Poly Haven CC0 8K) =="
python3 tools/download_assets.py --min-gb 5.0

UNITY="${UNITY_PATH:-}"
if [ -z "$UNITY" ]; then
  for c in "/Applications/Unity/Hub/Editor/2022.3.40f1/Unity.app/Contents/MacOS/Unity" \
           "/Applications/Unity/Unity.app/Contents/MacOS/Unity" "$(command -v Unity || true)"; do
    [ -n "$c" ] && [ -x "$c" ] && UNITY="$c" && break
  done
fi
if [ -z "$UNITY" ]; then
  echo "ERRO: Unity nao encontrado. Instale Unity 2022.3 LTS + iOS Build Support" >&2
  echo "e ative a licenca (conta Unity) ou rode o workflow game-ci com os" >&2
  echo "secrets UNITY_LICENSE/UNITY_EMAIL/UNITY_PASSWORD." >&2
  exit 1
fi

echo "== Unity batchmode: projeto Xcode =="
rm -rf build-ios && mkdir -p build-ios
"$UNITY" -batchmode -nographics -quit -projectPath . \
  -executeMethod BuildIOS.Build -logFile build-ios/unity.log
test -d build-ios/xcode

echo "== xcodebuild iphoneos sem assinatura =="
XCODEPROJ="$(find build-ios/xcode -maxdepth 1 -name '*.xcodeproj' | head -1)"
SCHEME="$(basename "$XCODEPROJ" .xcodeproj)"
xcodebuild -project "$XCODEPROJ" -scheme "$SCHEME" -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath build-ios/derived build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM=
APP="$(find build-ios/derived -name '*.app' -path '*Release-iphoneos*' | head -1)"
test -n "$APP"

echo "== empacotar IPA =="
rm -rf build-ios/Payload build-ios/H4Miragem-Unity-iOS-unsigned.ipa
mkdir -p build-ios/Payload
cp -R "$APP" build-ios/Payload/H4Miragem.app
du -sh build-ios/Payload/H4Miragem.app
(cd build-ios && zip -r -q -0 H4Miragem-Unity-iOS-unsigned.ipa Payload)
SIZE=$(stat -f%z build-ios/H4Miragem-Unity-iOS-unsigned.ipa 2>/dev/null \
       || stat -c%s build-ios/H4Miragem-Unity-iOS-unsigned.ipa)
echo "IPA bytes: $SIZE"
if [ "$SIZE" -lt 5000000000 ]; then
  echo "ERRO: IPA abaixo de 5GB ($SIZE bytes)" >&2
  exit 1
fi
echo "OK IPA >= 5GB em unity/build-ios/H4Miragem-Unity-iOS-unsigned.ipa"
