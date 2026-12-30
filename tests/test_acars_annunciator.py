"""Native ACARS contract, published-1.3.3 migration and fail-closed ownership."""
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

from patchlib import PatchError, apply_operation, remove_operation, split_text_bytes
from tools.make_patch_payloads import make_levelup_acars_patch
import z_Install as installer

ROOT = Path(__file__).resolve().parents[1]
FMS = "plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua"
ACARS = "patches/LevelUp.upper-du-acars.json"
PUBLISHED_133 = "465fc2b7c392a850b9563b36759429196ed8ed0bb153a47a8b2de2fc4ca2a5aa"


def snapshot(root):
    return {p.relative_to(root).as_posix(): (p.read_bytes(), p.stat().st_mtime_ns,
            p.stat().st_mode) for p in root.rglob("*") if p.is_file()}


class AcarsContractTests(unittest.TestCase):
    def test_native_contract_and_both_consumers_on_every_supported_variant(self):
        if not all(os.environ.get(k) for k in ("ZIBO_40535_ROOT", "LEVELUP_V2S151C_ROOT")):
            self.skipTest("Set preserved Zibo .35 and LevelUp S1.51C roots")
        zibo = Path(os.environ["ZIBO_40535_ROOT"])
        levelup = Path(os.environ["LEVELUP_V2S151C_ROOT"])
        native, _, _ = split_text_bytes((zibo / "b738.acf").read_bytes())
        start = native.index("gen_rotary ACARS MSG")
        expected = ["gen_rotary CPDLC PATCH ACARS MSG"] + native[start + 1:start + 21]
        spec = json.loads((ROOT / ACARS).read_bytes())
        self.assertEqual(expected, spec["replacements"][0]["newLines"][1:22])
        manifest = installer._load_manifest(levelup)
        for acf in installer.LEVELUP_ACFS:
            source = (levelup / acf).read_bytes()
            self.assertEqual(spec, make_levelup_acars_patch(native, source.decode().splitlines()))
            for eol in (b"\n", b"\r\n"):
                original = eol.join(source.splitlines()) + eol
                targets = installer._targets_by_path(manifest)[acf]
                patched = installer._apply_pipeline(original, targets)
                self.assertEqual(patched, installer._apply_pipeline(patched, targets))
                self.assertEqual(original, installer._remove_pipeline(patched, targets))
                depth = 0
                for line in patched.decode().splitlines():
                    if line.startswith("gen_rotary CPDLC PATCH "):
                        self.assertEqual(0, depth, "Message instruments must be top-level siblings")
                    if line.strip().startswith("GROUP "): depth += 1
                    elif line.strip() == "END_GROUP": depth -= 1
                self.assertEqual(0, depth)
                self.assertEqual(1, patched.count(b"IMAGE EICAS/acars_message"))
                self.assertEqual(1, patched.count(b"IMAGE EICAS/atc_message"))
                lines = patched.decode().splitlines()
                acars = lines.index("gen_rotary CPDLC PATCH ACARS MSG")
                panel_end = lines.index("PANEL_3D_END")
                self.assertEqual(expected + [""], lines[acars:panel_end],
                    "ACARS must draw after all existing panel instruments")

    def test_ambiguous_partial_and_modified_acars_blocks_block(self):
        spec = json.loads((ROOT / ACARS).read_bytes())
        old, new = (spec["replacements"][0][k] for k in ("oldLines", "newLines"))
        for lines in (old + old, new + new,
                      [s.replace("BUS_SRC 3", "BUS_SRC 2") for s in new], new[:12] + new[13:]):
            data = ("\n".join(lines) + "\n").encode()
            for operation in (apply_operation, remove_operation):
                with self.subTest(operation=operation.__name__, lines=len(lines)):
                    with self.assertRaises(PatchError): operation(data, spec["format"], spec)


class Published133AcarsLifecycleTests(unittest.TestCase):
    predecessor = "1.3.3"
    predecessor_hash = PUBLISHED_133
    @classmethod
    def setUpClass(cls):
        if not all(os.environ.get(k) for k in ("ZIBO_40535_ROOT", "LEVELUP_V2S151C_ROOT")):
            raise unittest.SkipTest("Set preserved Zibo .35 and LevelUp S1.51C roots")
        cls.roots = [Path(os.environ[k]) for k in ("ZIBO_40535_ROOT", "LEVELUP_V2S151C_ROOT")]
        archive = ROOT / f"dist/X-Plane-Zibo-LevelUp-737NG-CPDLC-v{cls.predecessor}.zip"
        if hashlib.sha256(archive.read_bytes()).hexdigest() != cls.predecessor_hash:
            raise AssertionError(f"Published {cls.predecessor} bytes changed")
        cls.old = tempfile.TemporaryDirectory(prefix="cpdlc-published-133-")
        with zipfile.ZipFile(archive) as bundle: bundle.extractall(cls.old.name)
        cls.previous = next(Path(cls.old.name).glob("*/z_Install.py"))

    @classmethod
    def tearDownClass(cls): cls.old.cleanup()

    def copy(self, source, root):
        paths = [FMS] + [p.name for p in source.glob("*.acf")]
        if (source / installer.LEVELUP_ACFS[0]).exists():
            paths += list(installer.SOUND_PATHS[:-1])
        paths += [p.relative_to(source).as_posix() for p in (source / "cockpit_3d/generic/EICAS").glob("*message*.png")]
        for relative in paths:
            dst = root / relative; dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source / relative, dst)
        (root / "custom-options.cfg").write_text("preserve customer settings\n")

    def cli(self, root, action, previous=False, success=True):
        result = subprocess.run([sys.executable, str(self.previous if previous else ROOT / "z_Install.py"),
            action, "--aircraft-root", str(root)], capture_output=True, text=True, timeout=180)
        self.assertEqual(0 if success else 1, result.returncode, result.stdout + result.stderr)

    def test_fresh_and_published_update_preserve_originals_and_foreign_edits(self):
        for source in self.roots:
            for previous in (False, True):
                with self.subTest(source=source.name, previous=previous), tempfile.TemporaryDirectory() as name:
                    root = Path(name); self.copy(source, root)
                    originals = {p: v[0] for p, v in snapshot(root).items()}
                    state_path = root / ".zibo-cpdlc-patch/state.json"
                    prior = None
                    if previous:
                        self.cli(root, "install", previous=True)
                        prior = json.loads(state_path.read_bytes())
                        old_fms = (root / FMS).read_bytes()
                    self.cli(root, "install"); self.cli(root, "verify"); self.cli(root, "install")
                    state = json.loads(state_path.read_bytes())
                    self.assertEqual("1.3.11", state["packageVersion"])
                    expected = {FMS}
                    if (root / installer.LEVELUP_ACFS[0]).exists():
                        expected.update(installer.LEVELUP_ACFS + installer.SOUND_PATHS)
                    self.assertEqual(expected, {item["relativePath"] for item in state["files"]})
                    if prior:
                        self.assertEqual(prior["backupRelativePath"], state["backupRelativePath"])
                        new_fms = (root / FMS).read_bytes()
                        targets = installer._targets_by_path(installer._load_manifest(root))[FMS]
                        modules = [t for t in targets if t["payload"].endswith(
                            (".dual-shared.json", ".dual-protocol.json", ".dual-ui.json", ".dual-native.json"))]
                        self.assertCountEqual(
                            ["shared", "protocol", "ui", "native"],
                            [Path(t["payload"]).stem.rsplit("-", 1)[-1] for t in modules])
                        self.assertEqual(installer._apply_pipeline(old_fms, modules), new_fms,
                                         "Only the four published module replacements may change Lua")
                        self.assertEqual(installer._apply_pipeline(originals[FMS], targets), new_fms,
                                         "Upgrade must equal a fresh installation")
                    for item in state["files"]:
                        if item["originalSha256"] is None:
                            self.assertNotIn(item["relativePath"], originals)
                            self.assertFalse((root / state["backupRelativePath"] / item["relativePath"]).exists())
                            continue
                        self.assertEqual(originals[item["relativePath"]],
                            (root / state["backupRelativePath"] / item["relativePath"]).read_bytes())
                    for acf in installer.LEVELUP_ACFS:
                        if acf in originals:
                            text = (root / acf).read_bytes()
                            self.assertEqual(1, text.count(b"IMAGE EICAS/acars_message"))
                            extra = b"\nP acf/_unrelated_option 1\n"
                            with (root / acf).open("ab") as stream: stream.write(extra)
                            originals[acf] += extra
                    self.cli(root, "uninstall")
                    self.assertEqual(originals, {p: v[0] for p, v in snapshot(root).items()})

    def test_acars_tampering_and_missing_artwork_block_without_writes(self):
        for kind in ("foreign", "modified", "duplicate", "missing-image"):
            with self.subTest(kind=kind), tempfile.TemporaryDirectory() as name:
                root = Path(name); self.copy(self.roots[1], root)
                if kind not in ("foreign", "missing-image"): self.cli(root, "install")
                path = root / installer.LEVELUP_ACFS[-1]
                if kind == "missing-image": (root / installer.ACARS_IMAGES[1]).unlink()
                elif kind == "modified":
                    path.write_bytes(path.read_bytes().replace(b"laminar/B738/acars_message", b"foreign/B738/acars_message"))
                else:
                    with path.open("ab") as stream: stream.write(b"\n  IMAGE EICAS/acars_message\n")
                before = snapshot(root)
                self.cli(root, "install", success=False)
                self.assertEqual(before, snapshot(root), "File bytes, mtimes and modes must be unchanged")

    def test_current_installer_removes_untouched_published_133(self):
        for source in self.roots:
            with self.subTest(source=source.name), tempfile.TemporaryDirectory() as name:
                root = Path(name); self.copy(source, root)
                original = {p: v[0] for p, v in snapshot(root).items()}
                self.cli(root, "install", previous=True)
                self.cli(root, "uninstall")
                self.assertEqual(original, {p: v[0] for p, v in snapshot(root).items()})


class Published134SoundLifecycleTests(Published133AcarsLifecycleTests):
    """The immediately preceding real public ACARS package, not a local build."""
    predecessor = "1.3.4"
    predecessor_hash = "1c4a1e18747a504e0b48b21068753f292bd0476ba1d46b3f46c28ffafe664614"


if __name__ == "__main__": unittest.main()
