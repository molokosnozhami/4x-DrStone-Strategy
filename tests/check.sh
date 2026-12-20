#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
temp=$(mktemp -d)
export XDG_DATA_HOME="$temp"
log="$temp/game.log"
trap 'rm -rf "$temp"' EXIT
timeout 45 godot --headless --editor --quit 2>&1 | tee "$log"
if grep -q "ERROR:" "$log"; then exit 1; fi
timeout 45 godot --headless --quit-after 40 --script res://tests/simulation.gd 2>&1 | tee -a "$log"
if test -f tests/interface.gd; then
  timeout 45 godot --headless --script res://tests/interface.gd 2>&1 | tee -a "$log"
fi
if command -v xvfb-run >/dev/null; then
  timeout 45 xvfb-run -a godot --rendering-method gl_compatibility --audio-driver Dummy --script res://tests/interface.gd 2>&1 | tee -a "$log"
fi
grep -q ATLAS_SIM_OK "$log"
grep -q ATLAS_SAVE_UPGRADE_OK "$log"
grep -q ATLAS_STRATEGY_OK "$log"
grep -q ATLAS_UI_OK "$log"
! grep -E 'SCRIPT ERROR:|ERROR:|Parse Error' "$log" || exit 1
