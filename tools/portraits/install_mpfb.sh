#!/usr/bin/env bash
# Installs the MPFB2 (MakeHuman Plugin for Blender) v2.0.18 extension into
# Blender's user_default repository so headless scripts in tools/portraits/
# can build the CC0 base human mesh and morph targets.
#
# Usage:
#   tools/portraits/install_mpfb.sh [path/to/blender]
set -euo pipefail

BLENDER="${1:-blender}"
MPFB_TAG="v2.0.18"
TMP_DIR="${TMPDIR:-/tmp}/gez-mpfb2-install"

if "$BLENDER" --background --python-exit-code 1 --python-expr "import sys; assert any('mpfb' in m for m in sys.modules)" >/dev/null 2>&1; then
  echo "MPFB2 already installed and enabled in $BLENDER."
  exit 0
fi

rm -rf "$TMP_DIR"
mkdir -p "$TMP_DIR"
git clone --depth 1 --branch "$MPFB_TAG" https://github.com/makehumancommunity/mpfb2.git "$TMP_DIR/mpfb2"
(cd "$TMP_DIR/mpfb2/src/mpfb" && zip -qr "$TMP_DIR/mpfb2.zip" .)
"$BLENDER" --command extension install-file --repo user_default --enable "$TMP_DIR/mpfb2.zip"
rm -rf "$TMP_DIR"
echo "MPFB2 $MPFB_TAG installed successfully."
