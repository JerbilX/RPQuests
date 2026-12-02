#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

chmod +x "${ROOT_DIR}/scripts/hooks/post-merge"
git config --local core.hooksPath scripts/hooks

echo "Configured repo-local git hooksPath -> scripts/hooks"
