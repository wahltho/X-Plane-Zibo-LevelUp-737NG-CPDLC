"""Exact predecessor replacement must preserve ordering and reject ambiguity."""
import hashlib
import json
from pathlib import Path
import unittest
import zipfile
from patchlib import PatchError, apply_marked_block_insertion, remove_marked_block_insertion


class MarkedMigrationTests(unittest.TestCase):
    spec = {"format": "insert-marked-block-v1", "name": "shared", "beginMarker": "-- BEGIN",
            "endMarker": "-- END", "contentLines": ["register()", "shared = {}"],
            "legacyLines": ["-- BEGIN", "shared = {}", "-- END"],
            "anchorLines": ["anchor"], "position": "before"}
    old = "-- BEGIN\nshared = {}\n-- END"
    new = "-- BEGIN\nregister()\nshared = {}\n-- END"

    def test_known_predecessor_replaced_in_place_and_repeat(self):
        for eol in ("\n", "\r\n"):
            for trailing in ("", eol):
                with self.subTest(eol=repr(eol), trailing=bool(trailing)):
                    before = ("unrelated\n" + self.old + "\ndependent()\nanchor").replace("\n", eol) + trailing
                    wanted = before.replace(self.old.replace("\n", eol), self.new.replace("\n", eol)).encode()
                    updated = apply_marked_block_insertion(before.encode(), self.spec)
                    self.assertEqual(wanted, updated)
                    self.assertEqual(updated, apply_marked_block_insertion(updated, self.spec))

    def test_known_in_place_migration_does_not_need_fresh_install_anchor(self):
        self.assertEqual(self.new.encode(), apply_marked_block_insertion(self.old.encode(), self.spec))

    def test_unknown_partial_and_mixed_blocks_rejected_without_mutation(self):
        for text in (self.old + "\n" + self.new, self.old + "\n" + self.old,
                     self.old + "\n-- BEGIN", self.old + "\n-- END",
                     self.new + "\n-- BEGIN", self.new + "\n-- END",
                     self.old.replace("shared = {}", "shared = unknown"),
                     self.old.replace("-- END", "")):
            for operation in (apply_marked_block_insertion, remove_marked_block_insertion):
                with self.subTest(text=text, operation=operation.__name__):
                    with self.assertRaises(PatchError):
                        operation((text + "\nanchor").encode(), self.spec)

    def test_remove_known_old_or_new_preserves_neighbors(self):
        for block in (self.old, self.new):
            self.assertEqual(b"before\nafter\n", remove_marked_block_insertion(
                ("before\n" + block + "\nafter\n").encode(), self.spec))


class HashedMarkedMigrationTests(MarkedMigrationTests):
    spec = {key: value for key, value in MarkedMigrationTests.spec.items() if key != "legacyLines"}
    spec["predecessorBlockSha256"] = [hashlib.sha256((MarkedMigrationTests.old + "\n").encode()).hexdigest()]

    def test_bad_metadata_rejected_even_for_current_or_absent_block(self):
        for value in (None, "0" * 64, [None], ["x" * 64], ["0" * 63], ["A" * 64]):
            for block in (self.new, "anchor"):
                for operation in (apply_marked_block_insertion, remove_marked_block_insertion):
                    with self.subTest(value=value, operation=operation.__name__):
                        with self.assertRaises(PatchError):
                            operation(block.encode(), dict(self.spec, predecessorBlockSha256=value))


class PublishedUiMigrationTests(unittest.TestCase):
    def test_exact_published_132_ui_updates_but_drift_and_duplicates_do_not(self):
        root = Path(__file__).resolve().parents[1]
        archive = root / "dist/X-Plane-Zibo-LevelUp-737NG-CPDLC-v1.3.2.zip"
        self.assertEqual("86781529cca2f551d9762ae5314a6626117e11ebe7704028006e75175f4c535e",
                         hashlib.sha256(archive.read_bytes()).hexdigest())
        relative = "patches/B738.a_fms.lua.dual-ui.json"
        with zipfile.ZipFile(archive) as bundle:
            member = next(name for name in bundle.namelist()
                          if name.endswith("/" + relative) and "/modules/" not in name)
            old = json.loads(bundle.read(member))
        current = json.loads((root / relative).read_bytes())

        def block(spec):
            return "\n".join([spec["beginMarker"], *spec["contentLines"], spec["endMarker"]]) + "\n"

        old_block, new_block = block(old), block(current)
        self.assertIn(hashlib.sha256(old_block.encode()).hexdigest(), current["predecessorBlockSha256"])
        for eol in ("\n", "\r\n"):
            before = ("unrelated before\n" + old_block + "unrelated after\n").replace("\n", eol).encode()
            wanted = ("unrelated before\n" + new_block + "unrelated after\n").replace("\n", eol).encode()
            updated = apply_marked_block_insertion(before, current)
            self.assertEqual(wanted, updated)
            self.assertEqual(updated, apply_marked_block_insertion(updated, current))
            self.assertEqual(remove_marked_block_insertion(before, current),
                             remove_marked_block_insertion(updated, current))
            for bad in (old_block.replace("local H =", "local H_CHANGED =", 1),
                        old_block + old_block, old_block.replace(old["endMarker"], "", 1)):
                for operation in (apply_marked_block_insertion, remove_marked_block_insertion):
                    with self.subTest(eol=repr(eol), operation=operation.__name__, bad=bad[:60]):
                        with self.assertRaises(PatchError):
                            operation(bad.replace("\n", eol).encode(), current)
