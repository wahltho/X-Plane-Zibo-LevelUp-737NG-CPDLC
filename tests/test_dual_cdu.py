"""Focused definitions only: execute after the combined Production freeze/review.

Uses installed manifest payloads, not a second invocation of the UI generator.
Only temporary, in-memory aircraft copies are patched. The actual native FMC
initializer is exercised; full flight_start/physics, landing and external
delivery remain outside this fixture.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import shutil
import subprocess
import unittest
import tempfile
from pathlib import Path

from patchlib import apply_operation, load_json
from tests.lua_runtime import require_lua51


ROOT = Path(__file__).resolve().parents[1]
TARGET = "plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua"
BASELINES = (
    ("zibo-4.05.35", "ZIBO_40535_ROOT"),
    ("levelup-v2.s1.50", "LEVELUP_V2S150_ROOT"),
)
SCENARIOS = (
    "callsign_bootstrap", "ui_routing", "draft_verify", "response_contract", "store_lifecycle",
    "transport_takeover", "admission_lifecycle", "parser_reset", "aoc_delete", "protocol_realism",
    "intentional_response", "native_lifecycle", "reconnect_lifecycle", "logon_attempt_lifecycle",
    "logon_accept_admission", "verify_edit_lifecycle", "verify_restore_lifecycle", "pagination_wrap",
    "preview_frame_isolation", "message_annunciators", "datalink_sound",
    "helper_weather_publication", "helper_weather_repeated", "helper_weather_sequence",
    "helper_weather_lifecycle", "helper_weather_info_isolation",
    "helper_weather_dual_ui", "helper_weather_queued", "helper_weather_legacy",
    "helper_weather_mismatch", "predep_without_logon", "predep_eddk", "predep_egll",
)
FUNCTION = re.compile(r"^function\s+([A-Za-z_]\w*)\s*\([^\r\n]*\)\s*$")
ASSIGNMENT = re.compile(r"^([A-Za-z_]\w*)\s*=\s*(.*?)\s*$")
SCALAR = r'''(?:"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'|-?\d+(?:\.\d+)?|true|false)'''
LITERAL = re.compile(r"(?:" + SCALAR + r"|\{\s*(?:" + SCALAR
                     + r"\s*(?:,\s*" + SCALAR + r"\s*)*,?\s*)?\})")


def _without_comment(line: str) -> str:
    quote, escaped = "", False
    for index, character in enumerate(line):
        if quote:
            if escaped:
                escaped = False
            elif character == "\\":
                escaped = True
            elif character == quote:
                quote = ""
        elif character in "\"'":
            quote = character
        elif line[index:index + 2] == "--":
            return line[:index]
    return line


def _initializers(stock: list[str], *, locals_only: bool = False) -> str:
    """Only literal column-zero startup assignments, never SDK binding calls."""
    result = []
    long_comment = False
    for line in stock:
        if line.startswith("function "):
            break
        if long_comment:
            long_comment = "]]" not in line
            continue
        if line.lstrip().startswith("--[["):
            long_comment = "]]" not in line
            continue
        candidate = _without_comment(line).rstrip()
        if locals_only:
            if not candidate.startswith("local "):
                continue
            candidate = candidate.removeprefix("local ")
        match = ASSIGNMENT.fullmatch(candidate)
        if match and LITERAL.fullmatch(match[2]):
            result.append(("local " if locals_only else "") + f"{match[1]} = {match[2]}")
    if not result:
        raise AssertionError("No stock startup literal initializers extracted")
    return "\n".join(result)


def _modules(lines: list[str]) -> tuple[list[str], list[str]]:
    modules, remaining = [], []
    index = 0
    while index < len(lines):
        line = lines[index]
        if line.startswith("-- BEGIN CPDLC PATCH ") and line.endswith(" MODULE"):
            end_marker = line.replace("-- BEGIN ", "-- END ", 1)
            try:
                stop = lines.index(end_marker, index + 1)
            except ValueError as error:
                raise AssertionError(f"Missing installed marker: {end_marker}") from error
            modules.append("\n".join(lines[index:stop + 1]))
            index = stop + 1
        else:
            remaining.append(line)
            index += 1
    for label in ("SHARED", "NATIVE", "PROTOCOL", "UI"):
        marker = f"-- BEGIN CPDLC PATCH DUAL {label} MODULE"
        if sum(module.startswith(marker + "\n") for module in modules) != 1:
            raise AssertionError(f"Combined installed payload not ready: {marker}")
    return modules, remaining


def _functions(lines: list[str]) -> dict[str, str]:
    result: dict[str, str] = {}
    index = 0
    while index < len(lines):
        match = FUNCTION.fullmatch(lines[index])
        if match is None:
            index += 1
            continue
        start = index
        if match[1] == "B738_init2":
            # Companion I40 adds column-zero do/end blocks inside INIT. Its
            # known next declaration bounds the complete initializer instead.
            following = next((stop for stop in range(start + 1, len(lines))
                              if lines[stop] == "function B738_init3()"), None)
            if following is None:
                raise AssertionError("B738_init2: missing B738_init3 boundary")
            index = following - 1
            while index > start and not lines[index].strip():
                index -= 1
            if lines[index] != "end":
                raise AssertionError("B738_init2: unexpected trailing source")
            result[match[1]] = "\n".join(lines[start:index + 1])
            index = following
            continue
        for index in range(start + 1, len(lines)):
            if lines[index] == "end":
                break
            if FUNCTION.fullmatch(lines[index]):
                raise AssertionError(f"{match[1]}: next function before column-zero end")
        else:
            raise AssertionError(f"{match[1]}: missing column-zero end")
        if match[1] in result:
            raise AssertionError(f"Duplicate native function {match[1]}")
        result[match[1]] = "\n".join(lines[start:index + 1])
        index += 1
    return result


def _hook(lines: list[str], label: str) -> str:
    begin = f"-- BEGIN CPDLC PATCH DUAL {label}"
    end = f"-- END CPDLC PATCH DUAL {label}"
    matches = [index for index, line in enumerate(lines) if line.strip() == begin]
    if len(matches) != 1:
        raise AssertionError(f"Expected exactly one installed {label} hook")
    start = matches[0]
    stops = [index for index in range(start + 1, len(lines)) if lines[index].strip() == end]
    if not stops:
        raise AssertionError(f"Missing installed {label} hook end")
    return "\n".join(lines[start + 1:stops[0]])


def _fixture(stock: bytes, installed: bytes) -> dict[str, object]:
    stock_lines = stock.decode("utf-8", errors="replace").splitlines()
    lines = installed.decode("utf-8", errors="replace").splitlines()
    modules, native_lines = _modules(lines)
    native_module = next(module for module in modules
                         if module.startswith("-- BEGIN CPDLC PATCH DUAL NATIVE MODULE\n"))
    if "D.configure_native(" not in native_module:
        raise AssertionError("Installed native module must configure its local source recipes")
    functions = _functions(native_lines)
    needed = {
        "spaces_before", "spaces_after", "txt_trunc", "null_fmc_disp", "B738_fmc_ident",
        "reset_fmc_pages", "reset_fmc_pages_fo", "B738_fmc_disp_capt",
        "B738_fmc_disp_fo", "B738_fmc_display", "B738_fmc_display2",
        "B738_fmc_msg", "rst_fms_msg", "del_sim_metar_msg", "B738_atc_comm", "B738_read_atis", "B738_emergency", "parse_cpdlc", "parse_atis",
        "atc_abort_msgs", "atc_msg_shift", "msg_label", "change_cpdlc_msgs",
        "send_cpdlc", "send_cpdlc_direct", "send_cpdlc_to", "send_telex",
        "send_ivao_atis", "send_vatsim_atis", "send_metar", "terminate_cpdlc",
        "establish_cpdlc", "del_msg_log", "del_msg_log_all", "acars_msg_shift",
        "add_fmc_msg", "delete_fmc_msg", "del_other_fmc_msg", "del_key_inop",
        "add_req_msg", "del_req_msg", "server_req", "server_add_req",
        "atc_atis_req", "acars_atis_req", "acars_metar_req", "acars_metar_sim_req", "dlnk_sel",
        "rst_vhf_prog",
        "B738_init2", "str_to_pos_irs_icao", "calc_mac", "calc_zfw_mac",
        "null_fix_data", "gpu_test_reset",
    }
    for seat in (1, 2):
        for suffix in (*[f"{row}{side}" for side in "LR" for row in range(1, 7)],
                       "crz", "next_page", "prev_page"):
            needed.add(f"B738_fmc{seat}_{suffix}_CMDhandler")
    # Native render/helpers are declarations only; unrelated command branches
    # are not recursively expanded into a simulated flight computer.
    needed.update(name for name in functions
                  if name.startswith(("fmc_atc", "dl_")) or name == "fmc_fmc_comm")
    if "cpdlc_effective_rsp" in functions:
        needed.add("cpdlc_effective_rsp")
    missing = needed - functions.keys()
    if missing:
        raise AssertionError(f"Missing native fixture functions: {sorted(missing)}")
    # Preserve native lexical arrays (notably FIX data) in the same chunk as
    # their consumers; a separate prefix chunk cannot retain these upvalues.
    companion = ""
    begin = "-- BEGIN CUSTOM I40 VI source publication lifetime"
    end = "-- END CUSTOM I40 VI source publication lifetime"
    if begin in lines:
        if lines.count(begin) != 1 or lines.count(end) != 1 or lines.index(end) <= lines.index(begin):
            raise AssertionError("Ambiguous I40 companion dependency")
        # Retain the actual lexical owner used by the companion INIT; no stub.
        companion = "\n".join(lines[lines.index(begin):lines.index(end) + 1]) + "\n"
    native = _initializers(stock_lines, locals_only=True) + "\n" + companion + "\n\n".join(
        functions[name] for name in sorted(needed))
    for seat in (1, 2):
        for row in range(1, 7):
            for side in "LR":
                body = functions[f"B738_fmc{seat}_{row}{side}_CMDhandler"]
                if f'cpdlc_dual.lsk({seat - 1}, "{row}{side}")' not in body:
                    raise AssertionError(f"Installed native key hook missing: {seat}/{row}{side}")
    # Discover names/paths only. Values/types for inputs are explicitly declared
    # by the Lua fixture, rather than inventing defaults for every SDK property.
    refs = {}
    declaration = re.compile(
        r'^([A-Za-z_]\w*)\s*=\s*(?:find_dataref|create_dataref)\("([^"\r\n]+)"'
    )
    for line in stock_lines:
        match = declaration.match(line)
        if match:
            refs[match[1]] = match[2]
    return {
        "sound_route": "levelup" if "math.max(fms_msg_sound, B738DR_ding_dong)" in installed.decode() else "native",
        "prefix": _initializers(stock_lines), "native": native, "modules": modules,
        "refs": refs, "init_hook": _hook(lines, "INIT"),
        "after_tick_hook": _hook(lines, "TICK AFTER"),
        "source_sha256": hashlib.sha256(stock).hexdigest(),
        "installed_sha256": hashlib.sha256(installed).hexdigest(),
    }


def _lua(value: object) -> str:
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, list):
        return "{" + ",".join(_lua(item) for item in value) + "}"
    if isinstance(value, dict):
        return "{" + ",".join(f"[{_lua(key)}]={_lua(item)}" for key, item in value.items()) + "}"
    raise TypeError(type(value))


class DualCduFocusedTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        missing = [variable for _, variable in BASELINES if not os.environ.get(variable)]
        if missing:
            raise unittest.SkipTest("NOT EXECUTED: set both baseline roots: " + ", ".join(missing))
        cls.interpreter = require_lua51()

    def test_installed_native_and_adapter_contracts(self) -> None:
        manifest = load_json(ROOT / "package-manifest.json")
        for identifier, variable in BASELINES:
            manifest = load_json(ROOT / ("package-manifest.levelup.json" if identifier.startswith("levelup") else "package-manifest.zibo.json"))
            stock = (Path(os.environ[variable]) / TARGET).read_bytes()
            baseline = next(item for item in manifest["supportedBaselines"] if item["id"] == identifier)
            fingerprint = next(item for item in baseline["files"] if item["relativePath"] == TARGET)
            self.assertEqual(fingerprint["sourceSha256"], hashlib.sha256(stock).hexdigest())
            installed = stock
            for target in manifest["targets"]:
                if target["relativePath"] == TARGET:
                    installed = apply_operation(installed, target["operation"], load_json(ROOT / target["payload"]))
            self.assertEqual(fingerprint["resultSha256"], hashlib.sha256(installed).hexdigest())
            self._run_fixture(identifier, stock, installed)

    def _run_fixture(self, identifier, stock, installed):
        fixture = _fixture(stock, installed)
        with tempfile.TemporaryDirectory(prefix="cpdlc local source ü ") as directory:
            target = Path(directory) / TARGET
            target.parent.mkdir(parents=True)
            target.write_bytes(installed)
            fixture["aircraft_root"] = directory
            for scenario in SCENARIOS:
                with self.subTest(baseline=identifier, scenario=scenario):
                    fixture["scenario"] = scenario
                    if scenario == "predep_without_logon":
                        fixture["predep_formats"] = (ROOT / "tests/predep_formats.tsv").read_text(encoding="ascii")
                    script = "local spec = " + _lua(fixture) + "\nassert(loadfile(arg[1]))()(spec)\n"
                    result = subprocess.run(
                        [self.interpreter, "-", str(ROOT / "tests/dual_cdu_scenarios.lua")],
                        input=script, text=True, capture_output=True, check=False, timeout=300,
                    )
                    self.assertEqual(0, result.returncode, msg=result.stdout + result.stderr)
                    self.assertIn(f"SCENARIO {scenario} OK", result.stdout)

    def test_existing_mtk_companion_sources(self):
        directory = os.environ.get("CPDLC_GROUP_FIXTURES_DIR")
        if not directory:
            self.skipTest("Set CPDLC_GROUP_FIXTURES_DIR to local MTK full-group FMS snapshots")
        manifest = load_json(ROOT / "package-manifest.json")
        for (identifier, variable), product in zip(BASELINES, ("zibo-737ng", "levelup-737ng")):
            manifest = load_json(ROOT / ("package-manifest.levelup.json" if product.startswith("levelup") else "package-manifest.zibo.json"))
            stock_variable = "LEVELUP_V2S151C_ROOT" if product == "levelup-737ng" else variable
            stock = (Path(os.environ[stock_variable]) / TARGET).read_bytes()
            installed = (Path(directory) / (product + ".lua")).read_bytes()
            # Reapply only this package's blocks for the focused UI fixture;
            # companion bytes stay intact. Whole-start tests use exact captures.
            policy = load_json(ROOT / "standalone-ownership.json")["policy"]
            pairs = {block["beginMarker"]: block["endMarker"]
                     for namespace in policy["markerNamespaces"] for block in namespace["blocks"]}
            output, ending = [], None
            for line in installed.decode().splitlines(keepends=True):
                marker = line.strip()
                if ending:
                    if marker == ending:
                        ending = None
                elif marker in pairs:
                    ending = pairs[marker]
                else:
                    output.append(line)
            self.assertIsNone(ending)
            installed = "".join(output).encode()
            for target in manifest["targets"]:
                if target["relativePath"] != TARGET: continue
                installed = apply_operation(installed, target["operation"], load_json(ROOT / target["payload"]))
            self._run_fixture(product + "-full-group", stock, installed)


if __name__ == "__main__":
    unittest.main()
