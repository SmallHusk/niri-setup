# My niri desktop

Portable snapshot of this Fedora 44 desktop, captured on 26 November 2026.
Niri 26.04, Noctalia 5.4.1, Warm Sage colors, the current bar layout, and both
enabled plugins are included.

## What's included

- Niri config, key bindings, custom action menu, shortcut window, and panel scripts.
- Noctalia config, palettes, **GUI settings**, and enabled-plugin settings.
- **Stock Ticker 1.0.0** and **Notes 1.3.0** plugin code. Personal notes are excluded.
- Satty screenshot annotation, Alacritty, Fuzzel, Ghostty and Zellij configs.
- The existing **Zellij 0.46.0 Linux x86_64 app**, compressed in `apps/`.
- The wallpaper, MesloLGS NF fonts, Warm Sage GTK theme, icons and app launchers.
- Niri systemd user target and services, plus the Blueman theme override.
- Arch and Fedora package installers, installed versions, Flatpak apps, and a nwg-displays installer.
- Previous Waybar, swaync, SwayOSD, swaylock, swayidle and mako configs in `legacy/`.

`home/` mirrors paths under your home directory. `install.py` renders
`@NIRI_HOME@` for the destination user and preserves executable permissions.
It installs the current Noctalia desktop; `legacy/` is an archive.

## Install on another computer

`install.py` detects the OS through `/etc/os-release` and calls
`scripts/install-packages-arch.sh` on Arch or `scripts/install-packages-fedora.sh`
on Fedora. Derivatives declaring `arch` or `fedora` in `ID_LIKE` use that family's
installer. Packages are installed before configuration files are changed; if the
package command fails, configuration installation stops.

```bash
cd niri-setup

# Preview, then install dependencies, configs and Zellij with backups.
python3 install.py --with-zellij --enable-services
python3 install.py --with-zellij --enable-services --apply

# Refresh the copied fonts and app/icon entries.
fc-cache -f "$HOME/.local/share/fonts"
gtk-update-icon-cache --force --ignore-theme-index "$HOME/.local/share/icons/hicolor"
update-desktop-database "$HOME/.local/share/applications"
```

On Arch, the package step uses `pacman -Syu --needed --noconfirm`: it performs a
full system update and skips reinstalling packages already at the current version.
On Fedora, it uses `dnf install --assumeyes`. The manifests select package names;
the destination's repositories provide the versions. Arch's Noctalia dependency
requires v5.4.1 or newer for the bundled settings and plugins.

For config-only updates, or after installing dependencies yourself:

```bash
python3 install.py --skip-packages --with-zellij --enable-services --apply
```

Other distributions must install equivalent dependencies and use
`--skip-packages`. When using `--home` to install into a separate directory, also
pass `--skip-packages` so that staging configs cannot install system packages.
To install only packages, run either distro script directly, with `--apply` to
perform the installation or without it to preview. Package installation requires
sudo; run `install.py` as your normal user.

Then log out and choose **Niri** at the login screen. The installer enables
`niri-desktop.target` for future Niri sessions without starting it immediately.
Keep `~/.local/bin` in your PATH for Zellij and optional nwg-displays. If you
already run Niri and want to start the installed services immediately:

```bash
systemctl --user start niri-desktop.target
```

On a different CPU architecture, omit `--with-zellij` and install a native Zellij
build. The included config and launcher use this build's `zellij terminal` and
`terminal { opacity ... }` features; older builds may require adjustments.

Optional display-settings app (downloads nwg-displays 0.5.0 from PyPI):

```bash
bash scripts/install-nwg-displays.sh
bash scripts/install-nwg-displays.sh --apply
```

## Adjust for the new computer

Monitor modes and positions default to automatic discovery. The old laptop plus
4K external-monitor layout is preserved in `examples/monitor-original.kdl`.
Use `--original-monitors` only when that layout suits your hardware, or configure
displays through nwg-displays after login.

Brightness shortcuts and the battery widget retain `eDP-1` and `BAT1` by default.
Inspect device names and pass replacements when installing:

```bash
niri msg outputs
ls /sys/class/power_supply /sys/class/backlight
python3 install.py --output eDP-2 --battery BAT0 --backlight intel_backlight --apply
```

The `--backlight` option updates the retained standalone brightness helper.
Noctalia GUI overrides still contain disabled lock-widget positions and wallpaper
entries for `DP-2`; these can be changed in its settings on the new computer.
Weather and the clock retain Rome and Europe/Rome. Edit
`~/.config/noctalia/config.toml` and `~/.config/niri/weather.json` for another city.
The configuration uses Italian-friendly punctuation bindings and inherits the
destination's system keyboard layout.

## Other apps

Desktop applications supplied by the OS are recorded as install manifests:

| File | Purpose |
| --- | --- |
| `packages/fedora.txt` | Dependencies for the current desktop and helper scripts |
| `packages/arch.txt` | Equivalent Arch dependencies, including Noctalia v5 |
| `packages/desktop-versions.tsv` | Versions captured on the original machine |
| `packages/rpm-apps.txt` | All RPM packages owning installed desktop launchers |
| `packages/flatpak-apps.tsv` | Installed Flatpak application IDs and remotes |
| `packages/all-rpms.tsv` | Complete original RPM inventory for reference |
| `packages/local-apps.json` | Local app versions and bundled Zellij checksum |

The RPM inventory comes from the original Fedora machine and is for Fedora only;
it is not passed to pacman on Arch. The app lists include unrelated everyday apps,
so restore these optionally.
Configure the matching vendor repositories or Flatpak remotes first.
For example, once those sources exist:

```bash
xargs -r -a packages/rpm-apps.txt sudo dnf install --assumeyes
tail -n +2 packages/flatpak-apps.tsv |
  while IFS=$'\t' read -r app remote arch branch; do
    flatpak install --assumeyes "$remote" "$app//$branch"
  done
```

Application account profiles, credentials, sessions and development environments
are excluded. Local developer-tool wrappers (such as Codex and Claude), IDEs,
and their account data must be installed separately. The desktop itself uses
Nautilus, Firefox and Alacritty, supplied by both core package lists.

## Backups and restore

The installer previews changes unless `--apply` is supplied. Each installation
backs up replaced files and symlinks under
`~/.local/state/niri-setup-backups/<timestamp>/` and records new files too.
Identical files are skipped. Symlinked parent directories are refused so the
installer cannot silently write through an existing dotfiles layout.

```bash
# Preview restoring a particular installation, then perform the restore.
python3 install.py --restore "$HOME/.local/state/niri-setup-backups/TIMESTAMP"
python3 install.py --restore "$HOME/.local/state/niri-setup-backups/TIMESTAMP" --apply
```

Restore replaces files with their saved versions and removes files created by
that installation. It leaves empty directories and installed OS packages in place.
Service enablement is separate. If this was a new setup, disable the target before
restoring while outside the Niri session:

```bash
systemctl --user disable niri-desktop.target
# Restore the files using the command above, then:
systemctl --user daemon-reload
```

If the target was already enabled before installation, retain its enablement.
The optional nwg-displays installer backs up its launcher separately with a
`.backup-<timestamp>` suffix.

## Useful shortcuts

| Shortcut | Action |
| --- | --- |
| Super+S / Super+F1 | Show all keyboard shortcuts |
| Super+A | Action menu |
| Super+D | App launcher |
| Super+T / Super+Enter | Alacritty |
| Super+E | Files |
| Super+F2 / Super+F3 | Noctalia settings / Control Center |
| Super+Shift+O | Notes |
| Super+Alt+V | Clipboard history |
| Super+Alt+L | Lock screen |
| Super+Shift+S | Screenshot and annotate in Satty |

The chart button in the bar opens Stock Ticker. Screen locking is set to ten
minutes, display power-off to fifteen minutes, and wallpaper rotation to thirty.

## Upload this repository

A local Git repository is initialized. Create an empty remote repository, then:

```bash
git add .
git commit -m "Capture my niri desktop setup"
git remote add origin YOUR_REPOSITORY_URL
git push -u origin main
```

Clipboard history, notification history, plugin caches, personal notes, old backup
archives, and account credentials are excluded. Fonts, wallpaper, plugin sources
and the bundled app retain their upstream notices; see `THIRD_PARTY.md`.
`snapshot.json` records captured sources and portability changes.

## Legacy setup

`legacy/home/` contains the older desktop configs and services. They are not
installed or enabled by `install.py`. The previous operation guide is archived
in `docs/original-desktop-guide.md`; its old backup paths and some package notes
refer to the original machine. Using that stack requires its removed packages,
an updated desktop target and bindings, and disabling Noctalia's overlapping
services. It is preserved for reference rather than offered as a second default.

## Installer checks

```bash
python3 -m unittest discover -s tests -v
shellcheck scripts/*.sh
```

Tests exercise OS detection, previews, package-install failures, and config-only
installation using temporary directories and a simulated package manager. They
do not install or update system packages. See `docs/validation.md` for the
configuration checks and the limits of local verification.

Arch package names and flags were checked against the official
[Noctalia package](https://archlinux.org/packages/extra/x86_64/noctalia/),
[Python GTK bindings](https://archlinux.org/packages/extra/x86_64/python-gobject/),
[GTK layer-shell package](https://archlinux.org/packages/extra/x86_64/gtk4-layer-shell/),
and [pacman manual](https://man.archlinux.org/man/pacman.8.en).
