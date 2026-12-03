#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

echo "[check] Running repository verification..."

while IFS= read -r -d '' sh_file; do
    bash -n "$sh_file"
done < <(find "$REPO_ROOT" -name "*.sh" -not -path "*/.git/*" -print0)

luajit tests/run.lua
luacheck .
./scripts/check-esoui.sh --skip-package

echo "[check] All checks passed."
