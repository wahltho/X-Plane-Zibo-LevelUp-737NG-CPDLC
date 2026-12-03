"""Select an actual Lua 5.1 interpreter, including LuaJIT's 5.1 runtime."""
import os
import shutil
import subprocess
import unittest


def require_lua51() -> str:
    requested = os.environ.get("CPDLC_LUA51")
    for command in ([requested] if requested else ["lua5.1", "lua-5.1", "luajit", "lua"]):
        candidate = shutil.which(command)
        if not candidate:
            continue
        check = subprocess.run([candidate, "-e", 'assert(_VERSION == "Lua 5.1")'],
                               capture_output=True, timeout=15)
        if check.returncode == 0:
            return candidate
    if requested or os.environ.get("CPDLC_STARTUP_REQUIRED") == "1":
        raise AssertionError("CPDLC_LUA51 must select an actual Lua 5.1 runtime")
    raise unittest.SkipTest("NOT EXECUTED: set CPDLC_LUA51 to Lua 5.1 or LuaJIT")
