#!/bin/bash
# H4 Miragem Godot nativo (sem HTML): delega pro build Godot.
set -euo pipefail
cd "$(dirname "$0")/.."
bash godot/tools/build_ios.sh
# v9.0.1 assets .pbr sem import duplicado
# v9.0.2 disco/export verbose
# v9.0.3 assets soltos no .app
# v9.0.4 retry download
# v9.0.5 du assets
# v9.0.6 icone embutido
# v9.1.0 splash H4 + HUD ancorado/menor + graficos
