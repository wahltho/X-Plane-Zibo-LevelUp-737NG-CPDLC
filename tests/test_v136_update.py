"""Published predecessor migration in tiny disposable copies, never installed aircraft."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile

import z_Install as installer

ROOT = Path(__file__).resolve().parents[1]
FMS = 'plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua'
PUBLISHED = 'c5cd58607d79ef4347683b6057756db2fd80648bbcbc98abebcb44c0238a1fa4'
ADAPTER = '''
import pathlib, runpy, subprocess, sys
from unittest.mock import patch
script, root, action = map(str, sys.argv[1:])
root = pathlib.Path(root).resolve()
assert root.is_relative_to(pathlib.Path(__file__).resolve().parent)
sys.path.insert(0, str(pathlib.Path(script).parent))
real_run = subprocess.run
def isolated_processes(command, *args, **kwargs):
    if command == ["ps", "-A", "-o", "comm="] or command == ["tasklist", "/FO", "CSV", "/NH"]:
        return subprocess.CompletedProcess(command, 0, stdout="isolated-test-process", stderr="")
    return real_run(command, *args, **kwargs)
sys.argv = [script, action, "--aircraft-root", str(root)]
with patch("subprocess.run", side_effect=isolated_processes):
    runpy.run_path(script, run_name="__main__")
'''


def files(root):
    return {p.relative_to(root).as_posix(): p.read_bytes() for p in root.rglob('*') if p.is_file()}


class PublishedV136UpdateTests(unittest.TestCase):
    predecessor = "1.3.6"
    published_hash = PUBLISHED

    @classmethod
    def setUpClass(cls):
        archive_key = "CPDLC_V" + cls.predecessor.replace(".", "") + "_ARCHIVE"
        keys = (archive_key, 'ZIBO_40535_ROOT', 'LEVELUP_V2S151C_ROOT')
        if any(not os.environ.get(k) for k in keys):
            raise unittest.SkipTest(f'Set published {cls.predecessor} archive and original .35/.51C roots')
        cls.temp = tempfile.TemporaryDirectory(prefix='cpdlc-update-', dir=os.environ.get('CPDLC_TEST_TMP'))
        cls.addClassCleanup(cls.temp.cleanup)
        cls.base = Path(cls.temp.name)
        archive = Path(os.environ[archive_key])
        if hashlib.sha256(archive.read_bytes()).hexdigest() != cls.published_hash:
            raise AssertionError(f'Not the published {cls.predecessor} archive')
        with zipfile.ZipFile(archive) as z:
            z.extractall(cls.base / 'published')
        cls.previous = next((cls.base / 'published').rglob('z_Install.py'))
        cls.current = ROOT / 'z_Install.py'
        if os.environ.get('CPDLC_CURRENT_ARCHIVE'):
            with zipfile.ZipFile(os.environ['CPDLC_CURRENT_ARCHIVE']) as z:
                z.extractall(cls.base / 'current')
            cls.current = next((cls.base / 'current').rglob('z_Install.py'))
        cls.adapter = cls.base / 'adapter.py'
        cls.adapter.write_text(ADAPTER)

    def run_cli(self, root, action, previous=False, success=True):
        script = self.previous if previous else self.current
        result = subprocess.run([sys.executable, str(self.adapter), str(script), str(root), action],
                                text=True, capture_output=True, timeout=180)
        self.assertEqual(0 if success else 1, result.returncode, result.stdout + result.stderr)

    def copy(self, source, root):
        paths = {FMS, *(p.name for p in source.glob('*.acf'))}
        paths.update(rel for rel in (*installer.ATC_IMAGES, *installer.ACARS_IMAGES, *installer.SOUND_PATHS[:-1])
                     if (source / rel).is_file())
        for rel in paths:
            dst = root / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source / rel, dst)
        (root / 'user.cfg').write_text('preserve foreign configuration\n')

    def test_published_update_repeat_verify_and_uninstall(self):
        for key in ('ZIBO_40535_ROOT', 'LEVELUP_V2S151C_ROOT'):
            with self.subTest(product=key), tempfile.TemporaryDirectory(dir=self.base) as name:
                root = Path(name)
                self.copy(Path(os.environ[key]), root)
                original = files(root)
                self.run_cli(root, 'install', previous=True)
                state = root / '.zibo-cpdlc-patch/state.json'
                before = json.loads(state.read_bytes())
                self.run_cli(root, 'check')
                self.run_cli(root, 'install')
                after = json.loads(state.read_bytes())
                self.assertEqual('1.3.11', after['packageVersion'])
                self.assertEqual(before['backupRelativePath'], after['backupRelativePath'])
                for item in after['files']:
                    backup = root / after['backupRelativePath'] / item['relativePath']
                    if item['originalSha256'] is not None:
                        self.assertEqual(original[item['relativePath']], backup.read_bytes())
                self.run_cli(root, 'verify')
                current = files(root)
                self.run_cli(root, 'install')
                self.assertEqual(current, files(root))
                self.run_cli(root, 'uninstall')
                self.assertEqual(original, files(root))

    def test_modified_published_modules_fail_closed(self):
        for module in ('SHARED', 'PROTOCOL', 'NATIVE', 'UI'):
            with self.subTest(module=module), tempfile.TemporaryDirectory(dir=self.base) as name:
                root = Path(name)
                self.copy(Path(os.environ['ZIBO_40535_ROOT']), root)
                self.run_cli(root, 'install', previous=True)
                p = root / FMS
                marker = ('-- BEGIN CPDLC PATCH DUAL ' + module + ' MODULE').encode()
                p.write_bytes(p.read_bytes().replace(marker, marker + b'\r\n-- foreign owned-body edit', 1))
                before = files(root)
                for action in ('install', 'uninstall'):
                    self.run_cli(root, action, success=False)
                    self.assertEqual(before, files(root))


class PublishedV137UpdateTests(PublishedV136UpdateTests):
    predecessor = "1.3.7"
    published_hash = "0bef47f486101004c79a26bc39b8f48628154a7f4b673887897f1cd037ff1029"


class PublishedV138UpdateTests(PublishedV136UpdateTests):
    predecessor = "1.3.8"
    published_hash = "36b3618d71fc9d5e1afff48a3853544192f1a5f428da3038bcd2ef1bf75ce811"


class PublishedV139UpdateTests(PublishedV136UpdateTests):
    predecessor = "1.3.9"
    published_hash = "335f3f5541f1978c2fa1c5450922af211a7e49f90455a39c22d99c0b021e40eb"


class PublishedV1310UpdateTests(PublishedV136UpdateTests):
    predecessor = "1.3.10"
    published_hash = "6f9443b7c6882b3815dccc042ad8d2856ea3eda5d0e8cf7618849045f1e57ca6"
