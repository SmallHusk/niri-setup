#!/usr/bin/env bash
set -euo pipefail
repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
mapfile -t packages < <(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' "$repo_dir/packages/arch.txt")
if [[ ${1:-} != --apply ]]; then
    printf 'Preview: sudo pacman -Syu --needed --noconfirm'
    printf ' %q' "${packages[@]}"
    printf '\nThis updates Arch and installs missing dependencies without reinstalling current packages.\n'
    printf 'Run this script with --apply to install.\n'
    exit 0
fi
exec sudo pacman -Syu --needed --noconfirm "${packages[@]}"
