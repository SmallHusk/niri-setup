#!/usr/bin/env bash
set -euo pipefail
repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
mapfile -t packages < <(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' "$repo_dir/packages/fedora.txt")
if [[ ${1:-} != --apply ]]; then
    printf 'Preview: sudo dnf install --assumeyes'
    printf ' %q' "${packages[@]}"
    printf '\nRun this script with --apply to install.\n'
    exit 0
fi
exec sudo dnf install --assumeyes "${packages[@]}"
