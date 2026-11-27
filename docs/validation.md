# Snapshot validation

Validated on the original Fedora 44 machine on 26 November 2026:

- Niri configuration validation passed for the portable source and rendered config.
- Noctalia validated the rendered config and GUI settings.
- Both plugins passed Noctalia's offline plugin linter with no warnings or errors.
- All included JSON and TOML files parsed; Python helpers passed syntax checks.
- ShellCheck passed for the shell helpers and new installer scripts.
- Desktop launcher files passed `desktop-file-validate`.
- A complete install in a temporary home directory with a space in its name passed.
- Device overrides, executable permissions, and private settings permissions passed.
- Preview left the temporary home unchanged; repeat installation changed zero files.
- Restore preserved original file contents, modes, and an existing leaf symlink.
- A symlinked configuration directory was rejected before any install writes.
- The bundled Zellij checksum was verified during the temporary install.

No configs were installed into the live user home and no running services were
changed. Package installation on a second machine, graphical behavior on different
hardware, and downloads from the destination's repositories remain to be checked
on that machine.

Arch installer support was checked with ShellCheck and ten automated tests
(`python3 -m unittest discover -s tests -v`). The tests cover Arch/Fedora and
derivative detection, unsupported operating systems, package previews, package
installation before config writes, failure handling, config-only installation,
alternate home directories, restore behavior, and exact pacman arguments. They
use temporary homes and a simulated sudo command; actual Arch package installation
and graphical behavior have not been tested on an Arch machine.
