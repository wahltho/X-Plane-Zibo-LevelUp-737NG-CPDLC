from __future__ import annotations

import re
import shutil
import subprocess
import unittest
from pathlib import Path


REPOSITORY_ROOT = Path(__file__).resolve().parents[1]


class AtcEntryRoutingTests(unittest.TestCase):
    def test_lua51_routing_contract(self) -> None:
        interpreter = None
        for command in ("lua5.1", "lua-5.1", "lua"):
            candidate = shutil.which(command)
            if candidate is None:
                continue
            version = subprocess.run(
                [candidate, "-v"], text=True, capture_output=True, check=False
            )
            if version.returncode == 0 and re.search(
                r"\bLua\s+5\.1(?:\.\d+)?\b", version.stdout + version.stderr
            ):
                interpreter = candidate
                break
        if interpreter is None:
            self.skipTest("Lua 5.1 interpreter is required for routing scenarios")

        # Stub only the navigation boundary; no simulator or transport is used.
        script = r'''
local pages = {"page_dl_menu", "page_atc", "page_atc_logon",
    "page_atc_uplink", "page_atc_log"}
local reset_count, delegated, error_args
local shared_store = {"MESSAGE"}
function reset_fmc_pages()
    reset_count = reset_count + 1
    for _, name in ipairs(pages) do _G[name] = 0 end
    cpdlc_patch_page = 0
    cpdlc_patch_aoc_page = 0
end
function cpdlc_patch_lsk(key)
    delegated = key
    return "delegated"
end
function add_fmc_msg(message, captain, fo)
    error_args = {message, captain, fo}
end
dofile(arg[1])

local function prepare()
    for _, name in ipairs(pages) do _G[name] = 0 end
    page_dl_menu = 1
    B738DR_cpdlc = 2
    dlnk_in_use = 0
    atc_logon = "EDYY"
    atc_logon_state = 5
    atc_new_msg = 0
    atc_new_msg_idx = 0
    atc_msg_n = 3
    atc_msg_txt = shared_store
    atc_msg_log_cur = 3
    page_selected = 0
    cpdlc_patch_page = 6
    cpdlc_patch_aoc_page = 2
    act_page = 7
    display_update = 0
    entry = "TEXT"
    page_dl_menu2 = 1
    act_page2 = 4
    entry2 = "FO TEXT"
    reset_count = 0
    delegated = nil
    error_args = nil
end

local function expect_page(name, scratchpad, cdu_type)
    entry = scratchpad
    B738DR_fmc_type = cdu_type
    local logon, state, count = atc_logon, atc_logon_state, atc_msg_n
    local cue, cue_index = atc_new_msg, atc_new_msg_idx
    assert(cpdlc_patch_lsk("2L") == true)
    for _, page in ipairs(pages) do
        assert(_G[page] == (page == name and 1 or 0), page)
    end
    assert(act_page == 1 and display_update == 1 and reset_count == 1)
    assert(cpdlc_patch_page == 0 and cpdlc_patch_aoc_page == 0)
    assert(entry == scratchpad and B738DR_fmc_type == cdu_type)
    assert(page_dl_menu2 == 1 and act_page2 == 4 and entry2 == "FO TEXT")
    assert(atc_logon == logon and atc_logon_state == state)
    assert(atc_msg_n == count and atc_msg_txt == shared_store)
    assert(atc_new_msg == cue and atc_new_msg_idx == cue_index)
    assert(delegated == nil and error_args == nil)
end

for _, cdu_type in ipairs({0, 1}) do
    for _, scratchpad in ipairs({"", "TEXT", ">DELETE"}) do
        for _, state in ipairs({0, 1, 2, 3, 4, 6}) do
            prepare()
            atc_logon_state = state
            expect_page("page_atc_logon", scratchpad, cdu_type)
        end
        prepare()
        atc_logon = "********"
        expect_page("page_atc_logon", scratchpad, cdu_type)
        prepare()
        expect_page("page_atc", scratchpad, cdu_type)
        for _, index in ipairs({-1, 0, 2, 4}) do
            prepare()
            atc_new_msg = 1
            atc_new_msg_idx = index
            expect_page("page_atc_uplink", scratchpad, cdu_type)
            assert(atc_msg_log_cur == (index == 2 and 2 or 1))
            assert(page_selected == 1)
        end
        prepare()
        atc_new_msg = 2
        expect_page("page_atc_log", scratchpad, cdu_type)
        assert(page_selected == 1)
        for _, cue in ipairs({1, 2}) do
            prepare()
            atc_msg_n = 0
            atc_new_msg = cue
            expect_page("page_atc", scratchpad, cdu_type)
        end
        prepare()
        atc_msg_n = 1
        atc_new_msg = 2
        expect_page("page_atc", scratchpad, cdu_type)
    end
end

for _, owner in ipairs({1, 2}) do
    prepare()
    dlnk_in_use = owner
    MCDU_IN_USE = "MCDU IN USE"
    assert(cpdlc_patch_lsk("2L") == true)
    assert(page_dl_menu == 1 and reset_count == 0 and entry == "TEXT")
    assert(error_args[1] == MCDU_IN_USE and error_args[2] == 1 and error_args[3] == 0)
    assert(delegated == nil and page_dl_menu2 == 1 and entry2 == "FO TEXT")
end
for _, mode in ipairs({0, 1}) do
    prepare()
    B738DR_cpdlc = mode
    assert(cpdlc_patch_lsk("2L") == "delegated" and delegated == "2L")
    assert(reset_count == 0 and page_dl_menu == 1)
end
prepare()
page_dl_menu = 0
assert(cpdlc_patch_lsk("2L") == "delegated" and reset_count == 0)
prepare()
assert(cpdlc_patch_lsk("2R") == "delegated" and reset_count == 0)
'''
        result = subprocess.run(
            [interpreter, "-", str(REPOSITORY_ROOT / "src/cpdlc_atc_entry_module.lua")],
            input=script,
            text=True,
            capture_output=True,
            check=False,
        )
        self.assertEqual(0, result.returncode, msg=result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
