"""Whole installed FMS + real XLua namespace. No OEM code is stored here.

Run with CPDLC_STARTUP_REQUIRED=1 to require all baseline/group/resource inputs.
The SDK boundary is a fixture; actual FMC INIT/reset is exercised, but
flight_start, physics and live Hoppie are not run.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

from patchlib import apply_operation, load_json
from tests.lua_runtime import require_lua51

ROOT = Path(__file__).resolve().parents[1]
FMS = "plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua"
INIT_SHA = "1c9b05c28b91075bd5dc35326b21e8259e1ec4d89179b32369b6788c2afa5aa9"
OPTIMIZED_INIT_SHA = "d0119e6a6ba87074c927033f13eabc224db1f41a42ea96f2074dac3d792ff5cb"
CURRENT_SHA = "ff313b0e88c62845ad1c4a2b1f4bd599f57d8799e8d6707bfc10a3369fd63a8e"
REGISTRATION = b'raw_table("cpdlc_dual")'


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


class XLuaStartupTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.lua = require_lua51()
        required = ("ZIBO_40535_ROOT", "LEVELUP_V2S150_ROOT", "LEVELUP_V2S151C_ROOT",
                    "CPDLC_GROUP_FIXTURES_DIR", "CPDLC_STARTUP_RESOURCES", "CPDLC_OPTIMIZED_INIT")
        missing = [key for key in required if not os.environ.get(key)]
        if missing:
            message = "Whole-start inputs missing: " + ", ".join(missing)
            if os.environ.get("CPDLC_STARTUP_REQUIRED") == "1":
                raise AssertionError(message)
            raise unittest.SkipTest("NOT EXECUTED: " + message)
        cls.manifest = load_json(ROOT / "package-manifest.json")
        cls.optimized_init = Path(os.environ["CPDLC_OPTIMIZED_INIT"])
        if sha(cls.optimized_init.read_bytes()) != OPTIMIZED_INIT_SHA:
            raise AssertionError("Expected the published Optimized XLua 1.3.7r5 initializer")
        cls.resources = load_json(Path(os.environ["CPDLC_STARTUP_RESOURCES"]))
        for item in cls.resources.values():
            if sha(Path(item["path"]).read_bytes()) != item["sha256"]:
                raise AssertionError("Changed startup resource: " + item["path"])
        cls.inputs = (
            ("zibo-737ng", "ZIBO_40535_ROOT", CURRENT_SHA),
            ("levelup-s150", "LEVELUP_V2S150_ROOT", next(
                b["files"][0]["sourceSha256"] for b in cls.manifest["supportedBaselines"]
                if b["id"] == "levelup-v2.s1.50")),
            ("levelup-737ng", "LEVELUP_V2S151C_ROOT", CURRENT_SHA),
        )

    def patched(self, source, product):
        manifest = load_json(ROOT / ("package-manifest.levelup.json" if product.startswith("levelup") else "package-manifest.zibo.json"))
        for target in manifest["targets"]:
            if target["relativePath"] != FMS: continue
            source = apply_operation(source, target["operation"], load_json(ROOT / target["payload"]))
        return source

    def replay(self, identifier, init, source, broken=False, stock=False):
        with tempfile.TemporaryDirectory(prefix="cpdlc startup ü ", dir=os.environ.get("CPDLC_TEST_TMP")) as name:
            aircraft = Path(name)
            active = aircraft / FMS
            active.parent.mkdir(parents=True)
            active.write_bytes(source)
            quote = lambda value: json.dumps(str(value), ensure_ascii=False)
            script = "startup_resources={}\n"
            for key, item in self.resources.items():
                script += f"startup_resources[{quote(key)}]={quote(item['path'])}\n"
            script += f"startup_aircraft_root={quote(aircraft)}\n"
            script += f"assert(loadfile({quote(ROOT / 'tests/xlua_sdk_boundary.lua')}))()\n"
            script += f"assert(loadfile({quote(init)}))()\n"
            script += f"local fn=assert(loadfile({quote(active)}))\n"
            script += "local ok,why=xpcall(function() run_module_in_namespace(fn) end,debug.traceback)\n"
            if broken:
                script += "assert(not ok,'Missing registration no longer reproduces defect')\n"
                script += "assert(tostring(why):find(\"'rkeys'\",1,true),tostring(why))\n"
                script += "assert(n.flight_start==nil and n.B738_fmc_disp_capt==nil)\n"
            else:
                script += "assert(ok,why);assert(type(n.flight_start)=='function')\n"
                script += "assert(type(n.B738_fmc_disp_capt)=='function' and type(n.B738_fmc_disp_fo)=='function')\n"
                if not stock:
                    script += "local D=n.cpdlc_dual;n.B738_init2();assert(D.boot(),D.boot_error)\n"
                    script += "assert(D.contexts[0] and D.contexts[1]);assert(D.boot(),D.boot_error)\n"
                    script += "assert(getmetatable(D)==nil,'Shared state was namespace-wrapped')\n"
                    script += "n.SIM_PERIOD=0.1;n.B738_atc_comm();D.after_tick()\n"
                    script += "assert(n.atc_logon_state==0 and #D.queue==0)\n"
                    script += "D.contexts[0].env.atc_req_spd='250';D.contexts[1].env.atc_req_spd='280'\n"
                    script += "n.B738_init2();n.B738_atc_comm();D.after_tick()\n"
                    script += "assert(D.contexts[0].env.atc_req_spd=='---' and D.contexts[1].env.atc_req_spd=='---')\n"
                    script += "n.flt_num_x='COLD123';n.HBDR_ready=1;n.HBDR_comm_ready=0\n"
                    script += "n.B738_atc_comm();D.after_tick();assert(n.HBDR_send_callsign=='COLD123')\n"
                    script += "n.HBDR_callsign='COLD123';n.HBDR_send_callsign='';n.HBDR_comm_ready=1\n"
                    script += "n.B738_atc_comm();D.after_tick();assert(n.HBDR_send_callsign=='')\n"
                    script += f"assert(loadfile({quote(ROOT / 'tests/dual_cdu_page_surface.lua')}))()(n)\n"
            script += 'print("COMPLETE WHOLE FMS STARTUP")\n'
            result = subprocess.run([self.lua, "-"], input=script, text=True, capture_output=True, timeout=240)
            self.assertEqual(0, result.returncode, identifier + "\n" + result.stdout + result.stderr)
            self.assertIn("COMPLETE WHOLE FMS STARTUP", result.stdout)

    def test_baselines_and_published_failure_control(self):
        for identifier, variable, fingerprint in self.inputs:
            base = Path(os.environ[variable])
            source = (base / FMS).read_bytes()
            self.assertEqual(fingerprint, sha(source))
            installed = self.patched(source, identifier)
            self.assertEqual(1, installed.count(REGISTRATION))
            for case, data, broken, stock in (
                ("stock", source, False, True),
                ("fixed", installed, False, False),
                ("missing-raw-table", installed.replace(REGISTRATION, b""), True, False),
            ):
                for runtime, init in self.initializers(base):
                    with self.subTest(product=identifier, case=case, runtime=runtime):
                        self.replay(identifier, init, data, broken, stock)

    def initializers(self, base):
        original = base / "plugins/xlua/init.lua"
        self.assertEqual(INIT_SHA, sha(original.read_bytes()), "Unqualified XLua initializer")
        return (("upstream", original), ("optimized-1.3.7r5", self.optimized_init))

    def test_complete_mtk_companion_groups(self):
        directory = Path(os.environ["CPDLC_GROUP_FIXTURES_DIR"])
        for identifier, variable in (("zibo-737ng", "ZIBO_40535_ROOT"),
                                     ("levelup-737ng", "LEVELUP_V2S151C_ROOT")):
            source = (directory / (identifier + ".lua")).read_bytes()
            receipt = load_json(directory / (identifier + ".json"))
            self.assertEqual(receipt["hash"], sha(source))
            installed = self.patched(source, identifier)
            self.assertEqual(source, installed,
                             "Capture must already contain the current MTK-installed package")
            self.assertEqual(1, installed.count(REGISTRATION))
            for broken in (False, True):
                for runtime, init in self.initializers(Path(os.environ[variable])):
                    with self.subTest(product=identifier, missing_registration=broken, runtime=runtime):
                        self.replay(identifier, init,
                                    installed.replace(REGISTRATION, b"") if broken else installed, broken)

    def test_candidate_reapplied_to_mtk_companion_sources(self):
        # This is candidate source integration, not a fresh MTK transaction.
        # Keep the exact-current-capture oracle above unchanged.
        directory = Path(os.environ["CPDLC_GROUP_FIXTURES_DIR"])
        for identifier, variable in (("zibo-737ng", "ZIBO_40535_ROOT"),
                                     ("levelup-737ng", "LEVELUP_V2S151C_ROOT")):
            source = (directory / (identifier + ".lua")).read_bytes()
            receipt = load_json(directory / (identifier + ".json"))
            self.assertEqual(receipt["hash"], sha(source))
            installed = self.patched(source, identifier)
            self.assertEqual(1, installed.count(REGISTRATION))
            for runtime, init in self.initializers(Path(os.environ[variable])):
                with self.subTest(product=identifier, runtime=runtime):
                    self.replay(identifier, init, installed)
