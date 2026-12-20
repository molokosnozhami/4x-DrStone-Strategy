#!/usr/bin/env bash
# Executed in a disposable Arch image. No package install happens on the player's PC.
set -euo pipefail
export HOME=/tmp/user XDG_RUNTIME_DIR=/tmp/runtime LIBGL_ALWAYS_SOFTWARE=1
mkdir -p "$HOME" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
app=/game/StoneAtlas.x86_64
args=(--audio-driver Dummy --rendering-method gl_compatibility --quit-after 10 -- --check-campaign)
timeout 60 xvfb-run -a "$app" --display-driver x11 "${args[@]}" 2>&1 | tee /tmp/x11.log
grep -q ATLAS_LINUX_OK /tmp/x11.log
weston --backend=headless-backend.so --renderer=pixman --shell=kiosk-shell.so --width=1440 --height=900 --socket=wayland-test --idle-time=0 >/tmp/weston.log 2>&1 &
compositor=$!
trap 'kill "$compositor" || true' EXIT
export WAYLAND_DISPLAY=wayland-test
for i in {1..50}; do
  if test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"; then break; fi
  sleep .2
done
if ! test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"; then cat /tmp/weston.log; exit 1; fi
timeout 28 "$app" --verbose --disable-vsync --display-driver wayland "${args[@]}" 2>&1 | tee /tmp/wayland.log || { cat /tmp/weston.log; exit 1; }
grep -q ATLAS_LINUX_OK /tmp/wayland.log
if grep 'ERROR:' /tmp/{x11,wayland}.log; then exit 1; fi
