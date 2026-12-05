#!/usr/bin/env bash
# Phase 19: puts Epic Online Services into an exported game, when CI has
# them: Epic's library (from the private eos-sdk checkout) and eos.json
# (from the EOS_* GitHub secrets). Without them the game still runs and
# says online play is not in this build; local Wi-Fi play works anyway.
#
#   stage_eos.sh mac     <Gez.app/Contents/Frameworks> <Gez.app/Contents/Resources>
#   stage_eos.sh windows <folder with Gez.exe>          <folder with Gez.exe>
set -euo pipefail
PLATFORM="$1"; LIB_DIR="$2"; CFG_DIR="$3"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SDK="$ROOT/eos-sdk/SDK/Bin"
case "$PLATFORM" in
  mac) LIB="libEOSSDK-Mac-Shipping.dylib" ;;
  windows) LIB="EOSSDK-Win64-Shipping.dll" ;;
  linux) LIB="libEOSSDK-Linux-Shipping.so" ;;
  *) echo "unknown platform $PLATFORM"; exit 2 ;;
esac
if [ ! -f "$SDK/$LIB" ]; then
  echo "No Epic SDK checked out: this build has no online play."
  exit 0
fi
mkdir -p "$LIB_DIR" "$CFG_DIR"
cp -f "$SDK/$LIB" "$LIB_DIR/"
if [ -n "${EOS_PRODUCT_ID:-}" ] && [ -n "${EOS_CLIENT_ID:-}" ]; then
  PY_BIN="$(command -v python3 || command -v python)"
  "$PY_BIN" - "$CFG_DIR/eos.json" <<'PY'
import json, os, sys
keys = {"productId": "EOS_PRODUCT_ID", "sandboxId": "EOS_SANDBOX_ID", "deploymentId": "EOS_DEPLOYMENT_ID",
        "clientId": "EOS_CLIENT_ID", "clientSecret": "EOS_CLIENT_SECRET"}
json.dump({k: os.environ.get(v, "") for k, v in keys.items()}, open(sys.argv[1], "w"))
PY
  echo "Online play (Epic) is in this build."
else
  echo "Epic library staged, but no product IDs (secrets): online play is off."
fi
