"""The local test-input collector must not alter an aircraft or hide conflicts."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
FMS = "plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua"


class StartupCaptureTests(unittest.TestCase):
    def invoke(self, aircraft, output, product="zibo-737ng"):
        return subprocess.run([
            sys.executable, str(ROOT / "tools/capture_startup_fixture.py"),
            "--aircraft-root", str(aircraft), "--product", product,
            "--output", str(output),
        ], capture_output=True, text=True, timeout=30)

    def make_plane(self, parent, module=b"return 123\n"):
        aircraft = parent / "aircraft"
        source = aircraft / FMS
        source.parent.mkdir(parents=True)
        source.write_bytes(b'dofile("module.lua")\n')
        source.with_name("module.lua").write_bytes(module)
        return aircraft

    def test_hashes_resources_and_conflicting_group_inputs(self):
        with tempfile.TemporaryDirectory() as name:
            parent = Path(name)
            aircraft = self.make_plane(parent)
            output = parent / "fixtures"
            result = self.invoke(aircraft, output)
            self.assertEqual(0, result.returncode, result.stderr)
            resources = json.loads((output / "resources.json").read_text())
            source = (aircraft / FMS).read_bytes()
            self.assertEqual(source, (output / "zibo-737ng.lua").read_bytes())
            receipt = json.loads((output / "zibo-737ng.json").read_text())
            self.assertEqual(hashlib.sha256(source).hexdigest(), receipt["hash"])
            item = resources["module.lua"]
            self.assertEqual(hashlib.sha256(Path(item["path"]).read_bytes()).hexdigest(), item["sha256"])
            saved = {str(p.relative_to(output)): p.read_bytes() for p in output.rglob("*") if p.is_file()}
            (aircraft / FMS).with_name("module.lua").write_bytes(b"return 456\n")
            result = self.invoke(aircraft, output, "levelup-737ng")
            self.assertNotEqual(0, result.returncode)
            self.assertIn("Conflicting group resource", result.stderr)
            self.assertEqual(saved, {str(p.relative_to(output)): p.read_bytes() for p in output.rglob("*") if p.is_file()})

    def test_output_must_not_write_to_aircraft_or_repository(self):
        with tempfile.TemporaryDirectory() as name:
            aircraft = self.make_plane(Path(name))
            for output in (aircraft, aircraft / "capture", ROOT / "test-capture-forbidden"):
                result = self.invoke(aircraft, output)
                self.assertEqual(2, result.returncode, result.stderr)
                self.assertIn("output must be outside", result.stderr)
            self.assertEqual({FMS, str(Path(FMS).with_name("module.lua"))},
                             {str(p.relative_to(aircraft)) for p in aircraft.rglob("*") if p.is_file()})

    def test_resource_cannot_leave_aircraft_through_path_or_symlink(self):
        with tempfile.TemporaryDirectory() as name:
            parent = Path(name)
            aircraft = self.make_plane(parent)
            outside = parent / "outside.lua"
            outside.write_text("return 42\n")
            link = (aircraft / FMS).with_name("module.lua")
            link.unlink()
            link.symlink_to(outside)
            output = parent / "fixtures"
            result = self.invoke(aircraft, output)
            self.assertNotEqual(0, result.returncode)
            self.assertIn("leaves the aircraft", result.stderr)
            self.assertFalse(output.exists())


if __name__ == "__main__":
    unittest.main()
