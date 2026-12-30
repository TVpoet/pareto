#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "[build-web] Compiling cmd/studio_wasm for JS release target..."
moon build --target js --release cmd/studio_wasm

SRC_JS="_build/js/release/build/cmd/studio_wasm/studio_wasm.js"
SRC_MJS="_build/js/release/build/cmd/studio_wasm/studio_wasm.mjs"
DEST_JS="web/pareto_engine.js"

mkdir -p web
if [[ -f "$SRC_JS" ]]; then
  cp "$SRC_JS" "$DEST_JS"
elif [[ -f "$SRC_MJS" ]]; then
  cp "$SRC_MJS" "$DEST_JS"
else
  echo "[build-web] ERROR: compiled JS artifact not found at $SRC_JS or $SRC_MJS" >&2
  ls -la "_build/js/release/build/cmd/studio_wasm" 2>/dev/null || true
  exit 1
fi

SIZE_BYTES=$(wc -c < "$DEST_JS")
echo "[build-web] Ready: $DEST_JS (${SIZE_BYTES} bytes)"
