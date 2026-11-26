#!/usr/bin/env python3
"""Preview/install the desktop snapshot, preserving overwritten files."""
import argparse
from datetime import datetime, timezone
import gzip
import hashlib
import json
from pathlib import Path
import platform
import re
import shutil
import stat
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent


def package_installer():
    """Select package names/manager from os-release, including distro ancestry."""
    release = platform.freedesktop_os_release()
    candidates = [release.get('ID', ''), *release.get('ID_LIKE', '').split()]
    for distro in candidates:
        if distro in ('arch', 'fedora'):
            return ROOT / 'scripts' / f'install-packages-{distro}.sh'
    name = release.get('PRETTY_NAME', release.get('ID', 'unknown OS'))
    raise ValueError(f'No package installer for {name}. Install dependencies manually and use --skip-packages.')


def render(source, home, output, battery, backlight):
    data = source.read_bytes()
    try:
        text = data.decode('utf-8')
    except UnicodeDecodeError:
        return data
    # JSON escaping also handles the double-quoted strings in these TOML/CSS files.
    text = text.replace('@NIRI_HOME@', json.dumps(str(home), ensure_ascii=False)[1:-1])
    if source.suffix in ('.toml', '.kdl'):
        text = text.replace('eDP-1', output).replace('BAT1', battery)
    if source.name == 'brightness-panel':
        text = text.replace('amdgpu_bl1', backlight)
    return text.encode('utf-8')


def paths_under(home, relative):
    relative = Path(relative)
    if relative.is_absolute() or '..' in relative.parts:
        raise ValueError(f'Unsafe relative path: {relative}')
    destination = home / relative
    # Replacing a leaf symlink is backed up; traversing symlinked dirs is refused.
    for parent in destination.parents:
        if parent == home:
            break
        if parent.is_symlink():
            raise ValueError(f'Symlinked parent directory: {parent}')
    return destination


def atomic_write(destination, data, mode):
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=destination.parent, delete=False) as stream:
        temporary = Path(stream.name)
        stream.write(data)
    try:
        temporary.chmod(mode)
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)


def restore(backup, apply):
    manifest = json.loads((backup / 'manifest.json').read_text())
    home = Path(manifest['home']).resolve()
    for entry in reversed(manifest['files']):
        destination = paths_under(home, entry['path'])
        print(('RESTORE ' if apply else 'WOULD RESTORE ') + entry['path'])
        if not apply:
            continue
        if destination.is_dir() and not destination.is_symlink():
            raise ValueError(f'Refusing to replace directory: {destination}')
        if entry['existed']:
            saved = backup / 'files' / entry['path']
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.unlink(missing_ok=True)
            shutil.copy2(saved, destination, follow_symlinks=False)
        else:
            destination.unlink(missing_ok=True)
    print('Service enablement is separate; see README for service rollback.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apply', action='store_true', help='Write files; otherwise only preview')
    parser.add_argument('--home', type=Path, default=Path.home(), help='Destination home directory')
    parser.add_argument('--output', default='eDP-1', help='Laptop/brightness output name')
    parser.add_argument('--battery', default='BAT1', help='Battery device name')
    parser.add_argument('--backlight', default='amdgpu_bl1', help='Legacy brightness helper device')
    parser.add_argument('--original-monitors', action='store_true', help='Use the captured laptop + DP-2 layout')
    parser.add_argument('--with-zellij', action='store_true', help='Install the bundled Linux x86_64 Zellij build')
    parser.add_argument('--enable-services', action='store_true', help='Enable desktop target for future Niri sessions')
    parser.add_argument('--skip-packages', action='store_true', help='Only install configs; skip OS detection and package installation')
    parser.add_argument('--restore', type=Path, metavar='BACKUP', help='Preview/restore a previous backup')
    args = parser.parse_args()
    if args.restore:
        restore(args.restore.resolve(), args.apply)
        return
    home = args.home.expanduser().resolve()
    if args.apply and home == ROOT:
        parser.error('The destination must be a home directory, not this repository')
    for value in (args.output, args.battery, args.backlight):
        if not re.fullmatch(r'[A-Za-z0-9_.:-]+', value):
            parser.error('Device names must contain only letters, numbers, _, ., :, or -')
    if args.enable_services and home != Path.home().resolve():
        parser.error('--enable-services is only available for your actual home directory')
    if args.apply and not args.skip_packages and home != Path.home().resolve():
        parser.error('Use --skip-packages when installing into another home directory')
    installer = None
    if not args.skip_packages:
        try:
            installer = package_installer()
        except (OSError, ValueError) as error:
            parser.error(str(error))
    plans = []
    for source in sorted((ROOT / 'home').rglob('*')):
        if source.is_symlink():
            raise ValueError(f'Unexpected source symlink: {source}')
        if not source.is_file():
            continue
        relative = source.relative_to(ROOT / 'home')
        destination = paths_under(home, relative)
        if destination.is_dir() and not destination.is_symlink():
            raise ValueError(f'Cannot replace directory with a file: {destination}')
        content_source = ROOT / 'examples/monitor-original.kdl' if args.original_monitors and str(relative) == '.config/niri/monitor.kdl' else source
        data = render(content_source, home, args.output, args.battery, args.backlight)
        mode = stat.S_IMODE(source.stat().st_mode)
        if str(relative).startswith('.local/state/'):
            mode = 0o600
        unchanged = (destination.is_file() and not destination.is_symlink()
                     and destination.read_bytes() == data
                     and stat.S_IMODE(destination.stat().st_mode) == mode)
        if not unchanged:
            plans.append((relative, destination, data, mode))
    if args.with_zellij:
        if platform.system() != 'Linux' or platform.machine() not in ('x86_64', 'AMD64'):
            parser.error('The bundled Zellij is for Linux x86_64 only; install a native build on this machine')
        with gzip.open(ROOT / 'apps/zellij-0.46.0-linux-x86_64.gz', 'rb') as stream:
            data = stream.read()
        expected = json.loads((ROOT / 'packages/local-apps.json').read_text())['zellij']['sha256']
        if hashlib.sha256(data).hexdigest() != expected:
            raise ValueError('Bundled Zellij checksum mismatch')
        relative = Path('.local/bin/zellij')
        destination = paths_under(home, relative)
        if destination.is_dir() and not destination.is_symlink():
            raise ValueError(f'Cannot replace directory with a file: {destination}')
        if (destination.is_symlink() or not destination.is_file() or destination.read_bytes() != data
                or stat.S_IMODE(destination.stat().st_mode) != 0o755):
            plans.append((relative, destination, data, 0o755))
    print(f'{len(plans)} files would change in {home}')
    for relative, destination, _, _ in plans:
        print(('REPLACE ' if destination.exists() or destination.is_symlink() else 'CREATE  ') + str(relative))
    if installer:
        print(f'Package installer: {installer.name}', flush=True)
        command = ['bash', str(installer)]
        if args.apply:
            command.append('--apply')
        # Install dependencies before modifying configs; propagate failures.
        try:
            subprocess.run(command, check=True)
        except (OSError, subprocess.CalledProcessError) as error:
            parser.exit(1, f'Package installer failed; configuration files were not changed: {error}\n')
    if not args.apply:
        print('Preview only. Add --apply to install with a backup.')
        if args.enable_services:
            print('Would reload user units and enable niri-desktop.target (without starting it).')
        return
    if plans:
        stamp = datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S.%fZ')
        backup = paths_under(home, Path('.local/state/niri-setup-backups') / stamp)
        backup.mkdir(parents=True, mode=0o700)
        manifest = {'home': str(home), 'files': []}
        for relative, destination, data, mode in plans:
            existed = destination.exists() or destination.is_symlink()
            if existed:
                saved = backup / 'files' / relative
                saved.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(destination, saved, follow_symlinks=False)
            manifest['files'].append({'path': str(relative), 'existed': existed})
            # Save rollback info before changing each destination.
            atomic_write(backup / 'manifest.json', (json.dumps(manifest, indent=2) + '\n').encode(), 0o600)
            atomic_write(destination, data, mode)
        print(f'Backup: {backup}')
    (home / 'Pictures/Screenshots').mkdir(parents=True, exist_ok=True)
    if args.enable_services:
        subprocess.run(['systemctl', '--user', 'daemon-reload'], check=True, timeout=20)
        subprocess.run(['systemctl', '--user', 'enable', 'niri-desktop.target'], check=True, timeout=20)
        print('Enabled for future Niri sessions. Log out and choose Niri at login.')
    else:
        print('Files installed. Service enablement is optional; see README.')


if __name__ == '__main__':
    main()
