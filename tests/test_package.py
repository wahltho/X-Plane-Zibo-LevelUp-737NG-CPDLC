from __future__ import annotations

import json
import unittest
from pathlib import Path

from patchlib import sha256_path


REPOSITORY_ROOT = Path(__file__).resolve().parents[1]


class PackageContractTests(unittest.TestCase):
    def test_manifest_payload_integrity_and_target_closure(self) -> None:
        manifest = json.loads(
            (REPOSITORY_ROOT / "package-manifest.json").read_text(encoding="utf-8")
        )
        self.assertEqual(6, manifest["schemaVersion"])
        self.assertEqual("compatibilityPackage", manifest["packageType"])
        self.assertEqual("1.3.11", manifest["packageVersion"])
        self.assertEqual(
            ["zibo-737ng", "levelup-737ng"],
            manifest["supportedProducts"],
        )
        payloads = {item["path"]: item for item in manifest["payloads"]}
        targets = manifest["targets"]
        self.assertEqual(set(payloads), {target["payload"] for target in targets})
        self.assertEqual(60, len(targets))
        self.assertEqual("exact-text-replacements-v1", targets[0]["operation"])
        self.assertEqual(2, sum(target["operation"] == "exact-text-replacements-v1" for target in targets))
        self.assertEqual(1, len({target["relativePath"] for target in targets}))
        exact = json.loads((REPOSITORY_ROOT / targets[0]["payload"]).read_text(encoding="utf-8"))
        for replacement in exact["replacements"]:
            old, new = replacement["oldLines"], replacement["newLines"]
            inside = any(new[i:i + len(old)] == old for i in range(len(new) - len(old) + 1))
            self.assertFalse(inside, replacement["name"])
        for target in targets[1:]:
            if target["operation"] != "insert-marked-block-v1":
                continue
            block = json.loads((REPOSITORY_ROOT / target["payload"]).read_text(encoding="utf-8"))
            self.assertNotEqual(block["beginMarker"], block["endMarker"])
            self.assertNotIn(block["beginMarker"], block["contentLines"])
            self.assertNotIn(block["endMarker"], block["contentLines"])
            self.assertIn(block["position"], ("before", "after"))
        target_paths = {target["relativePath"] for target in targets}
        baselines = manifest["supportedBaselines"]
        self.assertEqual(
            {"zibo-4.05.35", "levelup-v2.s1.50"},
            {baseline["id"] for baseline in baselines},
        )
        fingerprints = set()
        for baseline in baselines:
            files = {item["relativePath"]: item for item in baseline["files"]}
            self.assertEqual(target_paths, set(files))
            fingerprint = tuple(
                sorted((relative, item["sourceSha256"]) for relative, item in files.items())
            )
            self.assertNotIn(fingerprint, fingerprints)
            fingerprints.add(fingerprint)
            for item in files.values():
                self.assertTrue(item["sourceSha256"] is None or len(item["sourceSha256"]) == 64)
                self.assertEqual(64, len(item["resultSha256"]))
        for relative, metadata in payloads.items():
            path = REPOSITORY_ROOT / relative
            self.assertTrue(path.is_file())
            self.assertEqual(metadata["size"], path.stat().st_size)
            self.assertEqual(metadata["sha256"], sha256_path(path))

        self.assertEqual(1, len(manifest["modules"]))
        module = manifest["modules"][0]
        self.assertEqual("cpdlc", module["moduleId"])
        self.assertEqual("optional", module["policy"])
        self.assertFalse(module["defaultEnabled"])
        self.assertEqual(payloads, {item["path"]: item for item in module["payloads"]})
        self.assertEqual(targets, [
            {key: value for key, value in target.items() if key != "sourceSha256"}
            for target in module["targets"]
        ])

        ownership = json.loads(
            (REPOSITORY_ROOT / "standalone-ownership.json").read_text(encoding="utf-8")
        )
        owned_markers = {
            (block["beginMarker"], block["endMarker"])
            for rule in ownership["policy"]["markerNamespaces"]
            for block in rule["blocks"]
        }
        for target in targets[1:]:
            if target["operation"] != "insert-marked-block-v1":
                continue
            block = json.loads((REPOSITORY_ROOT / target["payload"]).read_text(encoding="utf-8"))
            self.assertIn(
                (block["beginMarker"].strip(), block["endMarker"].strip()),
                owned_markers,
            )

    def test_product_routes_integrity_applicability_and_baseline_closure(self) -> None:
        root = json.loads((REPOSITORY_ROOT / "package-manifest.json").read_text())
        acfs = {f"737_{variant}NG.acf" for variant in ("60", "70", "80", "90", "9E")}
        fms = "plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua"
        self.assertEqual(set(root["supportedProducts"]), set(root["productManifests"]))
        for product, route in root["productManifests"].items():
            path = REPOSITORY_ROOT / route["path"]
            self.assertEqual(path.stat().st_size, route["size"])
            self.assertEqual(sha256_path(path), route["sha256"])
            selected = json.loads(path.read_text())
            self.assertEqual(3, selected["schemaVersion"])
            self.assertNotIn("productManifests", selected)
            for key in ("packageId", "packageVersion", "repositoryUrl"):
                self.assertEqual(root[key], selected[key])
            self.assertEqual([product], selected["supportedProducts"])
            self.assertEqual(1, len(selected["modules"]))
            self.assertEqual("cpdlc", selected["modules"][0]["moduleId"])
            targets = selected["targets"]
            expected = {fms} | (acfs | set(__import__("tools.datalink_sound", fromlist=["SOUND_PATHS"]).SOUND_PATHS) if product == "levelup-737ng" else set())
            self.assertEqual(expected, {target["relativePath"] for target in targets})
            self.assertEqual(77 if product == "levelup-737ng" else 60, len(targets))
            self.assertEqual(root["targets"], targets[:60])
            self.assertEqual(root["payloads"], selected["payloads"][:60])
            self.assertEqual(targets, [
                {key: value for key, value in target.items() if key != "sourceSha256"}
                for target in selected["modules"][0]["targets"]
            ])
            self.assertEqual(selected["payloads"], selected["modules"][0]["payloads"])
            self.assertEqual({target["payload"] for target in targets},
                             {item["path"] for item in selected["payloads"]})
            for item in selected["payloads"]:
                self.assertEqual(item["size"], (REPOSITORY_ROOT / item["path"]).stat().st_size)
                self.assertEqual(item["sha256"], sha256_path(REPOSITORY_ROOT / item["path"]))
            self.assertEqual(1, len(selected["supportedBaselines"]))
            for baseline in selected["supportedBaselines"]:
                self.assertEqual(expected, {item["relativePath"] for item in baseline["files"]})
                for item in baseline["files"]:
                    self.assertTrue(item["sourceSha256"] is None or len(item["sourceSha256"]) == 64)
                    self.assertEqual(64, len(item["resultSha256"]))
            if product == "levelup-737ng":
                self.assertEqual(expected - {fms}, set(selected["additiveTargets"]))
                self.assertEqual(12, len(selected["additiveTargets"]))
                self.assertEqual({"patches/LevelUp.upper-du-atc.json", "patches/LevelUp.upper-du-acars.json", *{f"patches/LevelUp.datalink-737_{v}NG.json" for v in ("60", "70", "80", "90", "9E")}, "patches/LevelUp.datalink-guids.json", "patches/CPDLC_Datalink.bank"},
                                 {target["payload"] for target in targets[60:]})
            else:
                self.assertNotIn("additiveTargets", selected)

    def test_release_inventory_and_bounded_acf_ownership(self) -> None:
        from tools.build_release import MODULE_PAYLOADS, PACKAGE_FILES

        root = json.loads((REPOSITORY_ROOT / "package-manifest.json").read_text())
        union = {item["path"] for item in root["payloads"]}
        for route in root["productManifests"].values():
            self.assertIn(route["path"], PACKAGE_FILES)
            selected = json.loads((REPOSITORY_ROOT / route["path"]).read_text())
            union.update(item["path"] for item in selected["payloads"])
        self.assertEqual(union, set(MODULE_PAYLOADS))
        self.assertEqual(69, len(MODULE_PAYLOADS))
        self.assertEqual(len(PACKAGE_FILES), len(set(PACKAGE_FILES)))
        self.assertFalse(any(path.endswith((".acf", ".png")) for path in PACKAGE_FILES))
        policy = json.loads((REPOSITORY_ROOT / "standalone-ownership.json").read_text())["policy"]
        acfs = {f"737_{variant}NG.acf" for variant in ("60", "70", "80", "90", "9E")}
        self.assertEqual(acfs | {"plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua"} | set(__import__("tools.datalink_sound", fromlist=["SOUND_PATHS"]).SOUND_PATHS),
                         set(policy["targetPaths"]))
        self.assertEqual({(relative, text) for relative in acfs for text in (
            "gen_rotary CPDLC PATCH ATC MSG", "IMAGE EICAS/atc_message",
            "gen_rotary CPDLC PATCH ACARS MSG", "IMAGE EICAS/acars_message")},
            {(item["relativePath"], item["text"]) for item in policy["signatures"] if not item["relativePath"].startswith("fmod/")})
        self.assertEqual([], policy["originalFiles"])
        self.assertEqual([], policy["resultFiles"])

    def test_repository_does_not_ship_complete_aircraft_targets(self) -> None:
        forbidden = {
            "B738.a_fms.lua",
            "B738.tablet.lua",
            "zibomod.xpl",
            "737_60NG.acf",
            "737_70NG.acf",
            "737_80NG.acf",
            "737_90NG.acf",
            "737_9ENG.acf",
            "atc_message.png",
            "atc_message-1.png",
        }
        shipped = {path.name for path in REPOSITORY_ROOT.rglob("*") if path.is_file()}
        self.assertTrue(forbidden.isdisjoint(shipped))


if __name__ == "__main__":
    unittest.main()
