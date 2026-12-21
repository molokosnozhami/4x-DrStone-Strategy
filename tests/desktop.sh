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

# The client must use native Wayland. Wlroots supplies a seat even when
# the virtual machine has no input hardware or GPU.
unset DISPLAY
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1
printf 'output * mode 1440x900\nseat seat0 fallback true\n' > /tmp/atlas-sway.conf

check_wayland() {
  local socket
  for i in {1..50}; do
    for socket in "$XDG_RUNTIME_DIR"/wayland-*; do
      test -S "$socket" || continue
      export WAYLAND_DISPLAY="${socket##*/}"
      if timeout 2 wayland-info > /tmp/registry 2>/dev/null && grep -q wl_shm /tmp/registry; then
        for attempt in 1 2; do
          if timeout 12 "$app" --verbose --single-threaded --disable-vsync --display-driver wayland "${args[@]}" > /tmp/wayland.log 2>&1; then
            cat /tmp/wayland.log
            grep -q 'ATLAS_LINUX_OK · Wayland' /tmp/wayland.log || exit 1
            if grep 'ERROR:' /tmp/wayland.log; then exit 1; fi
            return 0
          fi
          cat /tmp/wayland.log
          if grep -q 'Godot Engine' /tmp/wayland.log; then exit 1; fi
          sleep .5
        done
        return 1
      fi
    done
    sleep .2
  done
  return 1
}

sway -c /tmp/atlas-sway.conf >/tmp/sway.log 2>&1 &
compositor=$!
trap 'kill "$compositor" 2>/dev/null || true' EXIT
if check_wayland; then exit 0; fi
cat /tmp/sway.log
kill "$compositor" 2>/dev/null || true
wait "$compositor" || true
unset WAYLAND_DISPLAY
export XDG_RUNTIME_DIR=/tmp/weston-runtime
mkdir -m 700 "$XDG_RUNTIME_DIR"
weston --backend=headless-backend.so --renderer=pixman --shell=kiosk-shell.so --width=1440 --height=900 --socket=wayland-test --idle-time=0 >/tmp/weston.log 2>&1 &
compositor=$!
if check_wayland; then exit 0; fi
cat /tmp/weston.log
exit 1
