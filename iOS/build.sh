#!/bin/bash
# H4 Miragem Unity nativo (Godot parado): delega pro build Unity.
set -euo pipefail
cd "$(dirname "$0")/.."
bash unity/tools/build_ios.sh
