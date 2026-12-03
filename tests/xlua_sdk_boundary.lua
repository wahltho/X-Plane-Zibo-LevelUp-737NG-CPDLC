-- Only the X-Plane C boundary is replaced. init.lua and FMS run unchanged.
local numbers, strings, arrays, kinds = {}, {}, {}, {}
function XLuaFindDataRef(name) return name end
function XLuaGetDataRefType(ref)
    if ref == "zibomod/Aircraft_Path" then return "string" end
    return kinds[ref] or "number"
end
function XLuaCreateDataRef(name, kind) kinds[name] = kind return name end
function XLuaGetNumber(ref) return numbers[ref] or 0 end
function XLuaSetNumber(ref, value) numbers[ref] = value end
function XLuaGetString(ref)
    if ref == "zibomod/Aircraft_Path" then return startup_aircraft_root end
    return strings[ref] or ""
end
function XLuaSetString(ref, value) strings[ref] = value end
function XLuaGetArray(ref, index) return (arrays[ref] or {})[index] or 0 end
function XLuaSetArray(ref, index, value)
    arrays[ref] = arrays[ref] or {} arrays[ref][index] = value
end
function XLuaFindCommand(name) return name end
function XLuaCreateCommand(name) return name end
function XLuaReplaceCommand(command, handler) assert(type(handler) == "function") end
function XLuaWrapCommand(command, before, after) end
function XLuaFilterCommand(command, handler) end
function XLuaCommandOnce(command) end
function XLuaCommandStart(command) end
function XLuaCommandStop(command) end
function XLuaCreateTimer(handler) return handler end
function XLuaRunTimer(timer, delay, repeat_time) end
function XLuaIsTimerScheduled(timer) return false end
function XLuaGetCode(path)
    local file = assert(startup_resources[path], "Unexpected module file: " .. path)
    return assert(loadfile(file))
end
-- LuaJIT exposes this itself; ordinary Lua 5.1 needs the SDK-boundary shim.
if not jit then jit = {off = function() end} end
