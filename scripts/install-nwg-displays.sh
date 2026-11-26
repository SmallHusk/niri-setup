#!/usr/bin/env bash
set -euo pipefail
# System packages provide GI, GTK 3, and the Cairo bindings.
venv_dir="${XDG_DATA_HOME:-$HOME/.local/share}/nwg-displays/venv"
bin_dir="$HOME/.local/bin"
if [[ ${1:-} != --apply ]]; then
    printf 'Would create a Python venv in %s and install nwg-displays 0.5.0.\n' "$venv_dir"
    printf 'Fedora prerequisites: python3 python3-pip python3-gobject gtk3 python3-cairo\n'
    printf 'Arch prerequisites: python python-pip python-gobject gtk3 python-cairo\n'
    printf 'Run with --apply to download from PyPI and install the launcher.\n'
    exit 0
fi
python3 -c 'import gi, cairo; gi.require_version("Gtk", "3.0")'
python3 -m venv --system-site-packages "$venv_dir"
"$venv_dir/bin/python" -m pip install 'nwg-displays==0.5.0'
mkdir -p "$bin_dir"
if [[ -e "$bin_dir/nwg-displays" || -L "$bin_dir/nwg-displays" ]]; then
    cp -a -- "$bin_dir/nwg-displays" "$bin_dir/nwg-displays.backup-$(date +%Y%m%dT%H%M%S)"
fi
ln -sfn -- "$venv_dir/bin/nwg-displays" "$bin_dir/nwg-displays"
printf 'Installed nwg-displays. Ensure %s is in PATH.\n' "$bin_dir"
