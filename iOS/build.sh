#!/bin/bash
# H4 Miragem Godot nativo (sem HTML): delega pro build Godot.
set -euo pipefail
cd "$(dirname "$0")/.."
bash godot/tools/build_ios.sh
