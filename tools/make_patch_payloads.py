#!/usr/bin/env python3
"""Generate CPDLC deltas and product routes from preserved stock aircraft.

The old blocks are extracted verbatim from the Zibo 4.05.35 FMS script and
verified to occur exactly once in every supported baseline. No complete
upstream file is written into the repository.
"""

from __future__ import annotations

import argparse
import copy
import json
import struct
import sys
from pathlib import Path
from typing import Any

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from patchlib import apply_operation, sha256_bytes, split_text_bytes  # noqa: E402
from tools.datalink_sound import make_targets, SOUND_PATHS, BANK_PATH, EVENT_NAME
from tools.dual_cdu_codegen import build_native  # noqa: E402

FMS_RELATIVE = "plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua"
LEVELUP_ACFS = tuple(f"737_{variant}NG.acf" for variant in ("60", "70", "80", "90", "9E"))
ACF_PAYLOAD = "patches/LevelUp.upper-du-atc.json"
ATC_NAME = "gen_rotary CPDLC PATCH ATC MSG"
ATC_IMAGE = "IMAGE EICAS/atc_message"
ATC_IMAGES = tuple(f"cockpit_3d/generic/EICAS/{name}.png" for name in ("atc_message", "atc_message-1"))
ACARS_PAYLOAD = "patches/LevelUp.upper-du-acars.json"
ACARS_NAME = "gen_rotary CPDLC PATCH ACARS MSG"
ACARS_IMAGE = "IMAGE EICAS/acars_message"
ACARS_IMAGES = tuple(f"cockpit_3d/generic/EICAS/{name}.png" for name in ("acars_message", "acars_message-1"))
SOUND_PAYLOAD = "patches/LevelUp.datalink-sound.json"
SOUND_COMMENT = "-- CPDLC PATCH: LevelUp routes datalink chime through its native FMS sound"
PACKAGE_VERSION = "1.3.11"

BASELINES = (
    ("zibo-4.05.35", "Zibo B737-800X", "4.05.35", "ZIBO_40535_ROOT"),
    ("levelup-v2.s1.50", "LevelUp 737NG Series", "V2.S1.50", "LEVELUP_V2S150_ROOT"),
)


def _block(lines: list[str], first_line: str, count: int, name: str) -> list[str]:
    matches = [i for i, line in enumerate(lines) if line == first_line]
    if len(matches) != 1:
        raise RuntimeError(f"{name}: anchor line found {len(matches)} times")
    return lines[matches[0] : matches[0] + count]


def make_fms_patch(reference_lines: list[str]) -> dict[str, Any]:
    t = "\t"
    replacements: list[dict[str, Any]] = []

    # 1. Response attribute: unknown or empty means no response required.
    old = _block(reference_lines, t * 7 + 'if msg_val == "N" or msg_val == "NE" then', 11, "rsp")
    assert old[-2] == t * 8 + "atc_msg_rsp_tmp = 4" and old[-1] == t * 7 + "end", old
    new = old[:-3] + [
        t * 7 + 'elseif msg_val == "Y" then',
        t * 8 + "atc_msg_rsp_tmp = 4",
        t * 7 + "else",
        t * 8 + "-- CPDLC PATCH: unknown or empty response attribute = no response required",
        t * 8 + "atc_msg_rsp_tmp = 0",
        t * 7 + "end",
    ]
    replacements.append({"name": "CPDLC response attribute default", "oldLines": old, "newLines": new})

    # 2. STANDBY persists as message status 3.
    old = _block(reference_lines, t + "elseif atc_resp_state == 2 then", 10, "standby persist")
    assert old[6] == t * 4 + "atc_msg_txt[atc_resp_state_idx] = atc_resp_state_msg", old
    new = old[:7] + [
        t * 4 + "-- CPDLC PATCH: STANDBY is an intermediate status until the final response",
        t * 4 + "atc_msg_status[atc_resp_state_idx] = atc_resp_state_status",
    ] + old[7:]
    replacements.append({"name": "CPDLC STANDBY status persistence", "oldLines": old, "newLines": new})

    # 3. STANDBY prompt is offered until STANDBY has been sent.
    old = _block(reference_lines, t * 5 + "if atc_msg_status[in_msg] ~= 2 then", 2, "standby prompt")
    assert old[1] == t * 6 + 'line5_l = "=PRINT          STANDBY="', old
    new = [
        t * 5 + "-- CPDLC PATCH: STANDBY stays available until it has been sent (status 3)",
        t * 5 + "if atc_msg_status[in_msg] ~= 3 then",
        old[1],
    ]
    replacements.append({"name": "CPDLC STANDBY prompt gate", "oldLines": old, "newLines": new})

    # 4. No automatic abort of an unanswered uplink; crew downlinks still expire.
    old = _block(reference_lines, t * 5 + "if atc_msg_rsp[ggg] ~= 0 then", 5, "auto abort")
    assert old[2] == t * 7 + 'atc_msg_status[ggg] = 6\t\t--"ABORTED"', old
    new = [
        t * 5 + "-- CPDLC PATCH: FANS has no automatic abort of an unanswered uplink;",
        t * 5 + "-- only a crew request that ATC never answered expires.",
        t * 5 + "if atc_msg_rsp[ggg] ~= 0 and atc_msg_rcv_snd[ggg] == 1 then",
        t * 6 + "if atc_msg_status[ggg] == 2 then",
        old[2],
        old[3],
        old[4],
    ]
    replacements.append({"name": "CPDLC uplink abort timer", "oldLines": old, "newLines": new})

    # 5. FANS on a CDU without ATC key: ATC prompt on the datalink menu.
    old = _block(reference_lines, t + "if B738DR_cpdlc == 0 or B738DR_cpdlc == 2 then", 5, "dl_menu")
    assert old[2] == t * 2 + 'line2_l = "                AOC STD>"', old
    new = [
        t + "if B738DR_cpdlc == 2 then",
        t * 2 + "-- CPDLC PATCH: reach the ATC pages without an ATC key",
        old[1],
        t * 2 + 'line2_l = "<ATC            AOC STD>"',
        old[3],
        old[4],
        t + "elseif B738DR_cpdlc == 0 then",
        old[1],
        old[2],
        old[3],
        old[4],
    ]
    replacements.append({"name": "CPDLC datalink menu ATC prompt", "oldLines": old, "newLines": new})

    # 6./7. PROCEED DIRECT TO <x>: the stock parser stores "TO" instead of the fix.
    for name, tabs in (("CPDLC PROCEED DIRECT ident (ATC uplink page)", 6), ("CPDLC PROCEED DIRECT ident (CMU message page)", 5)):
        old = _block(reference_lines, t * tabs + 'if word_txt[2] == "DIRECT" and word_txt[3] == "TO" then', 3, name)
        assert old[2] == t * (tabs + 2) + "atc_proc_dir = word_txt[3]", old
        new = [old[0], old[1], t * (tabs + 2) + "atc_proc_dir = word_txt[4]\t-- CPDLC PATCH: the fix follows DIRECT TO"]
        replacements.append({"name": name, "oldLines": old, "newLines": new})

    # 8. Display chain: overlay after the stock datalink pages (a real replacement:
    # the call is inserted between existing lines, the old block is not a
    # sub-sequence of the new one).
    old = _block(reference_lines, t + "elseif page_dl_cpdlc_req_ver > 0 then", 5, "display hook")
    assert old[1] == t * 2 + "dl_cpdlc_req_ver()" and old[2] == t + "end" and old[4] == t + "act_page = act_page_buf", old
    new = [old[0], old[1], old[2], t + "cpdlc_patch_overlay()\t-- CPDLC PATCH", old[3], old[4]]
    replacements.append({"name": "CPDLC display overlay hook", "oldLines": old, "newLines": new})

    return {"format": "exact-text-replacements-v1", "replacements": replacements}


def make_marked_blocks(reference_lines: list[str]) -> list[tuple[str, dict[str, Any]]]:
    """Insertions as insert-marked-block-v1 payloads: (payload file name, spec)."""
    t = "\t"
    blocks: list[tuple[str, dict[str, Any]]] = []
    for key in ("1L", "2L", "3L", "4L", "5L", "6L", "1R", "2R", "3R", "4R", "5R", "6R"):
        header = f"function B738_fmc1_{key}_CMDhandler(phase, duration)"
        probe = _block(reference_lines, header, 6, f"hook {key}")
        assert probe[1] == t + "if phase == 0 and fmc1_input_lag == 1 then", probe
        key_index = next(i for i, line in enumerate(probe) if line == t * 2 + "B738DR_fms_key = 1")
        hook = t * 2 + f'if cpdlc_patch_lsk("{key}") then fmc1_input_lag = 0 return end'
        blocks.append((f"B738.a_fms.lua.hook-{key}.json", {
            "format": "insert-marked-block-v1",
            "name": f"CPDLC key hook {key}",
            "beginMarker": t * 2 + f"-- BEGIN CPDLC PATCH HOOK {key}",
            "endMarker": t * 2 + f"-- END CPDLC PATCH HOOK {key}",
            "anchorLines": probe[: key_index + 1],
            "position": "after",
            "contentLines": [hook],
            "legacyLines": [hook + "\t-- CPDLC PATCH"],
        }))
    anchor = _block(reference_lines, t * 2 + "dlnk_in_use = dlnk_in_use + page_dl_cpdlc_message + page_dl_cpdlc_unable", 1, "dlnk_in_use hook")
    blocks.append(("B738.a_fms.lua.hook-dlnk.json", {
        "format": "insert-marked-block-v1",
        "name": "CPDLC dlnk_in_use hook",
        "beginMarker": t * 2 + "-- BEGIN CPDLC PATCH HOOK DLNK",
        "endMarker": t * 2 + "-- END CPDLC PATCH HOOK DLNK",
        "anchorLines": anchor,
        "position": "after",
        "contentLines": [t * 2 + "if cpdlc_patch_page ~= 0 and dlnk_in_use == 0 then dlnk_in_use = 1 end"],
        "legacyLines": [t * 2 + "dlnk_in_use = dlnk_in_use + cpdlc_patch_in_use()\t-- CPDLC PATCH"],
    }))
    module = (Path(__file__).resolve().parents[1] / "src/cpdlc_patch_module.lua").read_text(encoding="utf-8").splitlines()
    assert module[0] == "-- BEGIN CPDLC PATCH MODULE" and module[-1] == "-- END CPDLC PATCH MODULE", (module[0], module[-1])
    blocks.append(("B738.a_fms.lua.module.json", {
        "format": "insert-marked-block-v1",
        "name": "CPDLC FANS pages module",
        "beginMarker": module[0],
        "endMarker": module[-1],
        "anchorLines": _block(reference_lines, "function B738_fmc_disp_capt()", 1, "module anchor"),
        "position": "before",
        "contentLines": module[1:-1],
        # 1.0.0 wrote the same block followed by a blank line (exact-text form).
        "legacyLines": module + [""],
    }))
    aoc_module = (Path(__file__).resolve().parents[1] / "src/cpdlc_aoc_free_text_module.lua").read_text(encoding="utf-8").splitlines()
    assert aoc_module[0] == "-- BEGIN CPDLC PATCH AOC FREE TEXT MODULE" and aoc_module[-1] == "-- END CPDLC PATCH AOC FREE TEXT MODULE", (aoc_module[0], aoc_module[-1])
    blocks.append(("B738.a_fms.lua.aoc-free-text-module.json", {
        "format": "insert-marked-block-v1",
        "name": "CPDLC AOC free text module",
        "beginMarker": aoc_module[0],
        "endMarker": aoc_module[-1],
        "anchorLines": _block(reference_lines, "function B738_fmc_disp_capt()", 1, "AOC module anchor"),
        "position": "before",
        "contentLines": aoc_module[1:-1],
    }))
    atc_entry_module = (Path(__file__).resolve().parents[1] / "src/cpdlc_atc_entry_module.lua").read_text(encoding="utf-8").splitlines()
    assert atc_entry_module[0] == "-- BEGIN CPDLC PATCH ATC ENTRY MODULE" and atc_entry_module[-1] == "-- END CPDLC PATCH ATC ENTRY MODULE", (atc_entry_module[0], atc_entry_module[-1])
    blocks.append(("B738.a_fms.lua.atc-entry-module.json", {
        "format": "insert-marked-block-v1",
        "name": "CPDLC FANS ATC menu entry module",
        "beginMarker": atc_entry_module[0],
        "endMarker": atc_entry_module[-1],
        "anchorLines": _block(reference_lines, "function B738_fmc_disp_capt()", 1, "ATC entry module anchor"),
        "position": "before",
        "contentLines": atc_entry_module[1:-1],
    }))
    return blocks


def write_json(path: Path, value: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def make_levelup_acf_patch(zibo_lines: list[str], levelup_lines: list[str]) -> dict[str, Any]:
    native = _block(zibo_lines, "gen_rotary ATC MSG", 21, "Zibo Upper DU ATC")
    if native[-1] != "  CLICK_DY 0" or native[2] != "  " + ATC_IMAGE:
        raise RuntimeError("Zibo native ATC instrument boundary changed")
    native[0] = ATC_NAME
    lower = [i for i, line in enumerate(levelup_lines) if line == "GROUP Lower DU"]
    if len(lower) != 1:
        raise RuntimeError("LevelUp Lower DU boundary is ambiguous")
    fuel = [i for i in range(max(0, lower[0] - 31), lower[0])
            if levelup_lines[i] == "      gen_LED fuel TOTAL"]
    if len(fuel) != 1:
        raise RuntimeError("LevelUp EICAS fuel TOTAL / Lower DU boundary is ambiguous")
    old = levelup_lines[fuel[0]:lower[0] + 1]
    if old[-4:] != ["    END_GROUP", "  END_GROUP", "END_GROUP", "GROUP Lower DU"]:
        raise RuntimeError("LevelUp EICAS group closure changed")
    return {"format": "exact-text-replacements-v1", "replacements": [{
        "name": "CPDLC LevelUp native Upper DU ATC MSG",
        "oldLines": old,
        "newLines": old[:-1] + native + [""] + old[-1:],
    }]}


def verify_atc_images(root: Path, reference_root: Path) -> None:
    for relative in ATC_IMAGES + ACARS_IMAGES:
        data = (root / relative).read_bytes()
        if (len(data) < 33 or data[:8] != b"\x89PNG\r\n\x1a\n"
                or data[12:16] != b"IHDR" or struct.unpack(">II", data[16:24]) != (64, 16)):
            raise RuntimeError(f"{root}: invalid native message texture: {relative}")
        if data != (reference_root / relative).read_bytes():
            raise RuntimeError(f"{root}: message texture differs from Zibo reference: {relative}")


def make_levelup_acars_patch(zibo_lines: list[str], levelup_lines: list[str]) -> dict[str, Any]:
    native = _block(zibo_lines, "gen_rotary ACARS MSG", 21, "Zibo Upper DU ACARS")
    if native[-1] != "  CLICK_DY 0" or native[2] != "  " + ACARS_IMAGE:
        raise RuntimeError("Zibo native ACARS instrument boundary changed")
    native[0] = ACARS_NAME
    end = _block(levelup_lines, "PANEL_3D_END", 1, "LevelUp native panel end")
    index = levelup_lines.index(end[0])
    old = levelup_lines[index - 1:index + 1]
    if old != ["END_GROUP", "PANEL_3D_END"]:
        raise RuntimeError("LevelUp final panel group boundary changed")
    # A separate top-level sibling keeps the published ATC replacement intact.
    # Both exact replacements remain idempotent and independently reversible.
    return {"format": "exact-text-replacements-v1", "replacements": [{
        "name": "CPDLC LevelUp native Upper DU ACARS MSG",
        "oldLines": old,
        "newLines": old[:1] + native + [""] + old[1:],
    }]}


def make_levelup_sound_patch(lines: list[str]) -> dict[str, Any]:
    old = ["\tif B738DR_fmc_beep_sound == 0 then", "\t\tB738DR_fms_msg_sound = 0",
           "\telse", "\t\tB738DR_fms_msg_sound = fms_msg_sound", "\tend"]
    if sum(lines[i:i + len(old)] == old for i in range(len(lines))) != 1:
        raise RuntimeError("Native FMS sound output is missing or ambiguous")
    return {"format": "exact-text-replacements-v1", "replacements": [{
        "name": "CPDLC LevelUp datalink notification sound",
        "oldLines": old,
        "newLines": old[:3] + ["\t\t" + SOUND_COMMENT,
            "\t\tB738DR_fms_msg_sound = math.max(fms_msg_sound, B738DR_ding_dong)"] + old[4:],
    }]}


def make_product_manifest(manifest: dict[str, Any], product: str,
                          baselines: list[dict[str, Any]],
                          payloads: list[dict[str, Any]], targets: list[dict[str, Any]]) -> dict[str, Any]:
    selected = copy.deepcopy(manifest)
    selected.pop("productManifests", None)
    selected.pop("additiveTargets", None)
    selected["schemaVersion"] = 3
    selected["supportedProducts"] = [product]
    selected["supportedBaselines"] = baselines
    selected["aircraftFamilies"] = [manifest["aircraftFamilies"][0 if product == "zibo-737ng" else 1]]
    selected["aircraftFamily"] = selected["aircraftFamilies"][0]
    selected["payloads"] = payloads
    selected["targets"] = [{k: v for k, v in target.items() if k != "sourceSha256"} for target in targets]
    for module in selected["modules"]:
        module["payloads"] = copy.deepcopy(payloads)
        module["targets"] = copy.deepcopy(targets)
    if product == "levelup-737ng":
        selected["additiveTargets"] = [*LEVELUP_ACFS, *SOUND_PATHS]
        description = "native Upper DU ATC MSG and ACARS MSG instruments in all five LevelUp ACF variants"
        selected["scope"]["included"] = [s for s in selected["scope"]["included"]
            if not s.startswith("native Upper DU ")]
        selected["scope"]["included"].append(description)
        selected["scope"]["included"].append("LevelUp datalink notifications through the verified DingDong sample in a dedicated FMOD bank")
    return selected


def make_dual_blocks(reference_lines: list[str]) -> list[tuple[str, dict[str, Any]]]:
    repository = Path(__file__).resolve().parents[1]
    corrected = apply_operation(
        ("\n".join(reference_lines) + "\n").encode("utf-8"),
        "exact-text-replacements-v1", make_fms_patch(reference_lines),
    )
    corrected_lines, _, _ = split_text_bytes(corrected)
    public = {
        name: (repository / "src" / name).read_text(encoding="utf-8").splitlines()
        for name in ("cpdlc_patch_module.lua", "cpdlc_aoc_free_text_module.lua")
    }
    native = build_native(corrected_lines, public)
    blocks: list[tuple[str, dict[str, Any]]] = []

    def marked(name: str, label: str, anchor: list[str], content: list[str], position: str = "after", indent: str = "") -> None:
        blocks.append((f"B738.a_fms.lua.dual-{name}.json", {
            "format": "insert-marked-block-v1", "name": f"CPDLC dual CDU {label}",
            "beginMarker": indent + f"-- BEGIN CPDLC PATCH DUAL {label}",
            "endMarker": indent + f"-- END CPDLC PATCH DUAL {label}",
            "anchorLines": anchor, "position": position, "contentLines": content,
        }))

    for name, source in (("shared", (repository / "src/cpdlc_dual_shared.lua").read_text().splitlines()),
                         ("native", native),
                         ("protocol", (repository / "src/cpdlc_dual_protocol.lua").read_text().splitlines()),
                         ("ui", (repository / "src/cpdlc_dual_ui.lua").read_text().splitlines())):
        label = f"{name.upper()} MODULE"
        assert source[0] == f"-- BEGIN CPDLC PATCH DUAL {label}" and source[-1] == f"-- END CPDLC PATCH DUAL {label}"
        marked(name, label, ["function B738_fmc_disp_capt()"], source[1:-1], "before")
        if name == "shared":
            blocks[-1][1]["predecessorBlockSha256"] = [
                "6a4c41950ce12488d022d97b9b8aac5c658947bfc26c65593ff1f20316290cbc",  # 1.3.0
                "9435e322f3b7e9d4aeafe7cac7f5effe5d16d3370ebf30ec20b9bb3686fd41dc",  # 1.3.1
                "5fc9bb6769a518e82c217bf8f5c8ebf8d07b426fadb00fe34423c7ce65497227",  # 1.3.2-1.3.6
                "36f6e7a8a5a18ac95439fb73d27cd02d10e552b427a64224221ac81694146b61",  # 1.3.7
                "3b52c45192e7dd521be3521b4c65e474f9b5cacfcd4e7e94064956a97e1a759b",  # 1.3.8
                "7bf4bebf1c1f938680fa034928180c5345f9aa89e6dfa773015d0db0f6a6b4cd",  # 1.3.9
                "7bb3963287cc20a16a9ae915b896744a6ac15c50530f12b752f17fd2971f82ad",  # 1.3.10
            ]
        elif name == "native":
            blocks[-1][1]["predecessorBlockSha256"] = [
                "4034846ecead2e87660b20f907eba16c03cebcde828f655087704c74fc3ff42d",  # 1.3.7
            ]
        elif name in ("ui", "protocol"):
            blocks[-1][1]["predecessorBlockSha256"] = [{
                "ui": "3f27c2a6a69dab83634e747779c894617193b217d0cd8c5f6c7a4c0217090168",
                "protocol": "74e23c93590d014442e63c1a08fc2eba0ff7521a70156e2ef4759f26b215dd15",
            }[name]]  # Identical published 1.3.0/1.3.1 module blocks.
            if name == "protocol":
                blocks[-1][1]["predecessorBlockSha256"].append(
                    "ce8db3681278ad50451b1b02a37697c242ea8a5d8f128212a1e5b54032994e16"  # 1.3.2-1.3.6
                )
                blocks[-1][1]["predecessorBlockSha256"].append(
                    "0bc1fe10167dfcbdfc6bec5e2cac58e96f94a1955d4496a7242e8f5cae2d7389"  # 1.3.7
                )
                blocks[-1][1]["predecessorBlockSha256"].append(
                    "b7017ee50929d2fa1ded8e76ec6bd74ebe4de824f2a3776e5c170a267638f61b"  # 1.3.8
                )
                blocks[-1][1]["predecessorBlockSha256"].append(
                    "8475c7c2def2e397513b69200176eba8e45b937b50c2dc7f8e8a75405b0bf098"  # 1.3.10
                )
            if name == "ui":
                blocks[-1][1]["predecessorBlockSha256"].append(
                    "ce74a9a584fa932c2351952b706890fbd5a70022a12a258d984fe86f4125f750"  # 1.3.2
                )
                blocks[-1][1]["predecessorBlockSha256"].append(
                    "ca35cee5501b4cf578810e3cbee5bf0978cad82b2c5d5c5a8f48c16316db2e1b"  # 1.3.7
                )
                blocks[-1][1]["predecessorBlockSha256"].append(
                    "4930be3525f911beedc9098fbc3c648b92ec4e17cac7e6b855c42c249f4dfb92"  # 1.3.8-1.3.9
                )
                blocks[-1][1]["predecessorBlockSha256"].append(
                    "f08a1d38e776091dbd98bef3bc0055255d6b311644daff22417a64c72f3d89c1"  # 1.3.10
                )

    for seat in (0, 1):
        cdu, lag = seat + 1, f"fmc{seat + 1}_input_lag"
        for key in ("1L", "2L", "3L", "4L", "5L", "6L", "1R", "2R", "3R", "4R", "5R", "6R"):
            header = f"function B738_fmc{cdu}_{key}_CMDhandler(phase, duration)"
            probe = _block(reference_lines, header, 6, f"dual key {cdu} {key}")
            index = probe.index("\t\tB738DR_fms_key = 1")
            marked(f"key-{cdu}-{key}", f"KEY {cdu} {key}", probe[:index + 1],
                   [f'\t\tif cpdlc_dual.lsk({seat}, "{key}") then {lag} = 0 return end'], indent="\t\t")
        for suffix, call in (("prev_page", f"cpdlc_dual.navigation({seat}, -1)"),
                             ("next_page", f"cpdlc_dual.navigation({seat}, 1)"),
                             ("crz", f"cpdlc_dual.physical_atc({seat})")):
            header = f"function B738_fmc{cdu}_{suffix}_CMDhandler(phase, duration)"
            probe = _block(reference_lines, header, 7, f"dual navigation {cdu} {suffix}")
            index = probe.index("\t\tB738DR_fms_key = 1")
            marked(f"nav-{cdu}-{suffix}", f"NAV {cdu} {suffix.upper()}", probe[:index + 1],
                   [f"\t\tif {call} then {lag} = 0 return end"], indent="\t\t")
        suffix = "capt" if seat == 0 else "fo"
        marked(f"display-{seat}", f"DISPLAY {seat}", [f"function B738_fmc_disp_{suffix}()"],
               [f"\tif cpdlc_dual.render({seat}) then return end"], indent="\t")
        reset = "reset_fmc_pages" if seat == 0 else "reset_fmc_pages_fo"
        marked(f"reset-{seat}", f"RESET {seat}", [f"function {reset}()"],
               [f"\tcpdlc_dual.page_reset({seat})"], indent="\t")
    marked("init", "INIT", ["function B738_init2()"],
           ['\tcpdlc_dual.reset_all("FMC INIT")'], indent="\t")
    marked("tick-before", "TICK BEFORE", ["function B738_atc_comm()"],
           ["\tcpdlc_dual.boot()", "\tcpdlc_dual.observe()", "\tcpdlc_dual.before_tick()"], indent="\t")
    marked("tick-after", "TICK AFTER", _block(reference_lines, "\t\tB738_atc_comm()", 1, "ATC tick"),
           ["\t\tcpdlc_dual.after_tick()"], indent="\t\t")
    marked("selection", "SELECTION", ["function dlnk_sel()"],
           ["\tif cpdlc_dual.selection_tick() then return end"], indent="\t")
    return blocks


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zibo-root", required=True, type=Path)
    parser.add_argument("--levelup-v2s150-root", required=True, type=Path)
    parser.add_argument("--levelup-v2s151c-root", "--levelup-v2s151-root", dest="levelup_v2s151_root", type=Path,
                        help="Optional complete S1.51C structural fixture; not an exact baseline")
    args = parser.parse_args()
    roots = {
        "zibo-4.05.35": args.zibo_root,
        "levelup-v2.s1.50": args.levelup_v2s150_root,
    }
    repository = Path(__file__).resolve().parents[1]
    zibo_acf, _, _ = split_text_bytes((args.zibo_root / "b738.acf").read_bytes())
    levelup_acf, _, _ = split_text_bytes((args.levelup_v2s150_root / LEVELUP_ACFS[0]).read_bytes())
    acf_spec = make_levelup_acf_patch(zibo_acf, levelup_acf)
    acars_spec = make_levelup_acars_patch(zibo_acf, levelup_acf)
    acf_baseline_files = []
    for root in [*roots.values()] + ([args.levelup_v2s151_root] if args.levelup_v2s151_root else []):
        verify_atc_images(root, args.zibo_root)
    for root in [args.levelup_v2s150_root] + ([args.levelup_v2s151_root] if args.levelup_v2s151_root else []):
        for relative in LEVELUP_ACFS:
            source = (root / relative).read_bytes()
            result = apply_operation(source, "exact-text-replacements-v1", acf_spec)
            result = apply_operation(result, "exact-text-replacements-v1", acars_spec)
            if root == args.levelup_v2s150_root:
                acf_baseline_files.append({
                    "relativePath": relative, "sourceSha256": sha256_bytes(source),
                    "resultSha256": sha256_bytes(result),
                })
        print(f"{root.name}: five ACF boundaries and existing ATC/ACARS PNG pairs verified")
    write_json(repository / ACF_PAYLOAD, acf_spec)
    write_json(repository / ACARS_PAYLOAD, acars_spec)
    reference = (roots["zibo-4.05.35"] / FMS_RELATIVE).read_bytes()
    reference_lines, _, _ = split_text_bytes(reference)
    spec = make_fms_patch(reference_lines)
    write_json(repository / "patches/B738.a_fms.lua.json", spec)
    blocks = make_marked_blocks(reference_lines)
    dual_blocks = make_dual_blocks(reference_lines)
    for identifier, root in roots.items():
        other_lines, _, _ = split_text_bytes((root / FMS_RELATIVE).read_bytes())
        if make_dual_blocks(other_lines) != dual_blocks:
            raise RuntimeError(f"{identifier}: dual-CDU source contracts differ")
    blocks += dual_blocks
    for file_name, block in blocks:
        write_json(repository / "patches" / file_name, block)
    pipeline = [("exact-text-replacements-v1", "patches/B738.a_fms.lua.json", spec)] + [
        ("insert-marked-block-v1", f"patches/{file_name}", block) for file_name, block in blocks
    ]
    leak_positions = [i for i, line in enumerate(reference_lines)
                      if line == "\telseif page_dl_atc_req_dep > 0 then"
                      and reference_lines[i + 4:i + 5] == ["\tB738_fmc_display2()"]]
    if len(leak_positions) != 1:
        raise RuntimeError("FO DEPART dispatcher anchor changed")
    leak_old = reference_lines[leak_positions[0]:leak_positions[0] + 6]
    leak_new = [leak_old[0].replace("page_dl_atc_req_dep", "page_dl_atc_req_dep2")] + leak_old[1:]
    corrections = {"format": "exact-text-replacements-v1", "replacements": [{
        "name": "CPDLC dual CDU FO DEPART ownership", "oldLines": leak_old, "newLines": leak_new,
    }]}
    corrections_path = "patches/B738.a_fms.lua.dual-corrections.json"
    write_json(repository / corrections_path, corrections)
    pipeline.append(("exact-text-replacements-v1", corrections_path, corrections))

    def run_pipeline(data: bytes) -> bytes:
        for operation, _, payload in pipeline:
            data = apply_operation(data, operation, payload)
        return data

    baselines = []
    for identifier, family, release, _ in BASELINES:
        source = (roots[identifier] / FMS_RELATIVE).read_bytes()
        result = run_pipeline(source)
        if run_pipeline(result) != result:
            raise RuntimeError(f"{identifier}: installed result is not idempotent")
        baselines.append({
            "aircraftFamily": family,
            "files": [{
                "relativePath": FMS_RELATIVE,
                "resultSha256": sha256_bytes(result),
                "sourceSha256": sha256_bytes(source),
            }],
            "id": identifier,
            "release": release,
        })
        print(f"{identifier}: source {sha256_bytes(source)} -> result {sha256_bytes(result)}")

    manifest_path = repository / "package-manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else {}
    manifest["supportedBaselines"] = baselines
    manifest["packageVersion"] = PACKAGE_VERSION
    manifest["schemaVersion"] = 6
    payload_entries = []
    targets = []
    for operation, path, _ in pipeline:
        data = (repository / path).read_bytes()
        payload_entries.append({"path": path, "sha256": sha256_bytes(data), "size": len(data)})
        targets.append({"operation": operation, "payload": path, "relativePath": FMS_RELATIVE, "sourceSha256": []})
    for module in manifest.get("modules", []):
        module["payloads"] = payload_entries
        module["targets"] = targets
    manifest["payloads"] = payload_entries
    manifest["targets"] = [{key: value for key, value in target.items() if key != "sourceSha256"} for target in targets]
    acf_data = (repository / ACF_PAYLOAD).read_bytes()
    acf_entry = {"path": ACF_PAYLOAD, "sha256": sha256_bytes(acf_data), "size": len(acf_data)}
    acf_targets = [{"operation": "exact-text-replacements-v1", "payload": ACF_PAYLOAD,
                    "relativePath": relative, "sourceSha256": []} for relative in LEVELUP_ACFS]
    acars_data = (repository / ACARS_PAYLOAD).read_bytes()
    acars_entry = {"path": ACARS_PAYLOAD, "sha256": sha256_bytes(acars_data), "size": len(acars_data)}
    acf_targets += [{"operation": "exact-text-replacements-v1", "payload": ACARS_PAYLOAD,
                     "relativePath": relative, "sourceSha256": []} for relative in LEVELUP_ACFS]
    levelup_baseline = copy.deepcopy(baselines[1])
    levelup_baseline["files"] += acf_baseline_files
    sound_payloads, sound_targets, sound_files = make_targets(
        repository, args.levelup_v2s151_root or args.levelup_v2s150_root, write_json)
    levelup_baseline["files"] += sound_files
    manifest["productManifests"] = {}
    for product, path, product_baselines, product_payloads, product_targets in (
            ("zibo-737ng", "package-manifest.zibo.json", [baselines[0]], payload_entries, targets),
            ("levelup-737ng", "package-manifest.levelup.json", [levelup_baseline],
             payload_entries + [acf_entry, acars_entry] + sound_payloads, targets + acf_targets + sound_targets)):
        write_json(repository / path, make_product_manifest(
            manifest, product, product_baselines, product_payloads, product_targets))
        data = (repository / path).read_bytes()
        manifest["productManifests"][product] = {
            "path": path, "size": len(data), "sha256": sha256_bytes(data),
        }
    write_json(manifest_path, manifest)
    ownership_path = repository / "standalone-ownership.json"
    ownership = json.loads(ownership_path.read_text(encoding="utf-8"))
    owned = ownership["policy"]["markerNamespaces"][0]["blocks"]
    known = {item["beginMarker"] for item in owned}
    for _, block in dual_blocks:
        marker = block["beginMarker"].strip()
        if marker not in known:
            owned.append({"beginMarker": marker, "endMarker": block["endMarker"].strip()})
    ownership["policy"]["targetPaths"] = [FMS_RELATIVE, *LEVELUP_ACFS, *SOUND_PATHS]
    ownership["policy"]["payloadPaths"] = [BANK_PATH]
    comments = ownership["policy"]["markerNamespaces"][0]["allowedCommentLines"]
    if SOUND_COMMENT not in comments:
        comments.append(SOUND_COMMENT)
    ownership["policy"]["signatures"] = [
        {"relativePath": relative, "text": signature}
        for relative in LEVELUP_ACFS for signature in (ATC_NAME, ATC_IMAGE, ACARS_NAME, ACARS_IMAGE)
    ]
    ownership["policy"]["signatures"] += [
        {"relativePath": path, "text": EVENT_NAME} for path in SOUND_PATHS if path != BANK_PATH
    ]
    write_json(ownership_path, ownership)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
