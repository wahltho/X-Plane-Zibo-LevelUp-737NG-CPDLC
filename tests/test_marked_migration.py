"""Exact predecessor replacement must preserve ordering and reject ambiguity."""
import hashlib
import unittest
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
