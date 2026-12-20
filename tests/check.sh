#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
log=$(mktemp)
trap 'rm -f "$log"' EXIT
timeout 45 godot --headless --editor --quit 2>&1 | tee "$log"
timeout 45 godot --headless --script res://tests/simulation.gd 2>&1 | tee -a "$log"
if test -f tests/interface.gd; then
  timeout 45 godot --headless --script res://tests/interface.gd 2>&1 | tee -a "$log"
fi
if command -v xvfb-run >/dev/null; then
  timeout 45 xvfb-run -a godot --rendering-method gl_compatibility --audio-driver Dummy --script res://tests/interface.gd 2>&1 | tee -a "$log"
fi
grep -q ATLAS_SIM_OK "$log"
grep -q ATLAS_UI_OK "$log"
! grep -E 'SCRIPT ERROR:|ERROR:|Parse Error' "$log" || exit 1
