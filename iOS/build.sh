#!/bin/bash
# H4 Miragem Godot nativo (Felipe revogou a parada e mandou voltar pro Godot).
set -euo pipefail
cd "$(dirname "$0")/.."
bash godot/tools/build_ios.sh
# v10.0.0 mapa 1024x1024 x16 + sistemas1024 + assets_pixel (IPA leve)

# disparo build v10 integracao (tentativa 2)
# disparo build v10 integracao (tentativa 3: icones spotlight/settings/notification)
