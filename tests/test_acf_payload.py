"""Definitions only; execute after the parent coordinates the final source."""

from __future__ import annotations

import json
import os
import unittest
from pathlib import Path

from patchlib import PatchError, apply_operation, remove_operation, sha256_bytes, split_text_bytes
from tools.make_patch_payloads import LEVELUP_ACFS, make_levelup_acf_patch, verify_atc_images


ROOT = Path(__file__).resolve().parents[1]
PAYLOAD = ROOT / "patches/LevelUp.upper-du-atc.json"
OWNED_NAME = "gen_rotary CPDLC PATCH ATC MSG"
NATIVE_ATC = [
    OWNED_NAME,
    "  POS 1357.000000 -40.000000",
    "  IMAGE EICAS/atc_message",
    "  DATAREF ",
    "  SHOW_EQUAL 1.000000 laminar/B738/atc_message",
    "  LOCKED",
    "  LIGHT_MODE GLASS_AUTO",
    "  LIGHT_RHEOSTAT 4",
    "  BUS_SRC 3",
    "  KEY_FRAME 0.000000 0.000000 1.000000",
    "  KEY_FRAME 1.000000 14.000000",
    "  DIGITS 1",
    "  ROTARY_TYPE NO_CLICK",
    "  CLICK_RADIUS 10.000000",
    "  CLICK_RADIUS_DY 0.000000",
    "  OFFSET 0.000000",
    "  STEP1 1.000000",
    "  STEP2 1.000000",
    "  CURSOR DEFAULT",
    "  CLICK_DX 0",
    "  CLICK_DY 0",
]


class AcfPayloadTests(unittest.TestCase):
    def setUp(self) -> None:
        self.spec = json.loads(PAYLOAD.read_text())
        self.replacement = self.spec["replacements"][0]
        self.old = self.replacement["oldLines"]
        self.new = self.replacement["newLines"]

    def test_exact_native_instrument_and_group_boundary(self) -> None:
        self.assertEqual("exact-text-replacements-v1", self.spec["format"])
        self.assertEqual(1, len(self.spec["replacements"]))
        self.assertEqual("      gen_LED fuel TOTAL", self.old[0])
        self.assertEqual(["    END_GROUP", "  END_GROUP", "END_GROUP", "GROUP Lower DU"], self.old[-4:])
        self.assertEqual(self.old[:-1] + NATIVE_ATC + ["", "GROUP Lower DU"], self.new)
        self.assertFalse(any("--" in line or "acars" in line.lower() for line in self.new))
        self.assertFalse(any(self.new[i:i + len(self.old)] == self.old
                             for i in range(len(self.new) - len(self.old) + 1)))

    def test_roundtrip_idempotence_and_companion_preservation(self) -> None:
        for eol in ("\n", "\r\n"):
            for final_eol in (False, True):
                with self.subTest(eol=repr(eol), final_eol=final_eol):
                    before, after = ["I", "COMPANION BEFORE"], ["COMPANION AFTER", "END_GROUP"]
                    source = (eol.join(before + self.old + after) + (eol if final_eol else "")).encode()
                    expected = (eol.join(before + self.new + after) + (eol if final_eol else "")).encode()
                    result = apply_operation(source, self.spec["format"], self.spec)
                    self.assertEqual(expected, result)
                    self.assertEqual(result, apply_operation(result, self.spec["format"], self.spec))
                    self.assertEqual(source, remove_operation(result, self.spec["format"], self.spec))

    def test_ambiguous_partial_and_modified_instrument_fail_closed(self) -> None:
        for lines in (self.old + self.old, self.new + self.new,
                      self.new[:-3] + self.new[-2:],
                      [line.replace("  BUS_SRC 3", "  BUS_SRC 2") for line in self.new]):
            with self.subTest(lines=len(lines)):
                with self.assertRaises(PatchError):
                    apply_operation(("\n".join(lines) + "\n").encode(), self.spec["format"], self.spec)

    def test_generator_requires_exact_eicas_closure(self) -> None:
        zibo = ["gen_rotary ATC MSG"] + NATIVE_ATC[1:]
        self.assertEqual(self.spec, make_levelup_acf_patch(zibo, self.old))
        for lines in (self.old + self.old, self.old[:-2] + self.old[-1:],
                      [line.replace("END_GROUP", "GROUP_OPEN") for line in self.old]):
            with self.assertRaises(RuntimeError):
                make_levelup_acf_patch(zibo, lines)


class CompleteAircraftAcfPayloadTests(unittest.TestCase):
    def test_all_variants_match_native_reference_and_roundtrip(self) -> None:
        zibo_root = os.environ.get("ZIBO_40535_ROOT")
        if not zibo_root:
            self.skipTest("ZIBO_40535_ROOT required for native ACF comparison")
        roots = [(os.environ.get(name), identifier) for name, identifier in (
            ("LEVELUP_V2S150_ROOT", "levelup-v2.s1.50"),
            ("LEVELUP_V2S151C_ROOT", None),
        ) if os.environ.get(name)]
        if not roots:
            self.skipTest("A complete LevelUp fixture root is required")
        spec = json.loads(PAYLOAD.read_text())
        zibo_lines, _, _ = split_text_bytes((Path(zibo_root) / "b738.acf").read_bytes())
        baseline = json.loads((ROOT / "package-manifest.levelup.json").read_text())["supportedBaselines"][0]
        fingerprints = {item["relativePath"]: item for item in baseline["files"]}
        verify_atc_images(Path(zibo_root), Path(zibo_root))
        for root, identifier in roots:
            verify_atc_images(Path(root), Path(zibo_root))
            for relative in LEVELUP_ACFS:
                with self.subTest(root=root, variant=relative):
                    source = (Path(root) / relative).read_bytes()
                    lines, _, _ = split_text_bytes(source)
                    self.assertEqual(spec, make_levelup_acf_patch(zibo_lines, lines))
                    result = apply_operation(source, spec["format"], spec)
                    self.assertEqual(1, result.count(OWNED_NAME.encode()))
                    self.assertEqual(source, remove_operation(result, spec["format"], spec))
                    self.assertEqual(result, apply_operation(result, spec["format"], spec))
                    if identifier == baseline["id"]:
                        self.assertEqual(fingerprints[relative]["sourceSha256"], sha256_bytes(source))
                        acars = json.loads((ROOT / "patches/LevelUp.upper-du-acars.json").read_bytes())
                        complete = apply_operation(result, acars["format"], acars)
                        self.assertEqual(fingerprints[relative]["resultSha256"], sha256_bytes(complete))


if __name__ == "__main__":
    unittest.main()
