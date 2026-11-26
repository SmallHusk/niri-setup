"""Run with: python3 -m unittest discover -s tests -v"""
import contextlib
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('niri_install', ROOT / 'install.py')
installer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(installer)


class PackageSelectionTests(unittest.TestCase):
    def test_os_and_derivative_selection(self):
        cases = [
            ({'ID': 'arch'}, 'arch'),
            ({'ID': 'fedora'}, 'fedora'),
            ({'ID': 'endeavouros', 'ID_LIKE': 'arch'}, 'arch'),
            ({'ID': 'custom', 'ID_LIKE': 'rhel fedora'}, 'fedora'),
            ({'ID': 'fedora', 'ID_LIKE': 'arch'}, 'fedora'),
        ]
        for release, expected in cases:
            with self.subTest(release=release), patch.object(
                    installer.platform, 'freedesktop_os_release', return_value=release):
                self.assertEqual(installer.package_installer(),
                                 ROOT / 'scripts' / f'install-packages-{expected}.sh')

    def test_unsupported_os_has_manual_install_guidance(self):
        with patch.object(installer.platform, 'freedesktop_os_release',
                          return_value={'ID': 'debian', 'PRETTY_NAME': 'Debian'}):
            with self.assertRaisesRegex(ValueError, 'Debian.*--skip-packages'):
                installer.package_installer()


class InstallerFlowTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='niri-setup-test-')
        self.addCleanup(self.temporary.cleanup)
        base = Path(self.temporary.name)
        self.repo = base / 'repository'
        self.home = base / 'new user'
        self.source = self.repo / 'home/.config/niri/config.kdl'
        self.source.parent.mkdir(parents=True)
        self.source.write_text('screenshot-path "@NIRI_HOME@/Pictures/example.png"\n')
        self.target = self.home / '.config/niri/config.kdl'
        self.addCleanup(patch.stopall)
        patch.object(installer, 'ROOT', self.repo).start()
        patch.object(installer.Path, 'home', return_value=self.home).start()
        patch.object(installer.platform, 'freedesktop_os_release',
                     return_value={'ID': 'arch'}).start()

    def invoke(self, *args):
        with patch('sys.argv', ['install.py', *args]), contextlib.redirect_stdout(io.StringIO()), \
                contextlib.redirect_stderr(io.StringIO()):
            return installer.main()

    def test_preview_selects_arch_without_writing(self):
        with patch.object(installer.subprocess, 'run') as run:
            self.invoke()
        run.assert_called_once_with(
            ['bash', str(self.repo / 'scripts/install-packages-arch.sh')], check=True)
        self.assertFalse(self.home.exists())

    def test_apply_installs_packages_before_configs(self):
        def package_command(*args, **kwargs):
            self.assertFalse(self.target.exists())
        with patch.object(installer.subprocess, 'run', side_effect=package_command) as run:
            self.invoke('--apply')
        run.assert_called_once_with(
            ['bash', str(self.repo / 'scripts/install-packages-arch.sh'), '--apply'], check=True)
        self.assertIn(str(self.home), self.target.read_text())

    def test_failed_package_install_leaves_existing_config_untouched(self):
        self.target.parent.mkdir(parents=True)
        self.target.write_text('existing configuration\n')
        failure = subprocess.CalledProcessError(1, ['bash', 'install-packages-arch.sh'])
        with patch.object(installer.subprocess, 'run', side_effect=failure):
            with self.assertRaises(SystemExit) as error:
                self.invoke('--apply')
        self.assertEqual(error.exception.code, 1)
        self.assertEqual(self.target.read_text(), 'existing configuration\n')
        self.assertFalse((self.home / '.local/state/niri-setup-backups').exists())

    def test_skip_packages_works_without_os_release(self):
        with patch.object(installer.platform, 'freedesktop_os_release',
                          side_effect=OSError('missing os-release')) as detect, \
                patch.object(installer.subprocess, 'run') as run:
            self.invoke('--skip-packages', '--apply')
        detect.assert_not_called()
        run.assert_not_called()
        self.assertTrue(self.target.is_file())

    def test_unsupported_os_fails_without_writing(self):
        with patch.object(installer.platform, 'freedesktop_os_release',
                          return_value={'ID': 'debian'}), \
                patch.object(installer.subprocess, 'run') as run:
            with self.assertRaises(SystemExit) as error:
                self.invoke('--apply')
        self.assertEqual(error.exception.code, 2)
        run.assert_not_called()
        self.assertFalse(self.home.exists())

    def test_alternate_home_requires_skipping_system_packages(self):
        with patch.object(installer.subprocess, 'run') as run:
            with self.assertRaises(SystemExit):
                self.invoke('--home', str(self.home.parent / 'staging'), '--apply')
        run.assert_not_called()

    def test_restore_never_installs_packages(self):
        self.invoke('--skip-packages', '--apply')
        backup = next((self.home / '.local/state/niri-setup-backups').iterdir())
        with patch.object(installer.platform, 'freedesktop_os_release') as detect, \
                patch.object(installer.subprocess, 'run') as run:
            self.invoke('--restore', str(backup), '--apply')
        detect.assert_not_called()
        run.assert_not_called()
        self.assertFalse(self.target.exists())


class ArchScriptTests(unittest.TestCase):
    def test_preview_and_apply_arguments_without_real_package_manager(self):
        with tempfile.TemporaryDirectory(prefix='niri-arch-test-') as directory:
            directory = Path(directory)
            log = directory / 'arguments.json'
            sudo = directory / 'sudo'
            sudo.write_text('#!/usr/bin/env python3\nimport json, os, sys\n'
                            'with open(os.environ["NIRI_TEST_LOG"], "w") as stream:\n'
                            '    json.dump(sys.argv[1:], stream)\n')
            sudo.chmod(0o755)
            environment = dict(os.environ, PATH=f'{directory}:{os.environ["PATH"]}',
                               NIRI_TEST_LOG=str(log))
            script = ROOT / 'scripts/install-packages-arch.sh'
            preview = subprocess.run(['bash', str(script)], env=environment,
                                     text=True, capture_output=True, check=True, timeout=10)
            self.assertIn('pacman -Syu --needed --noconfirm', preview.stdout)
            self.assertFalse(log.exists())
            subprocess.run(['bash', str(script), '--apply'], env=environment,
                           check=True, timeout=10)
            arguments = json.loads(log.read_text())
            self.assertEqual(arguments[:4], ['pacman', '-Syu', '--needed', '--noconfirm'])
            self.assertIn('noctalia>=5.4.1', arguments)
            self.assertIn('python-gobject', arguments)
            self.assertNotIn('python3-gobject', arguments)
            self.assertTrue(all(not arg.startswith('#') for arg in arguments))


if __name__ == '__main__':
    unittest.main()
