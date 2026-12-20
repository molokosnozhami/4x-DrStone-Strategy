#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
engine="${GODOT:-godot}"
if ! command -v "$engine" >/dev/null; then
    printf 'Нужен Godot 4.8. На Arch: sudo pacman -S --needed godot\n' >&2
    exit 127
fi
if ! compgen -G '.godot/imported/menu_atlas.svg-*.ctex' >/dev/null; then
    "$engine" --headless --path . --editor --import
fi
if [[ ${1:-} == --compatibility ]]; then
    shift
    exec "$engine" --path . --rendering-method gl_compatibility --rendering-driver opengl3 "$@"
fi
exec "$engine" --path . "$@"
