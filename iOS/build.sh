#!/bin/bash
# H4 Miragem Godot nativo (Felipe revogou a parada e mandou voltar pro Godot).
set -euo pipefail
cd "$(dirname "$0")/.."
bash godot/tools/build_ios.sh
# v9.2.0 mapa 2048x2048 x16 andares + sistemas
