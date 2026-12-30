-- BEGIN CPDLC PATCH DUAL UI MODULE
-- Per-CDU UI over one aircraft/session/store/transport owner. Native command
-- handlers are never called through a substituted Captain scratchpad.
do
local D = cpdlc_dual
local H = D.host
local booted = false
local function copy(value)
	if type(value) ~= "table" then return value end
	local result = {}
	for key, item in pairs(value) do result[key] = copy(item) end
	return result
end

local aliases = {
	entry = "entry2", act_page = "act_page2", max_page = "max_page2",
	dl_last = "dl_last2", dl_last_act_page = "dl_last_act_page2",
	acars_msg_log_cur = "acars_msg_log_cur2",
	acars_msg_log_curn_mem = "acars_msg_log_curn_mem2",
	dlnk_selected = "dlnk_selected2", rte12_sel = "rte12_sel_fo",
	page_menu = "page_menu2",
	page_dl_last = "page_dl_last2", page_dl_last_act_page = "page_dl_last_act_page2",
}
local derived = {
	act_page_buf = true, max_page_buf = true, atc_uplink_pending_menu = true,
	atc_proc_dir = true, atc_msg_log_cur = true, atc_msg_log_del = true,
	page_selected = true, req_msg = true, req_msg_n = true,
	cpdlc_patch_loaded_msg = true, cpdlc_patch_aoc_status = true,
}
local last_pages = {
	"page_dl_acars", "page_dl_misc", "page_dl_rcvd_msgs", "page_dl_rcvd_msg",
	"page_dl_requests", "page_dl_wxr_req", "page_dl_wxr_info", "page_dl_fltlog", "page_dl_sensors",
	"page_dl_atc", "page_dl_atc_notify", "page_dl_cpdlc", "page_dl_cpdlc_logon",
	"page_dl_atc_terminate", "page_dl_atc_request", "page_dl_atc_req_alt", "page_dl_atc_req_alt_opt",
	"page_dl_atc_req_spd", "page_dl_atc_req_rte", "page_dl_atc_req_rte_dir", "page_dl_atc_req_rte_dir_opt",
	"page_dl_atc_req_verify", "page_dl_atc_req_off", "page_dl_atc_req_atis", "page_dl_atc_req_dep",
	"page_dl_cpdlc_atc_log", "page_dl_cpdlc_message", "page_dl_cpdlc_unable", "page_dl_atis_rq",
	"page_dl_req_dep_clx", "page_dl_cpdlc_req_menu", "page_dl_cpdlc_req", "page_dl_cpdlc_req_ver",
}
local function serialize(value)
	if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
	local keys, result = {}, {}
	for key in pairs(value) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do result[#result + 1] = tostring(key) .. "=" .. serialize(value[key]) end
	return "{" .. table.concat(result, ";") .. "}"
end
local function binding()
	return table.concat({tostring(H.B738DR_cpdlc), tostring(H.B738DR_cmu),
		tostring(H.atc_logon), tostring(H.atc_logon_state), tostring(H.atc_flt_num),
		tostring(H.flt_num_x), tostring(H.rte12_act), tostring(H.ref_icao),
		tostring(H.des_icao), tostring(H.ref_icao7), tostring(H.des_icao7)}, "|")
end
local function route_binding()
	-- Topology only: predictions (notably ETA13/fuel40) refresh continuously.
	local route = H.rte12_act == 0 and H.legs_data or H.legs_data7
	local topology = {}
	for index, leg in ipairs(route or {}) do
		topology[index] = {leg[1], leg[7], leg[8], leg[31]}
	end
	return serialize(topology) .. "|" .. tostring(H.legs_delete)
end
local function route_mod_pending()
	for _, key in ipairs({"legs_delete", "ref_exec", "des_exec", "rte_exec", "ref_exec2", "des_exec2",
		"rte_exec2", "hold_exec", "hold_exec2", "calc_rte_enable2", "calc_rte_enable8"}) do
		if (H[key] or 0) ~= 0 then return true end
	end
	return false
end
local function dirty_all()
	for _, ctx in pairs(D.contexts) do
		if ctx.verify then ctx.verify.dirty = true end
	end
end
local function local_message(ctx, text, warning)
	H.add_fmc_msg(text, warning or 0, ctx.seat)
end
local function is_page(name)
	return string.match(name, "^page_") ~= nil
end

function D.page_reset(seat)
	if not booted then return end
	local ctx = D.contexts[seat]
	if not ctx then return end
	ctx.verify = nil
	ctx.selected_id = nil
	ctx.confirm_generation = nil
	for _, name in ipairs(D.native_pages) do ctx.env[name] = 0 end
	ctx.env.cpdlc_patch_page = 0
	ctx.env.cpdlc_patch_aoc_page = 0
	ctx.env.uplink_reject_due = 0
	ctx.env.uplink_reject_due_txt = ""
	ctx.env.atc_proc_dir = ""
	ctx.env.atc_uplink_pending_menu = 0
	ctx.env.atc_msg_log_del = 0
end

local function own_page(ctx)
	if ctx.env.cpdlc_patch_page ~= 0 or ctx.env.cpdlc_patch_aoc_page ~= 0 then return true end
	for _, name in ipairs(D.native_pages) do
		if (ctx.env[name] or 0) > 0 then return true end
	end
	return false
end

local function response_page(e)
	return e.page_atc_uplink == 1 or e.page_atc_reject == 1 or e.page_atc_verify_rsp == 1
		or e.page_dl_cpdlc_message == 1 or e.page_dl_cpdlc_unable == 1
end
local function verify_kind(e)
	if e.cpdlc_patch_aoc_page == 2 then return "aoc" end
	if e.cpdlc_patch_page == 6 then return "compose" end
	if e.page_atc_verify_rsp == 1 then return "response" end
	if e.page_atc_req_ver == 1 or e.page_dl_atc_req_verify == 1 or e.page_dl_cpdlc_req_ver == 1 then return "request" end
	return nil
end
local function request_text(e)
	local result = {}
	for index = 1, e.req_msg_n or 0 do result[#result + 1] = e.req_msg[index] end
	return table.concat(result, " ") .. (e.req_ver_due_txt or "")
end
local function response_text(ctx)
	local e, index = ctx.env, ctx.env.atc_msg_log_cur
	local result = H.atc_msg_rsp[index] == 1 and "NEGATIVE" or "UNABLE"
	local suffix = {" DUE TO PERFORMANCE", " DUE TO WEATHER", " UNLOADABLE CLEARANCE", " NOT CONSISTENT RESEND"}
	result = result .. (suffix[e.uplink_reject_due] or "")
	if e.uplink_reject_due_txt ~= "" then result = result .. " " .. e.uplink_reject_due_txt end
	return result
end
local function payload(ctx, kind)
	local e = ctx.env
	if kind == "aoc" then return e.cpdlc_patch_aoc_target .. "|" .. ctx.fn.cpdlc_patch_aoc_message() end
	if kind == "compose" then return e.cpdlc_patch_compose_text .. "|" .. tostring(e.cpdlc_patch_compose_rsp) end
	if kind == "response" then return response_text(ctx) end
	return request_text(e)
end
local draw
local function capture_frame()
	local result = {}
	for row = 0, 6 do
		for _, suffix in ipairs({"l", "s", "m", "c", "g", "x", "inv", "si", "lx", "gx"}) do
			local name = "line" .. row .. "_" .. suffix
			if type(H[name]) == "string" then result[name] = H[name] end
		end
	end
	return result
end
local function restore_frame(frame)
	H.null_fmc_disp()
	for name, value in pairs(frame) do H[name] = value end
end
local function with_frame(ctx, callback)
	local previous = capture_frame()
	local rendering, snapshotting = ctx.rendering, ctx.snapshotting
	local ok, result = pcall(callback)
	restore_frame(previous)
	ctx.rendering, ctx.snapshotting = rendering, snapshotting
	if not ok then error(result, 0) end
	return result
end
local function snapshot(ctx)
	return with_frame(ctx, function()
	local kind = verify_kind(ctx.env)
	if not kind then ctx.verify = nil return end
	ctx.verify = nil
	local previous = ctx.env.act_page
	ctx.snapshotting = true
	draw(ctx)
	local frames, maximum = {}, ctx.env.max_page
	for page = 1, maximum do
		ctx.env.act_page = page
		frames[page] = draw(ctx)
	end
	ctx.snapshotting = false
	ctx.env.act_page = previous
	ctx.verify = {kind = kind, payload = payload(ctx, kind), binding = binding(), frames = frames, maximum = maximum,
		route = route_binding(), selected = ctx.selected_id, revision = ctx.revision, dirty = false}
	end)
end
local function verify_current(ctx)
	local s = ctx.verify
	return s and not s.dirty and s.kind == verify_kind(ctx.env)
		and s.binding == binding() and s.route == route_binding()
		and s.selected == ctx.selected_id and s.revision == ctx.revision
		and s.payload == payload(ctx, s.kind)
end

local function valid_pending(ctx, negative, standby)
	local index = ctx.env.atc_msg_log_cur or 0
	if index < 1 or index > H.atc_msg_n or not ctx.selected_id
		or D.message_id(index) ~= ctx.selected_id then return false end
	local status, rsp = H.atc_msg_status[index], D.response_class(index)
	return H.atc_msg_rcv_snd[index] == 0 and rsp ~= 0
		and D.reply_authority(index)
		and (status == 0 or status == 2 or status == 3)
		and (not negative or H.B738DR_cpdlc ~= 2 or rsp ~= 3)
		and (not standby or status ~= 3)
end

local function clear_frame()
	H.null_fmc_disp()
end
local function draw_frame(ctx)
	local e = ctx.env
	clear_frame()
	if ctx.verify and ctx.verify.kind == verify_kind(e) then
		local frozen = ctx.verify
		if frozen.kind == "response" and not valid_pending(ctx, false, false) then frozen.dirty = true end
		e.max_page_buf = frozen.maximum
		e.act_page_buf = math.max(1, math.min(e.act_page_buf, frozen.maximum))
		for name, value in pairs(frozen.frames[e.act_page_buf]) do H[name] = value end
		if not verify_current(ctx) or H.atc_resp_state ~= 0 or not D.can_submit(1) then
			H.line5_l = string.gsub(H.line5_l or "", "SEND[=>]", "     ")
			H.line6_l = string.gsub(H.line6_l or "", "SEND[=>]", "     ")
		end
		return
	end
	ctx.rendering = true
	ctx.fn.render()
	ctx.fn.cpdlc_patch_overlay()
	ctx.rendering = false
	if e.cpdlc_patch_aoc_page ~= 0 then
		clear_frame()
		if e.cpdlc_patch_aoc_page == 1 then ctx.fn.cpdlc_patch_aoc_draw_compose()
		else ctx.fn.cpdlc_patch_aoc_draw_verify() end
	elseif e.page_dl_misc == 1 then
		H.line4_l = ctx.fn.cpdlc_patch_lr("<PASSWORD", "FREE TEXT>")
		if e.cpdlc_patch_aoc_status ~= "" then H.line5_l = ctx.fn.cpdlc_patch_lr("", e.cpdlc_patch_aoc_status) end
	end
	if e.page_atc_verify_rsp == 1 and H.atc_msg_rsp[e.atc_msg_log_cur] == 1 then H.line1_s = "NEGATIVE." end
	-- Native prompts use only the row status. Keep the actual reply right
	-- and the two CDUs' offers in sync without changing the shared text.
	local radio = H.B738DR_cpdlc ~= 1 or H.B738DR_com3_data ~= 0
	if e.page_atc_uplink == 1 and H.line5_l == "<REJECT            SEND>" then
		if not radio or not valid_pending(ctx, false, false) then
			e.atc_uplink_pending_menu = 0
			H.line4_l, H.line4_x, H.line5_l, H.line5_x = "", "", "", ""
		elseif not valid_pending(ctx, false, true) then
			H.line4_l, H.line4_x = "", ""
		end
		if e.atc_uplink_pending_menu ~= 0 and D.response_class(e.atc_msg_log_cur) == 3 then
			H.line5_x = "                   ROGER"
		end
	elseif e.page_dl_cpdlc_message == 1 and (H.line4_x == "------- RESPONSE -------"
		or H.line6_l == "<ATC LOG        STANDBY>") then
		if not radio or not valid_pending(ctx, false, false) then
			e.atc_uplink_pending_menu = 0
			if H.B738DR_cmu == 1 then H.line4_l, H.line4_x = "", ""
			else H.line5_l, H.line6_l = "", "<ATC LOG                " end
		end
		if not radio or not valid_pending(ctx, false, true) then
			H.line5_l = string.gsub(H.line5_l or "", "STANDBY=", "        ")
			H.line6_l = string.gsub(H.line6_l or "", "STANDBY>", "        ")
		end
	elseif e.page_dl_cpdlc_unable == 1 and (not radio or not valid_pending(ctx, true, false)) then
		e.atc_uplink_pending_menu, H.line5_l = 0, ""
	end
	-- R requires ROGER, not an invented UNABLE response.
	if response_page(e) and not valid_pending(ctx, true, false) then
		if e.page_atc_uplink == 1 then H.line5_l = string.gsub(H.line5_l or "", "<REJECT", "       ") end
		if e.page_dl_cpdlc_message == 1 then
			H.line4_l = string.gsub(H.line4_l or "", "UNABLE=", "       ")
			H.line5_l = string.gsub(H.line5_l or "", "<UNABLE", "       ")
		end
	end
	-- Dormant upstream AOC footer has no handler; do not advertise an action.
	if e.page_dl_cpdlc_req_menu == 1 or e.page_dl_cpdlc_req == 1 or e.page_dl_cpdlc_req_ver == 1 then
		H.line6_l = "<RETURN                 "
		H.line6_x = "     " .. (H.vhf_in_prog or "")
	end
end
draw = function(ctx)
	return with_frame(ctx, function()
	D.resolve_cursor(ctx)
	local e = ctx.env
	e.act_page_buf = math.max(1, e.act_page or 1)
	e.max_page_buf = 1
	draw_frame(ctx)
	local maximum = math.max(1, e.max_page_buf or 1)
	if e.act_page_buf > maximum then
		e.act_page_buf = maximum
		draw_frame(ctx)
	end
	e.act_page = math.max(1, math.min(e.act_page_buf, maximum))
	e.max_page = maximum
	return capture_frame()
	end)
end

local function make_context(seat)
	local defaults = D.ui_defaults()
	local ctx = {seat = seat, state = copy(defaults), fn = {}, revision = 0}
	local page_set = {}
	for _, name in ipairs(D.native_pages) do
		page_set[name] = true
		if seat == 1 then aliases[name] = name .. "2" end
		if H[seat == 1 and name .. "2" or name] == nil then H[seat == 1 and name .. "2" or name] = 0 end
	end
	ctx.state.act_page_buf, ctx.state.max_page_buf = 1, 1
	ctx.state.atc_msg_log_cur, ctx.state.atc_msg_log_del = 0, 0
	ctx.state.page_selected, ctx.state.atc_proc_dir, ctx.state.atc_uplink_pending_menu = 0, "", 0
	ctx.state.atc_response = 0
	ctx.state.atc_ref_icao2, ctx.state.atc_des_icao2 = "****", "****"
	for name, alias in pairs(aliases) do
		if H[alias] == nil and (name == "page_dl_last" or name == "page_dl_last_act_page") then
			H[alias] = name == "page_dl_last" and 0 or 1
		end
	end
	local env = {}
	ctx.env = setmetatable(env, {
		__index = function(_, key)
			if ctx.fn[key] then return ctx.fn[key] end
			if ctx.snapshotting and (key == "atc_resp_state" or key == "atc_response") then return 0 end
			if (key == "atc_response" or key == "atc_resp_state") and ctx.rendering and response_page(env) then
				local owner = D.response
				return owner and owner.message_id == ctx.selected_id and valid_pending(ctx, false, false)
					and owner.state or 0
			end
			if key == "cpdlc_ref_icao2" or key == "cpdlc_des_icao2" then
				local departure = key == "cpdlc_ref_icao2"
				local value = ctx.state[departure and "atc_ref_icao2" or "atc_des_icao2"]
				if value ~= "****" then return value end
				if H.rte12_act == 0 then return H[departure and "ref_icao" or "des_icao"] end
				return H[departure and "ref_icao7" or "des_icao7"]
			end
			if key == "cpdlc_gate" then
				local stand = ctx.state.atc_req_dep_stand
				if stand and stand ~= "*****" then return stand end
				return H.ref_gate ~= "-----" and H.ref_gate or ""
			end
			if seat == 1 and key == "dlnk_in_use" then
				return H.dlnk_in_use == 1 and 2 or (H.dlnk_in_use == 2 and 1 or H.dlnk_in_use)
			end
			if seat == 1 and aliases[key] then return H[aliases[key]] end
			if seat == 0 and (page_set[key] or aliases[key]) then return H[key] end
			if ctx.state[key] ~= nil then return ctx.state[key] end
			return H[key]
		end,
		__newindex = function(_, key, value)
			if ctx.state[key] ~= nil and not derived[key] and not is_page(key)
				and key ~= "cpdlc_patch_page" and key ~= "cpdlc_patch_aoc_page"
				and serialize(ctx.state[key]) ~= serialize(value) then
				ctx.revision = ctx.revision + 1
				if ctx.verify then ctx.verify.dirty = true end
			end
			if seat == 1 and aliases[key] then H[aliases[key]] = value
			elseif seat == 0 and (page_set[key] or aliases[key]) then H[key] = value
			elseif ctx.state[key] ~= nil then ctx.state[key] = value
			else
				if H[key] ~= value and (key == "atc_logon" or key == "atc_logon_mod"
					or key == "atc_flt_num" or key == "atc_ref_icao" or key == "atc_des_icao") then dirty_all() end
				H[key] = value
			end
		end,
	})
	ctx.fn = D.native(env)
	ctx.fn.add_fmc_msg = function(text, warning) local_message(ctx, text, warning) end
	ctx.fn.del_key_inop = function() H.del_key_inop(seat) end
	ctx.fn.reset_fmc_pages = function()
		if seat == 0 then H.reset_fmc_pages() else H.reset_fmc_pages_fo() end
	end
	ctx.fn.cpdlc_patch_aoc_entry_is_fo = function() return seat == 1 end
	ctx.fn.cpdlc_patch_aoc_entry_get = function() return env.entry end
	ctx.fn.cpdlc_patch_aoc_entry_clear = function() env.entry = "" end
	ctx.fn.cpdlc_patch_aoc_set_field = function(index)
		local value = env.entry
		if value == "" then
			env.entry = index == 0 and env.cpdlc_patch_aoc_target or env.cpdlc_patch_aoc_text[index]
			return
		end
		local deleting = value == ">DELETE"
		if deleting then value = "" end
		local valid = deleting or (index == 0 and ctx.fn.cpdlc_patch_aoc_target_valid(value))
			or (index ~= 0 and ctx.fn.cpdlc_patch_aoc_text_valid(value))
		if not valid then local_message(ctx, H.INVALID_INPUT) return end
		if index == 0 then env.cpdlc_patch_aoc_target = value
		else
			local text = copy(env.cpdlc_patch_aoc_text)
			text[index] = value
			env.cpdlc_patch_aoc_text = text
		end
		env.entry = ""
		env.cpdlc_patch_aoc_status = ""
	end
	ctx.original_send = ctx.fn.cpdlc_patch_send
	local compose_open = ctx.fn.cpdlc_patch_compose_open
	ctx.fn.cpdlc_patch_compose_open = function(title, text, rsp)
		if string.match(text, "^MAYDAY") or string.match(text, "^PAN PAN")
			or string.match(text, "^CANCEL EMERGENCY") then rsp = 0 end
		return compose_open(title, text, rsp)
	end
	local compose_lsk = ctx.fn.cpdlc_patch_lsk_compose
	ctx.fn.cpdlc_patch_lsk_compose = function(key)
		if key ~= "5R" then return compose_lsk(key) end
		local origin = env.cpdlc_patch_compose_return
		if not ctx.fn.cpdlc_patch_send(env.cpdlc_patch_compose_text, env.cpdlc_patch_compose_rsp) then
			local_message(ctx, "NO COMM") return
		end
		if origin == 1 then
			for _, suffix in ipairs({"climb", "descend", "speed", "cruise"}) do
				env["cpdlc_patch_when_" .. suffix] = suffix == "speed" and "---" or "-----"
			end
		elseif origin == 2 then
			for _, suffix in ipairs({"leaving", "climbing", "descending", "passing", "assigned_spd"}) do
				env["cpdlc_patch_rep_" .. suffix] = suffix == "assigned_spd" and "---" or "-----"
			end
		end
		env.cpdlc_patch_compose_text = ""
		ctx.fn.cpdlc_patch_return_to_index()
	end
	ctx.fn.cpdlc_patch_send = function(text, rsp)
		if text == "" or H.atc_logon_state ~= 5 or H.atc_logon == "********"
			or H.atc_resp_state ~= 0 or not D.can_submit(1) then return false end
		-- The reviewed helper constructs the packet/store only after admission.
		local original = ctx.original_send
		if string.match(text, "^MAYDAY") or string.match(text, "^PAN PAN")
			or string.match(text, "^CANCEL EMERGENCY") then rsp = 0 end
		return original(text, rsp)
	end
	ctx.original_load = ctx.fn.cpdlc_patch_load_direct
	local direct_loadable = ctx.fn.cpdlc_patch_direct_loadable
	ctx.fn.cpdlc_patch_direct_loadable = function()
		return H.atc_logon_state == 5 and not route_mod_pending() and valid_pending(ctx, false, false) and direct_loadable()
	end
	ctx.fn.cpdlc_patch_load_direct = function()
		D.resolve_cursor(ctx)
		if H.atc_logon_state ~= 5 or not valid_pending(ctx, false, false) or ctx.loaded_id == ctx.selected_id
			or route_mod_pending() or (H.rte12_act ~= 0 and H.rte12_act ~= 1) then return false end
		local original = ctx.original_load
		if not original() then return false end
		ctx.loaded_id = ctx.selected_id
		local active = H.rte12_act
		ctx.fn.reset_fmc_pages()
		if seat == 0 then H.rte12_sel = active H.page_legs = 1 H.act_page = 1
		else H.rte12_sel_fo = active H.page_legs2 = 1 H.act_page2 = 1 end
		H.display_update = 1
		return true
	end
	return ctx
end

local boot_failure
function D.boot()
	if booted then return true end
	if boot_failure then return false end
	local ok, captain, fo = pcall(function()
		D.prepare_native()
		return make_context(0), make_context(1)
	end)
	if not ok then
		boot_failure = tostring(captain)
		D.boot_error = boot_failure
		print("CPDLC experimental FO extension disabled: " .. boot_failure)
		return false
	end
	D.contexts[0], D.contexts[1] = captain, fo
	D.legacy_effective_rsp = captain.fn.cpdlc_effective_rsp
	if D.legacy_effective_rsp then
		captain.fn.cpdlc_effective_rsp = D.response_class
		fo.fn.cpdlc_effective_rsp = D.response_class
	end
	D.install_shared()
	D.install_protocol()
	booted = true
	-- Shared route mutation helpers invalidate every existing verify snapshot.
	for _, name in ipairs({"rte_copy", "rte_paste"}) do
		local original = H[name]
		if original then H[name] = function(...) dirty_all() return original(...) end end
	end
	return true
end

function D.render(seat)
	if not D.boot() then return false end
	local ctx = D.contexts[seat]
	if not own_page(ctx) then return false end
	return with_frame(ctx, function()
		restore_frame(draw(ctx))
		if seat == 0 then H.B738_fmc_display() else H.B738_fmc_display2() end
		return true
	end)
end

function D.selection_tick()
	if not D.boot() then return false end
	for seat = 0, 1 do
		local ctx = D.contexts[seat]
		local selecting = (ctx.env.dlnk_selected or 0) > 0
		ctx.fn.selection()
		if selecting and ctx.env.dlnk_selected == 0 and not ctx.verify then
			local e = ctx.env
			local editor = e.page_dl_cpdlc_req_ver == 1 and "page_dl_cpdlc_req"
				or (e.page_dl_atc_req_verify == 1 and "page_dl_atc_request")
				or (e.page_atc_req_ver == 1 and "page_atc_request")
			if editor then
				e.page_dl_cpdlc_req_ver, e.page_dl_atc_req_verify, e.page_atc_req_ver = 0, 0, 0
				e[editor], e.act_page = 1, 1
				local_message(ctx, "REVERIFY")
			end
		end
		if selecting and response_page(ctx.env) then D.bind_cursor(ctx) end
	end
	return true
end

local function other_aoc(seat)
	local other = D.contexts[1 - seat]
	for _, page in ipairs({"page_dl_acars", "page_dl_misc", "page_dl_rcvd_msgs", "page_dl_rcvd_msg",
		"page_dl_requests", "page_dl_wxr_req", "page_dl_wxr_info", "page_dl_fltlog", "page_dl_sensors"}) do
		if other.env[page] == 1 then return true end
	end
	return other.env.cpdlc_patch_aoc_page ~= 0
end

function D.enter_atc(seat)
	if not D.boot() then return false end
	local ctx, e = D.contexts[seat], D.contexts[seat].env
	ctx.fn.reset_fmc_pages()
	e.act_page = 1
	if H.atc_logon == "********" or H.atc_logon_state ~= 5 then e.page_atc_logon = 1
	elseif H.atc_new_msg == 1 and H.atc_msg_n > 0 then
		e.atc_msg_log_cur = H.atc_new_msg_idx > 0 and H.atc_new_msg_idx <= H.atc_msg_n and H.atc_new_msg_idx or 1
		e.page_atc_uplink = 1
		D.bind_cursor(ctx)
	elseif H.atc_new_msg ~= 0 and H.atc_msg_n > 1 then e.page_atc_log = 1
	else e.page_atc = 1 end
	H.display_update = 1
end

local function negative_key(e, key)
	return (e.page_atc_uplink == 1 and key == "5L") or (e.page_atc_verify_rsp == 1 and key == "5R")
		or (e.page_dl_cpdlc_unable == 1 and key == "5R")
		or (e.page_dl_cpdlc_message == 1 and ((H.B738DR_cmu == 1 and key == "4R")
			or (H.B738DR_cmu ~= 1 and key == "5L")))
end
local function standby_key(e, key)
	return (e.page_atc_uplink == 1 and key == "4L")
		or (e.page_dl_cpdlc_message == 1 and ((H.B738DR_cmu == 1 and key == "5R")
			or (H.B738DR_cmu ~= 1 and key == "6R")))
end
local function send_key(ctx, key)
	local e = ctx.env
	if e.cpdlc_patch_aoc_page == 2 then return key == "6R" end
	if e.cpdlc_patch_page == 6 then return key == "5R" end
	if e.page_dl_cpdlc_message == 1 then
		if H.B738DR_cmu == 1 and key == "6R" then return false end
		if H.B738DR_cmu ~= 1 and (key == "4L" or key == "4R") then return false end
	end
	for page, keys in pairs(D.native_send_keys) do
		if e[page] == 1 and keys[key] then return true end
	end
	return false
end

function D.lsk(seat, key)
	if not D.boot() then return false end
	local ctx, e = D.contexts[seat], D.contexts[seat].env
	if not own_page(ctx) then return false end
	if e.page_dl_menu == 1 and key == "2L" and H.B738DR_cpdlc == 2 then
		if other_aoc(seat) then local_message(ctx, H.MCDU_IN_USE, 1)
		else D.enter_atc(seat) end
		return true
	end
	D.observe()
	if response_page(e) then D.resolve_cursor(ctx) end
	local old_kind = verify_kind(e)
	local sending = send_key(ctx, key)
	local local_weather = e.page_dl_wxr_req == 1 and key == "5R" and H.B738DR_metar_source == 0
	local needs_session = e.page_atc_req_ver == 1 or e.page_atc_free_txt == 1
		or e.page_dl_atc_req_verify == 1 or e.page_dl_cpdlc_req_ver == 1 or e.cpdlc_patch_page == 6
	if sending and needs_session and (H.atc_logon_state ~= 5 or H.atc_logon == "********") then
		local_message(ctx, "NO ATC COMM")
		return true
	end
	if sending and old_kind and not verify_current(ctx) then
		local_message(ctx, "REVERIFY")
		return true
	end
	if response_page(e) and (sending or negative_key(e, key) or standby_key(e, key)) then
		if not valid_pending(ctx, negative_key(e, key), standby_key(e, key)) then
			local_message(ctx, "MESSAGE CLOSED")
			return true
		end
		if H.B738DR_cpdlc == 1 and H.B738DR_com3_data == 0 then
			local_message(ctx, "NO COMM")
			return true
		end
	end
	if sending and not local_weather and (H.atc_resp_state ~= 0 or not D.can_submit(2)) then
		local_message(ctx, H.atc_resp_state ~= 0 and "ATC BUSY" or "NO COMM")
		return true
	end
	-- Update presentation-derived eligibility in this seat's environment at
	-- key time. It cannot inherit another CDU's last rendered action metadata.
	draw(ctx)
	if e.page_atc_uplink == 1 and key == "4R" then
		if not ctx.fn.cpdlc_patch_load_direct() then local_message(ctx, "UNLOADABLE CLEARANCE") end
		return true
	end
	local before_index = e.atc_msg_log_cur
	local before_sequence = H.atc_send_buf_n
	local own_verify_edit = e.page_atc_req_ver == 1 and key == "4L" and verify_current(ctx)
	local before_due_text = e.req_ver_due_txt
	local ui_snapshot
	if sending and not local_weather then
		if not D.begin_manual(2) then local_message(ctx, "ATC BUSY") return true end
		ui_snapshot = {state = copy(ctx.state), revision = ctx.revision, native = {}}
		for name in pairs(aliases) do ui_snapshot.native[name] = e[name] end
		for _, name in ipairs(D.native_pages) do ui_snapshot.native[name] = e[name] end
	end
	local handled = false
	if e.cpdlc_patch_aoc_page ~= 0 then handled = ctx.fn.cpdlc_patch_aoc_lsk(key)
	elseif e.page_dl_misc == 1 and key == "4R" then ctx.fn.cpdlc_patch_aoc_open() handled = true
	else handled = ctx.fn.cpdlc_patch_lsk(key) end
	if not handled then ctx.fn["key_" .. key]() end
	if ui_snapshot and not D.end_manual() then
		ctx.state, ctx.revision = ui_snapshot.state, ui_snapshot.revision
		for name, value in pairs(ui_snapshot.native) do
			H[seat == 1 and (aliases[name] or name .. "2") or name] = value
		end
		local_message(ctx, "NO COMM")
		H.display_update = 1
		return true
	end
	if e.atc_msg_log_cur ~= before_index or (not ctx.selected_id and response_page(e)) then D.bind_cursor(ctx) end
	if H.atc_send_buf_n ~= before_sequence and sending then
		ctx.verify = nil
		if e.page_atc_verify_rsp == 1 then e.page_atc_verify_rsp = 0 e.page_atc_uplink = 1 end
		if e.page_atc_req_ver == 1 then e.page_atc_req_ver = 0 e.page_atc_request = 1 e.act_page = 1 end
		if e.page_dl_atc_req_verify == 1 then e.page_dl_atc_req_verify = 0 e.page_dl_atc_request = 1 e.act_page = 1 end
	end
	if verify_kind(e) and (old_kind ~= verify_kind(e)
		or (own_verify_edit and before_due_text ~= e.req_ver_due_txt)) then snapshot(ctx) end
	if not verify_kind(e) then ctx.verify = nil end
	if e.atc_msg_log_del ~= 0 and not ctx.confirm_generation then ctx.confirm_generation = D.store_generation end
	H.display_update = 1
	return true
end

function D.navigation(seat, direction)
	if not D.boot() then return false end
	local ctx = D.contexts[seat]
	if not own_page(ctx) then return false end
	draw(ctx)
	local e = ctx.env
	e.act_page = ((e.act_page or 1) - 1 + direction) % (e.max_page or 1) + 1
	H.display_update = 1
	return true
end

function D.physical_atc(seat)
	if not D.boot() then return false end
	if H.B738DR_fmc_type == 0 or H.B738DR_cpdlc ~= 2 then return false end
	D.enter_atc(seat)
	return true
end

function D.observe()
	if not booted then return end
	local current = binding()
	if D.last_binding and current ~= D.last_binding then dirty_all() end
	D.last_binding = current
	local have_verify = false
	for _, ctx in pairs(D.contexts) do
		if ctx.verify then have_verify = true end
		if ctx.verify and ctx.verify.kind == "response" then
			D.resolve_cursor(ctx)
			if not valid_pending(ctx, false, false) then ctx.verify.dirty = true end
		end
		if ctx.env.page_dl_menu == 1 then
			ctx.env.dl_last, ctx.env.dl_last_act_page = 0, ctx.env.act_page
		else
			for index, name in ipairs(last_pages) do
				if ctx.env[name] == 1 then
					ctx.env.dl_last, ctx.env.dl_last_act_page = index, ctx.env.act_page
					break
				end
			end
		end
		if ctx.confirm_generation and ctx.confirm_generation ~= D.store_generation then
			ctx.env.atc_msg_log_del = 0 ctx.confirm_generation = nil
		end
	end
	if have_verify then
		local current_route = route_binding()
		if D.last_route and D.last_route ~= current_route then dirty_all() end
		D.last_route = current_route
	else D.last_route = nil end
end

function D.reset_all(reason)
	if not booted then return end
	D.reset_shared(reason)
	for seat = 0, 1 do
		D.page_reset(seat)
		local ctx = D.contexts[seat]
		ctx.loaded_id = nil
		local defaults = D.ui_defaults()
		for key, value in pairs(defaults) do
			if not is_page(key) then ctx.state[key] = copy(value) end
		end
		ctx.state.atc_ref_icao2, ctx.state.atc_des_icao2 = "****", "****"
		ctx.revision = ctx.revision + 1
	end
	D.last_binding, D.last_route = nil, nil
end
end
-- END CPDLC PATCH DUAL UI MODULE
