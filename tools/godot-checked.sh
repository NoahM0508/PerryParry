#!/usr/bin/env bash
# Godot can return success even when a dependency fails to compile.
set -euo pipefail
log=$(mktemp)
trap 'rm -f "$log"' EXIT

godot --headless --path . "$@" 2>&1 | tee "$log"
if grep -Ei 'ERROR:|^FAIL(:| )|[1-9][0-9]* failure(s|\(s\))?|failures: [1-9]|WARNING: .*leaked' "$log" >&2; then
    echo "Godot reported errors, failed checks or leaks." >&2
    exit 1
fi
