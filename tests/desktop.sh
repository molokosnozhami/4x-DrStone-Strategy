#!/usr/bin/env bash
# Run in a disposable Arch image. No package install happens on the player's PC.
set -euo pipefail
export HOME=/tmp/user XDG_RUNTIME_DIR=/tmp/runtime LIBGL_ALWAYS_SOFTWARE=1
mkdir -p "$HOME" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
app=/game/StoneAtlas.x86_64
args=(--audio-driver Dummy --rendering-method gl_compatibility -- --check-campaign)
timeout 60 xvfb-run -a "$app" --display-driver x11 "${args[@]}" 2>&1 | tee /tmp/x11.log
grep -q 'ATLAS_LINUX_OK · X11' /tmp/x11.log
if grep 'ERROR:' /tmp/x11.log; then exit 1; fi

# Nest Weston under a virtual display so the compositor has a keyboard and
# pointer seat. Godot itself has no DISPLAY and must connect through Wayland.
export WAYLAND_DISPLAY=wayland-test
xvfb-run -a -s '-screen 0 1600x1000x24' weston --backend=x11-backend.so --renderer=pixman --shell=kiosk-shell.so --width=1440 --height=900 --socket="$WAYLAND_DISPLAY" --idle-time=0 >/tmp/weston.log 2>&1 &
compositor=$!
trap 'kill "$compositor" || true' EXIT
ready=0
for i in {1..50}; do
  if timeout 2 wayland-info > /tmp/registry 2>/dev/null && grep -q wl_shm /tmp/registry && grep -q wl_seat /tmp/registry; then
    ready=1
    break
  fi
  sleep .2
done
if test "$ready" != 1; then cat /tmp/weston.log; exit 1; fi
for attempt in 1 2 3; do
  if timeout 15 "$app" --verbose --disable-vsync --display-driver wayland "${args[@]}" > /tmp/wayland.log 2>&1; then
    cat /tmp/wayland.log
    grep -q 'ATLAS_LINUX_OK · Wayland' /tmp/wayland.log
    if grep 'ERROR:' /tmp/wayland.log; then exit 1; fi
    exit 0
  fi
  cat /tmp/wayland.log
  if grep -q 'Godot Engine' /tmp/wayland.log; then exit 1; fi
  echo "Wayland initialization did not finish in attempt $attempt"
  sleep 1
done
cat /tmp/weston.log
exit 1
