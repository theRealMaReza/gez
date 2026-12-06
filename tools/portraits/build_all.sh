#!/usr/bin/env bash
# Rebuilds the 3D portrait base human and wardrobe GLBs from Blender + MPFB2.
# Usage: tools/portraits/build_all.sh [path/to/blender]
set -euo pipefail

BLENDER="${1:-blender}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BLEND_TMP="${TMPDIR:-/tmp}/gez_base_human.blend"

"$SCRIPT_DIR/install_mpfb.sh" "$BLENDER"

"$BLENDER" --background --python-exit-code 1 --python "$SCRIPT_DIR/build_base_human.py" -- \
  --out "$REPO_ROOT/godot/assets/portraits/base_human.glb" \
  --blend-out "$BLEND_TMP"

"$BLENDER" --background --python-exit-code 1 "$BLEND_TMP" --python "$SCRIPT_DIR/build_wardrobe.py" -- \
  --out "$REPO_ROOT/godot/assets/portraits/wardrobe.glb"

rm -f "$BLEND_TMP"
ls -lh "$REPO_ROOT/godot/assets/portraits/"*.glb
