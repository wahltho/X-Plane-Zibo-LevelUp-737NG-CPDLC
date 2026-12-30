"""Original-aircraft, published-predecessor lifecycle checks for the ATC cue."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import z_Install as installer
from patchlib import PatchError, load_json, remove_marked_block_insertion

ROOT = Path(__file__).resolve().parents[1]
FMS = "plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua"
ACFS = installer.LEVELUP_ACFS


def files(root):
    return {path.relative_to(root).as_posix(): path.read_bytes() for path in root.rglob("*") if path.is_file()}


class UpperDuLifecycleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        names = ("ZIBO_40535_ROOT", "LEVELUP_V2S151C_ROOT")
        if any(not os.environ.get(name) for name in names):
            raise unittest.SkipTest("Set original Zibo .35 and LevelUp .51C roots")
        cls.roots = [Path(os.environ[name]) for name in names]
        cls.archive = ROOT / "dist/X-Plane-Zibo-LevelUp-737NG-CPDLC-v1.3.2.zip"
        if hashlib.sha256(cls.archive.read_bytes()).hexdigest() != "86781529cca2f551d9762ae5314a6626117e11ebe7704028006e75175f4c535e":
            raise AssertionError("Published 1.3.2 predecessor archive changed")
        cls.old = tempfile.TemporaryDirectory(prefix="cpdlc-132-original-")
        cls.addClassCleanup(cls.old.cleanup)
        with zipfile.ZipFile(cls.archive) as bundle:
            bundle.extractall(cls.old.name)
        cls.previous = next(Path(cls.old.name).rglob("z_Install.py"))

    def copy(self, source, root):
        paths = [FMS] + [path.name for path in source.glob("*.acf")]
        if (source / ACFS[0]).exists():
            paths.extend(installer.SOUND_PATHS[:-1])
        paths += [relative for relative in installer.ATC_IMAGES + installer.ACARS_IMAGES
                  if (source / relative).is_file()]
        for relative in paths:
            destination = root / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source / relative, destination)
        (root / "custom-options.cfg").write_text("preserve user settings\n")

    def run_cli(self, root, action, previous=False, success=True):
        command = self.previous if previous else ROOT / "z_Install.py"
        result = subprocess.run([sys.executable, str(command), action, "--aircraft-root", str(root)],
            capture_output=True, text=True, timeout=180)
        self.assertEqual(0 if success else 1, result.returncode, result.stdout + result.stderr)
        return result

    def assert_cues(self, root, count):
        for name in ACFS:
            lines = (root / name).read_text().splitlines()
            for signal in ("atc", "acars"):
                self.assertEqual(count, sum(line.strip() == f"IMAGE EICAS/{signal}_message" for line in lines), name)
                self.assertEqual(count, sum(line.strip() == f"SHOW_EQUAL 1.000000 laminar/B738/{signal}_message" for line in lines), name)

    def test_published_update_then_uninstall_exact_originals(self):
        for source in self.roots:
            with self.subTest(source=source), tempfile.TemporaryDirectory(prefix="cpdlc-atc-update-") as name:
                root = Path(name)
                self.copy(source, root)
                original = files(root)
                self.run_cli(root, "install", previous=True)
                state_path = root / ".zibo-cpdlc-patch/state.json"
                previous = json.loads(state_path.read_bytes())
                old_lua = (root / FMS).read_bytes()
                self.run_cli(root, "check")
                self.run_cli(root, "install")
                self.run_cli(root, "verify")
                self.run_cli(root, "install")
                state = json.loads(state_path.read_bytes())
                self.assertEqual(previous["backupRelativePath"], state["backupRelativePath"])
                self.assertEqual("1.3.11", state["packageVersion"])
                current_lua = (root / FMS).read_bytes()
                manifest = installer._load_manifest(root)
                targets = installer._targets_by_path(manifest)[FMS]
                self.assertEqual(installer._apply_pipeline(original[FMS], targets), current_lua,
                                 "Upgrade equals the fresh candidate")
                modules = [t for t in targets if t["payload"].endswith(
                    (".dual-shared.json", ".dual-protocol.json", ".dual-ui.json", ".dual-native.json"))]
                self.assertCountEqual(
                    ["shared", "protocol", "ui", "native"],
                    [Path(t["payload"]).stem.rsplit("-", 1)[-1] for t in modules])
                self.assertNotEqual(old_lua, current_lua)
                self.assertEqual(installer._apply_pipeline(old_lua, modules), current_lua,
                                 "Only the four published module replacements may change Lua")
                for t in reversed(modules):
                    spec = load_json(ROOT / t["payload"])
                    old_lua = remove_marked_block_insertion(old_lua, spec)
                    current_lua = remove_marked_block_insertion(current_lua, spec)
                self.assertEqual(old_lua, current_lua, "Every byte outside the four modules is preserved")
                levelup = (root / ACFS[0]).exists()
                expected = {FMS} | (set(ACFS + installer.SOUND_PATHS) if levelup else set())
                self.assertEqual(expected, {item["relativePath"] for item in state["files"]})
                for item in state["files"]:
                    backup = root / state["backupRelativePath"] / item["relativePath"]
                    if item["relativePath"] == installer.SOUND_PATHS[-1]:
                        self.assertIsNone(item["originalSha256"])
                        self.assertFalse(backup.exists())
                        continue
                    self.assertEqual(original[item["relativePath"]], backup.read_bytes())
                if levelup:
                    self.assert_cues(root, 1)
                else:
                    self.assertFalse(any((root / acf).exists() for acf in ACFS))
                self.run_cli(root, "uninstall")
                self.assertEqual(original, files(root))

    def test_fresh_install_foreign_edit_retained_on_uninstall(self):
        for source in self.roots[1:]:
            with self.subTest(source=source), tempfile.TemporaryDirectory(prefix="cpdlc-atc-fresh-") as name:
                root = Path(name)
                self.copy(source, root)
                original = files(root)
                self.run_cli(root, "install")
                extra = b"\nP acf/_unrelated_option 1\n"
                for acf in ACFS:
                    with (root / acf).open("ab") as stream:
                        stream.write(extra)
                    original[acf] += extra
                self.run_cli(root, "verify")
                self.run_cli(root, "uninstall")
                self.assertEqual(original, files(root))

    def test_foreign_or_modified_consumer_never_adopted(self):
        for prior in (False, True):
            for kind in ("foreign", "modified", "duplicate"):
                with self.subTest(prior=prior, kind=kind), tempfile.TemporaryDirectory(prefix="cpdlc-atc-denied-") as name:
                    root = Path(name)
                    self.copy(self.roots[-1], root)
                    if prior:
                        self.run_cli(root, "install", previous=True)
                    if kind != "foreign":
                        self.run_cli(root, "install")
                    acf = root / ACFS[-1]
                    data = acf.read_bytes()
                    if kind == "modified":
                        data = data.replace(b"gen_rotary CPDLC PATCH ATC MSG", b"gen_rotary CHANGED ATC MSG")
                    else:
                        data += b"\n  IMAGE EICAS/atc_message\n"
                    acf.write_bytes(data)
                    before = files(root)
                    self.run_cli(root, "install", success=False)
                    self.assertEqual(before, files(root), "All aircraft/state/backup bytes unchanged")

    def test_additive_target_update_rolls_back_after_midwrite_failure(self):
        with tempfile.TemporaryDirectory(prefix="cpdlc-atc-rollback-") as name:
            root = Path(name).resolve()
            self.copy(self.roots[-1], root)
            self.run_cli(root, "install", previous=True)
            before = files(root)
            manifest = installer._load_manifest(root)
            replace = installer.owned_replace
            calls = 0

            def fail_once(source, destination):
                nonlocal calls
                if Path(destination).suffix == ".acf":
                    calls += 1
                    if calls == 3:
                        raise OSError("Injected ACF update write failure")
                return replace(source, destination)

            with patch.object(installer, "owned_replace", side_effect=fail_once):
                with self.assertRaisesRegex(OSError, "Injected"):
                    installer.command_install(root, manifest)
            self.assertEqual(before, files(root), "Rollback includes newly introduced original backups")

    def test_missing_variant_and_missing_assets_fail_before_mutation(self):
        for relative in (ACFS[2], installer.ATC_IMAGES[1]):
            with self.subTest(relative=relative), tempfile.TemporaryDirectory(prefix="cpdlc-atc-missing-") as name:
                root = Path(name)
                self.copy(self.roots[-1], root)
                (root / relative).unlink()
                before = files(root)
                self.run_cli(root, "install", success=False)
                self.assertEqual(before, files(root))

    def test_candidate_receipt_cannot_omit_an_installed_acf(self):
        with tempfile.TemporaryDirectory(prefix="cpdlc-atc-receipt-") as name:
            root = Path(name)
            self.copy(self.roots[-1], root)
            self.run_cli(root, "install")
            path = root / ".zibo-cpdlc-patch/state.json"
            state = json.loads(path.read_bytes())
            state["files"] = [item for item in state["files"] if item["relativePath"] != ACFS[2]]
            path.write_text(json.dumps(state))
            before = files(root)
            for action in ("verify", "install", "uninstall"):
                self.run_cli(root, action, success=False)
                self.assertEqual(before, files(root))

    def test_current_installer_uninstalls_untouched_published_132(self):
        with tempfile.TemporaryDirectory(prefix="cpdlc-atc-old-uninstall-") as name:
            root = Path(name)
            self.copy(self.roots[-1], root)
            original = files(root)
            self.run_cli(root, "install", previous=True)
            self.run_cli(root, "uninstall")
            self.assertEqual(original, files(root))

    def test_additive_target_update_rolls_back_on_receipt_publication_failure(self):
        with tempfile.TemporaryDirectory(prefix="cpdlc-atc-receipt-fault-") as name:
            root = Path(name).resolve()
            self.copy(self.roots[-1], root)
            self.run_cli(root, "install", previous=True)
            before = files(root)
            manifest = installer._load_manifest(root)
            replace = installer.owned_replace

            def fail_receipt(source, destination):
                if Path(destination) == root / ".zibo-cpdlc-patch/state.json":
                    raise OSError("Injected receipt publication failure")
                return replace(source, destination)

            with patch.object(installer, "owned_replace", side_effect=fail_receipt):
                with self.assertRaisesRegex(OSError, "Injected receipt"):
                    installer.command_install(root, manifest)
            self.assertEqual(before, files(root))

    def test_corrupt_declared_product_manifest_has_no_fallback(self):
        with tempfile.TemporaryDirectory(prefix="cpdlc-atc-route-") as name:
            root = Path(name)
            self.copy(self.roots[-1], root)
            original = installer.load_json

            def corrupt(path):
                data = original(path)
                if Path(path) == installer.MANIFEST_PATH:
                    data["productManifests"]["levelup-737ng"]["sha256"] = "0" * 64
                return data

            with patch.object(installer, "load_json", side_effect=corrupt):
                with self.assertRaisesRegex(PatchError, "integrity"):
                    installer._load_manifest(root)


if __name__ == "__main__":
    unittest.main()
