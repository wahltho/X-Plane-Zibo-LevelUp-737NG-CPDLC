-- BEGIN CPDLC PATCH DUAL SHARED MODULE
-- One aircraft transport and store owner. Protocol parsing is installed separately.
raw_table("cpdlc_dual")
cpdlc_dual = cpdlc_dual or {host = getfenv(1), contexts = {}}
do
local D = cpdlc_dual
local H = D.host
D.contexts = D.contexts or {}
D.sent_targets = D.sent_targets or {}
D.response_attributes = D.response_attributes or {}
D.store_generation = D.store_generation or 0
D.generation = D.generation or 1
D.queue = D.queue or {}
D.queue_limit = 32
local installed = false
local manual
local ids, indexes, next_id = {}, {}, 0
local response
local departures, clearances = {}, {}
local seen_departures, departure_order = {}, {}
local last_identity
local original = {}
local server_jobs = {}
local server_fields = {"server_req_type", "server_req_icao", "server_req_icao2",
	"server_req_icao3", "server_req_atis_opt"}

local function refuse(reason)
	if manual then manual.failed = true end
	return false, reason or "NO COMM"
end

local function copy(value)
	if type(value) ~= "table" then return value end
	local result = {}
	for key, item in pairs(value) do result[key] = copy(item) end
	return result
end

local function callsign()
	local value = H.atc_flt_num
	if not value or value == "--------" or value == "" then value = H.flt_num_x end
	if H.atc_flt_num == nil and H.flt_num_x == nil then value = H.cpdlc_flt_num end
	if not value or value == "--------" then return "" end
	return value
end

local function valid_callsign(value)
	return type(value) == "string" and value ~= "" and value ~= "--------"
		and not string.find(value, "[%c%s%*]")
end

local function ready()
	return H.HBDR_ready ~= nil and H.HBDR_ready ~= 0
		and H.HBDR_comm_ready ~= nil and H.HBDR_comm_ready ~= 0 and valid_callsign(callsign())
end

local function identity()
	local fields = {"B738DR_cpdlc", "B738DR_cmu", "atc_logon", "atc_flt_num",
		"flt_num_x", "atc_ref_icao", "atc_des_icao", "rte12_act", "ref_icao",
		"des_icao", "ref_icao7", "des_icao7"}
	local result = {}
	for _, key in ipairs(fields) do result[#result + 1] = tostring(H[key]) end
	return table.concat(result, "|")
end

local function reconcile_identity()
	-- A manual facility switch owns both envelopes until end_manual commits.
	if not manual and last_identity and identity() ~= last_identity then
		D.reset_shared("identity/configuration change")
	end
end

local function weather_owner()
	local job = H.server_req_status == 1 and server_jobs[1] or nil
	if job and not job.sim then return job end
	return D.weather or D.atis_retry
end

local function weather_packet(target, value)
	local owner = weather_owner()
	if owner and owner.generation ~= D.generation then return nil end
	return {to = target, type = "inforeq", packet = value,
		generation = owner and owner.generation, callsign = owner and owner.callsign}
end

local function bind_weather(envelope)
	D.weather = envelope
	local job = H.server_req_status == 1 and server_jobs[1] or nil
	if job and not job.sim then job.envelope = envelope end
end

local function stale_server_owner()
	local job = H.server_req_status == 1 and server_jobs[1] or nil
	if not job or job.sim or job.generation == D.generation then return false end
	-- The native INFO parser can advance the METAR counter after reset. Drain
	-- its published result without allowing that counter to start another send.
	H.atc_atis_req_n, H.acars_atis_req_n, H.acars_metar_req_n = 0, 0, 0
	return true
end

function D.weather_report_matches(icao, kind)
	local job = H.server_req_status == 1 and server_jobs[1] or nil
	local item = D.weather
	if not job or job.sim or not item or not item.published or job.envelope ~= item then return false end
	local command, station = string.match(item.packet, "^(%u+) (%u%u%u%u)")
	local expected = command == "METAR" and "METAR" or "ATIS"
	return station == icao and kind == expected
end

function D.complete_weather(source)
	local job = H.server_req_status == 1 and server_jobs[1] or nil
	local item = D.weather
	if not job or job.sim or not item or not item.published or job.envelope ~= item then return end
	local kind = H.server_req_type[1]
	if not ((source == 3 and (kind == 1 or kind == 2)) or (source == 2 and kind == 3)) then return end
	-- INFO has been stored by the native parser, not merely taken from the
	-- outbox. Preserve its METAR index advance, but release the receive latch.
	H.receive_msg, H.acars_timeout_timer = 0, 0
	H.acars_atis_status = kind == 1 and 0 or 5
	stale_server_owner()
	D.weather, job.envelope = nil, nil
end

local function discard_server_jobs()
	local count, kept, fields = H.server_req_n or 0, {}, {}
	local active = H.server_req_status == 1
	local published = D.weather and D.weather.published
		and ((H.receive_msg or 0) ~= 0 or (H.acars_atis_status or 0) ~= 0)
	local sim_active = H.receive_msg == 9 or (active and H.server_req_type and H.server_req_type[1] == 0)
	for _, key in ipairs(server_fields) do fields[key] = {} end
	local retained_active = false
	for index = 1, count do
		local sim = H.server_req_type and H.server_req_type[index] == 0
		-- SIM weather has no Hoppie identity. A published network owner may drain,
		-- but no queued network job is allowed to acquire the new generation.
		if sim or (index == 1 and active and published) then
			kept[#kept + 1] = server_jobs[index] or {sim = sim}
			for _, key in ipairs(server_fields) do fields[key][#kept] = H[key] and H[key][index] end
			if index == 1 and active then retained_active = true end
		end
	end
	for _, key in ipairs(server_fields) do H[key] = fields[key] end
	server_jobs, H.server_req_n = kept, #kept
	H.server_req_status = retained_active and 1 or 0
	if not sim_active and not published then
		H.receive_msg, H.acars_atis_status, H.acars_timeout_timer = 0, 0, 0
	end
	H.atc_atis_state = 0
	H.atc_atis_req_n, H.acars_atis_req_n, H.acars_metar_req_n = 0, 0, 0
	if H.acars_metar_req_send then H.acars_metar_req_send = {0, 0, 0} end
	return published
end

local function dirty_contexts()
	for _, ctx in pairs(D.contexts) do
		if ctx.verify then ctx.verify.dirty = true end
	end
end

function D.can_submit(n)
	reconcile_identity()
	n = n or 1
	local used = #D.queue + (manual and #manual.batch or 0)
	return type(n) == "number" and n >= 1 and n == math.floor(n)
		and ready() and used + n <= D.queue_limit
end

function D.submit(batch)
	if type(batch) ~= "table" or #batch == 0 then return refuse("INVALID PACKET") end
	if not D.can_submit(#batch) then if manual then manual.failed = true end return false, "NO COMM" end
	local prepared = {}
	for _, item in ipairs(batch) do
		if type(item) ~= "table" or type(item.to) ~= "string" or item.to == "" or string.find(item.to, "*", 1, true)
			or string.find(item.to, "--", 1, true) or type(item.packet) ~= "string" or item.packet == ""
			or string.find(item.to, "[%c%s/]")
			or (item.type ~= "cpdlc" and item.type ~= "telex" and item.type ~= "inforeq")
			or (item.generation and item.generation ~= D.generation) then
			if manual then manual.failed = true end
			return false, "INVALID PACKET"
		end
		local envelope = copy(item)
		envelope.callsign = item.callsign or callsign()
		if not valid_callsign(envelope.callsign) then
			if manual then manual.failed = true end return false, "NO COMM"
		end
		envelope.generation = D.generation
		prepared[#prepared + 1] = envelope
	end
	if manual then
		if #manual.batch + #prepared > manual.capacity then manual.failed = true return false, "NO COMM" end
		for _, item in ipairs(prepared) do manual.batch[#manual.batch + 1] = item end
	else
		for _, item in ipairs(prepared) do D.queue[#D.queue + 1] = item end
	end
	return true, prepared
end

local function empty_mailbox()
	return H.HBDR_poll_send_message_to == "" and H.HBDR_poll_send_message_type == ""
		and H.HBDR_poll_send_message_packet == ""
end

local function sync_callsign()
	local value = callsign()
	if not empty_mailbox() then
		local item = D.published
		if not item then return end
		-- A cleared component is a partial takeover, but a conflicting component
		-- belongs to an unknown writer. Never relabel that writer's envelope.
		for key, expected in pairs({HBDR_poll_send_message_to = item.to,
			HBDR_poll_send_message_type = item.type, HBDR_poll_send_message_packet = item.packet}) do
			if H[key] ~= "" and H[key] ~= expected then
				D.published = nil
				return
			end
		end
		value = item.callsign
	end
	if H.HBDR_ready == nil or H.HBDR_ready == 0 or H.HBDR_send_callsign == nil then return end
	if not valid_callsign(value) then return end
	local pending = H.HBDR_send_callsign
	if pending ~= value and (pending ~= "" or H.HBDR_callsign ~= value) then
		-- Identity bootstraps the bridge; comm_ready is only a message-send gate.
		H.HBDR_send_callsign = value
	end
end

function D.flush()
	if manual then return false end
	reconcile_identity()
	sync_callsign()
	if not empty_mailbox() then return false end
	D.published = nil
	if not ready() then return false end
	while #D.queue > 0 do
		-- The native poll runs after the first flush. Give a cancellation
		-- already in the inbox priority over an unpublished reply.
		if response and D.queue[1] == response.envelope and D.withdrawal_waiting(response) then return false end
		local item = table.remove(D.queue, 1)
		if item.generation == D.generation then
			H.HBDR_send_callsign = item.callsign
			H.hbdr_callsign_old = item.callsign
			H.HBDR_poll_send_message_to = item.to
			H.HBDR_poll_send_message_type = item.type
			H.HBDR_poll_send_message_packet = item.packet
			item.published = true
			D.published = item
			if item.predep then departures[item.message_id] = item end
			if D.logon == item and H.atc_logon == item.to
				and (H.atc_logon_state == 1 or H.atc_logon_state == 2) then
				H.atc_logon_timer = item.logon_timer
			end
			return true
		end
	end
	return false
end

local function sequence()
	return ((tonumber(H.atc_send_buf_n) or 1) - 1) % 2000 + 1
end

local function packet(text, rsp, up, down, has_reference)
	local attribute = rsp == 0 and (text == "LOGOFF" and "NE" or "N") or "Y"
	return "/data2/" .. tostring(down) .. "/" .. ((has_reference or up ~= 0) and tostring(up) or "") .. "/" .. attribute .. "/" .. text
end

local function cpdlc_enabled()
	return H.B738DR_cpdlc ~= 0 and (H.B738DR_cpdlc ~= 1 or H.B738DR_com3_data ~= 0)
end

local function send_row(index, target)
	reconcile_identity()
	if response or not cpdlc_enabled() or H.atc_logon_state ~= 5 or type(index) ~= "number"
		or index ~= math.floor(index) or index < 1 or index > (H.atc_msg_n or 0)
		or H.atc_msg_rcv_snd[index] ~= 1 or type(H.atc_msg_txt[index]) ~= "string"
		or type(H.atc_msg_cpdlc_dn[index]) ~= "number" or type(H.atc_msg_cpdlc_up[index]) ~= "number" then
		return refuse()
	end
	local down = H.atc_msg_cpdlc_dn[index]
	local text = packet(H.atc_msg_txt[index], H.atc_msg_rsp[index], H.atc_msg_cpdlc_up[index], down)
	local ok, accepted = D.submit({{to = target, type = "cpdlc", packet = text}})
	if not ok then return false end
	local id = D.message_id(index)
	D.sent_targets[id] = target
	accepted[1].message_id = id
	H.atc_send_buf, H.atc_send_buf_n = text, sequence() % 2000 + 1
	if (H.atc_resp_state or 0) == 4 then
		D.capture_response(accepted[1], {state = 4, remaining = H.atc_resp_state_timer or 2,
			row_id = id, generation = D.generation, msg = "", status = 0})
	end
	return true
end

local function retire_logon_attempt(keep)
	-- A new CPDLC attempt does not replace independent AOC/weather ownership.
	for position = #D.queue, 1, -1 do
		local item = D.queue[position]
		if item.type == "cpdlc" and item ~= keep then
			local index = indexes[item.message_id]
			if index then H.atc_msg_status[index], H.atc_msg_timer[index] = 12, 0 end
			table.remove(D.queue, position)
		end
	end
	D.logoff_retry = nil
	if response and response.envelope.type == "cpdlc" then D.cancel_response() end
	dirty_contexts()
end

local function send_direct(text, rsp, up, target)
	reconcile_identity()
	if not cpdlc_enabled() or type(text) ~= "string" or text == ""
		or type(up) ~= "number" or up < 0 or up ~= math.floor(up) then return refuse() end
	if target == "****" then target = H.atc_logon end
	if up == 0 and text == "REQUEST LOGON" and H.atc_logon_state ~= 1 then return refuse() end
	local candidate
	local state = H.atc_resp_state
	local zero_response = up == 0 and text ~= "LOGOFF" and text ~= "REQUEST LOGON"
		and (state == 1 or state == 2 or state == 3) and (H.atc_resp_state_idx or 0) > 0
	if up ~= 0 or zero_response then
		candidate = D.response_candidate(text, up, target)
		if not candidate then return refuse("MESSAGE CLOSED") end
	elseif text ~= "REQUEST LOGON" and text ~= "LOGOFF" and H.atc_logon_state ~= 5 then
		return refuse()
	elseif text == "LOGOFF" and response then
		if manual then manual.failed = true return false end
		D.cancel_response()
	end
	local down = sequence()
	local value = packet(text, rsp, up, down, candidate ~= nil)
	local ok, accepted = D.submit({{to = target, type = "cpdlc", packet = value}})
	if not ok then
		if text == "LOGOFF" and not manual then
			D.logoff_retry = {text = text, rsp = rsp, up = up, target = target,
				callsign = callsign(), generation = D.generation}
		end
		return false
	end
	H.atc_send_buf, H.atc_send_buf_n = value, down % 2000 + 1
	if up == 0 and text == "REQUEST LOGON" then
		if not manual then retire_logon_attempt(accepted[1]) end
		accepted[1].logon_timer = H.atc_logon_timer or 2
		D.logon = accepted[1]
	end
	if candidate then D.capture_response(accepted[1], candidate) end
	return true
end

local function send_atis(network, icao, target)
	reconcile_identity()
	if type(icao) ~= "string" or icao == "" or icao == "----" or icao == "****" then return refuse() end
	local stage = math.max(0, (H.atc_atis_state or 0) - 1)
	local station, suffix = icao, ""
	if network == "IVAO" then
		if stage == 2 then suffix = H.atc_req_atis_opt2 == 1 and "_GND" or "_APP"
		elseif stage == 1 then suffix = "_TWR" end
	elseif stage == 1 then suffix = H.atc_req_atis_opt2 == 1 and "_D" or "_A" end
	local item = weather_packet(target, network .. "ATIS " .. station .. suffix)
	if not item then return refuse() end
	local ok, accepted = D.submit({item})
	if not ok then
		D.atis_retry = {network = network, icao = icao, target = target,
			generation = item.generation or D.generation, callsign = item.callsign or callsign()}
		return false
	end
	H.atc_atis_state = stage
	if suffix == "_D" then station = station .. "-DEP"
	elseif suffix == "_A" then station = station .. "-ARR"
	else station = station .. string.gsub(suffix, "_", "-") end
	H.atc_req_atis_icao3 = station
	bind_weather(accepted[1])
	D.atis_retry = nil
	return true
end

function D.message_id(index) return ids[index] end
function D.message_index(id) return id and indexes[id] or nil end
function D.message_target(index) return D.sent_targets[ids[index]] end

function D.response_class(index)
	local raw = H.atc_msg_rsp[index] or 0
	if raw ~= 0 or H.atc_msg_rcv_snd[index] ~= 0 or not D.legacy_effective_rsp then return raw end
	local attribute = D.response_attributes[ids[index]]
	-- I06's legacy PDC/CLD exception applies only to a missing attribute.
	-- Explicit N/NE, unknown attributes and INFO never request a response.
	if attribute ~= nil and attribute ~= "" then return raw end
	-- I06 can infer an answer only for a recognized clearance or its
	-- verified session-only exception, not for incidental PDC references.
	local kind = D.predep_header(H.atc_msg_txt[index] or "", H.atc_msg_from[index], attribute)
	if kind == "clearance" then return 2 end
	if kind == "session" then return D.legacy_effective_rsp(index) end
	return raw
end

function D.record_response_attribute(index, attribute)
	local id = ids[index]
	if id then D.response_attributes[id] = attribute end
end

function D.install_shared()
	if installed then return end
	installed = true
	for index = 1, H.atc_msg_n or 0 do
		next_id = next_id + 1
		ids[index], indexes[next_id] = next_id, index
	end
	H.send_cpdlc = function(index) return send_row(index, H.atc_logon) end
	H.send_cpdlc_to = function(index, target)
		reconcile_identity()
		if H.atc_logon_state ~= 5 then return refuse() end
		return send_row(index, target)
	end
	H.send_cpdlc_direct = send_direct
	H.send_telex = function(text, target)
		local ok, accepted = D.submit({{to = target, type = "telex", packet = text}})
		if ok and (H.atc_resp_state or 0) == 4 then
			D.capture_response(accepted[1], {state = 4, remaining = H.atc_resp_state_timer or 2,
				generation = D.generation, msg = "", status = 0})
		end
		return ok, accepted
	end
	H.send_predep = function(text, target)
		local ok, accepted = H.send_telex(text, target)
		if ok and H.atc_logon_state == 0 then
			local item = accepted[1]
			item.predep, item.message_id = true, ids[1]
			item.origin = string.match(text, " AT (%u%u%u%u) STAND ")
		end
		return ok, accepted
	end
	H.send_ivao_atis = function(icao, target) return send_atis("IVAO", icao, target) end
	H.send_vatsim_atis = function(icao, target) return send_atis("VAT", icao, target) end
	H.send_metar = function(icao, target)
		reconcile_identity()
		if type(icao) ~= "string" or icao == "" or icao == "----" or icao == "****" then return refuse() end
		local item = weather_packet(target, "METAR " .. icao)
		if not item then return refuse() end
		local ok, accepted = D.submit({item})
		if ok then H.atc_atis_state = 0 bind_weather(accepted[1]) end
		return ok
	end
	D.install_store()
	D.install_callbacks()
	last_identity = identity()
end

local store_fields = {"atc_msg_time", "atc_msg_from", "atc_msg_status", "atc_msg_rcv_snd",
	"atc_msg_txt", "atc_msg_cpdlc_dn", "atc_msg_cpdlc_up", "atc_msg_rsp", "atc_msg_timer"}
local saved_fields = {"atc_msg_n", "atc_msg_log_cur", "atc_msg_log_del", "atc_new_msg_idx",
	"atc_send_buf", "atc_send_buf_n", "atc_logon", "atc_logon_mod", "atc_logon_state",
	"atc_logon_timer", "atc_logoff_timer", "atc_resp_state", "atc_resp_state_idx",
	"atc_resp_state_msg", "atc_resp_state_status", "atc_resp_state_timer", "atc_response",
	"fmc_message", "fmc_message2", "fmc_message_warn", "fmc_message_warn2",
	"fmc_message_num", "fmc_message_num2", "fmc_message_warn_dis", "fmc_message_warn_dis2",
	"B738DR_fmc_message_warn", "B738DR_fmc_message_warn2", "fms_msg_sound",
	"server_req_n", "server_req_status", "server_req_type", "server_req_icao",
	"server_req_icao2", "server_req_icao3", "server_req_atis_opt"}
local store_table

local function close_selection(ctx)
	local e = ctx.env
	local legacy = e.page_dl_cpdlc_message == 1 or e.page_dl_cpdlc_unable == 1
	local fans = e.page_atc_uplink == 1 or e.page_atc_reject == 1 or e.page_atc_verify_rsp == 1
	for _, key in ipairs({"page_atc_uplink", "page_atc_reject", "page_atc_verify_rsp",
		"page_dl_cpdlc_message", "page_dl_cpdlc_unable"}) do e[key] = 0 end
	if legacy then e.page_dl_cpdlc_atc_log = 1 end
	if fans then e.page_atc_log = 1 end
	e.atc_msg_log_cur, e.atc_uplink_pending_menu, e.atc_proc_dir = 0, 0, ""
	e.uplink_reject_due, e.uplink_reject_due_txt = 0, ""
	ctx.selected_id = nil
	if ctx.verify and ctx.verify.selected then ctx.verify.dirty = true end
end

function D.bind_cursor(ctx)
	local id = ids[ctx.env.atc_msg_log_cur]
	if ctx.selected_id ~= id and ctx.verify then ctx.verify.dirty = true end
	ctx.selected_id = id
	return id
end

function D.resolve_cursor(ctx)
	local e = ctx.env
	if not ctx.selected_id and (e.atc_msg_log_cur or 0) > 0 then D.bind_cursor(ctx) end
	local index = D.message_index(ctx.selected_id)
	if ctx.selected_id and not index then close_selection(ctx)
	elseif index then e.atc_msg_log_cur = index
	elseif e.page_atc_uplink == 1 or e.page_atc_reject == 1 or e.page_atc_verify_rsp == 1
		or e.page_dl_cpdlc_message == 1 or e.page_dl_cpdlc_unable == 1 then close_selection(ctx) end
	if ctx.loaded_id and not indexes[ctx.loaded_id] then ctx.loaded_id = nil end
	e.cpdlc_patch_loaded_msg = indexes[ctx.loaded_id] or 0
	return index or 0
end

local function bind_all()
	for _, ctx in pairs(D.contexts) do
		if not ctx.selected_id then D.bind_cursor(ctx) end
		if not ctx.loaded_id then ctx.loaded_id = ids[ctx.env.cpdlc_patch_loaded_msg] end
	end
end

local function changed_store()
	indexes = {}
	for index, id in ipairs(ids) do indexes[id] = index end
	D.store_generation = D.store_generation + 1
	for _, ctx in pairs(D.contexts) do
		D.resolve_cursor(ctx)
		ctx.confirm_generation = nil
		ctx.env.atc_msg_log_del = 0
	end
	if response and ((response.message_id and not indexes[response.message_id])
		or (response.row_id and not indexes[response.row_id])) then D.cancel_response() end
	store_table = H.atc_msg_txt
end

local function erase_row(index)
	local count = H.atc_msg_n or 0
	if type(index) ~= "number" or index < 1 or index > count then return false end
	bind_all()
	local removed = table.remove(ids, index)
	departures[removed], clearances[removed] = nil, nil
	D.sent_targets[removed] = nil
	D.response_attributes[removed] = nil
	for position = #D.queue, 1, -1 do
		if D.queue[position].message_id == removed then table.remove(D.queue, position) end
	end
	for _, key in ipairs(store_fields) do
		local values = H[key]
		for position = index, count - 1 do values[position] = values[position + 1] end
		values[count] = nil
	end
	H.atc_msg_n = count - 1
	if H.atc_msg_log_cur == index then H.atc_msg_log_cur = 0
	elseif (H.atc_msg_log_cur or 0) > index then H.atc_msg_log_cur = H.atc_msg_log_cur - 1 end
	if (H.atc_new_msg_idx or 0) >= index then H.atc_new_msg_idx = 0 end
	changed_store()
	return true
end

function D.install_store()
	for _, key in ipairs(store_fields) do H[key] = H[key] or {} end
	store_table = H.atc_msg_txt
	H.atc_msg_shift = function()
		bind_all()
		local count = H.atc_msg_n or 0
		for _, key in ipairs(store_fields) do
			for index = count + 1, 2, -1 do H[key][index] = H[key][index - 1] end
		end
		next_id = next_id + 1
		table.insert(ids, 1, next_id)
		H.atc_msg_n = count + 1
		if (H.atc_msg_log_cur or 0) > 0 then H.atc_msg_log_cur = H.atc_msg_log_cur + 1 end
		changed_store()
		if response and response.message_id then H.atc_resp_state_idx = indexes[response.message_id] or 0 end
	end
	H.del_msg_log = erase_row
	H.del_msg_log_all = function()
		local index = 1
		while index <= (H.atc_msg_n or 0) do
			local status = H.atc_msg_status[index]
			if status ~= 0 and status ~= 2 and status ~= 3 and status ~= 8 and status ~= 10 then erase_row(index)
			else index = index + 1 end
		end
	end
end

local function clear_response_fields()
	H.atc_resp_state, H.atc_resp_state_idx, H.atc_resp_state_timer = 0, 0, 0
	H.atc_resp_state_msg, H.atc_resp_state_status, H.atc_response = "", 0, 0
end

function D.cancel_response()
	if response and response.envelope and not response.envelope.published then
		for index = #D.queue, 1, -1 do
			if D.queue[index] == response.envelope then table.remove(D.queue, index) end
		end
	end
	response, D.response = nil, nil
	clear_response_fields()
end

function D.validate_response(owner, index)
	local status, class = H.atc_msg_status[index], D.response_class(index)
	if status ~= 0 and status ~= 2 and status ~= 3 then return false end
	local text = string.upper((string.gsub(owner.text or "", "^%s*(.-)%s*$", "%1")))
	local word = string.match(text, "^([A-Z]+)")
	if owner.state == 2 then return text == "STANDBY" and status ~= 3 and class ~= 0 end
	if owner.state == 1 then
		return (class == 1 and text == "AFFIRM") or (class == 2 and text == "WILCO")
			or (class == 3 and text == "ROGER") or (class == 4 and text == "ACCEPT")
	end
	if owner.state ~= 3 then return false end
	if text ~= word and string.sub(text, #(word or "") + 1, #(word or "") + 1) ~= " " then return false end
	return (class == 1 and word == "NEGATIVE") or (class == 2 and word == "UNABLE")
		or (class == 3 and H.B738DR_cpdlc ~= 2 and word == "UNABLE")
		or (class == 4 and (word == "NEGATIVE" or word == "UNABLE"))
end

-- Classify before the native store or I06 can infer an actionable response.
-- A status report or a bare header is readable, not a departure clearance.
local predep_fields = {ROUT = true, CLRD = true, VECT = true}
local predep_subject = {PREDEP = true, DEPARTURE = true, CLEARANCE = true, IS = true}

local function addressed_text(text)
	return string.upper(text):gsub("@", ""):gsub("%s+", " "):match("^%s*(.-)%s*$"):gsub("%.$", "")
end

function D.predep_header(text, sender, attribute)
	local words = {}
	for word in string.gmatch(string.upper(text), "[^%s@$]+") do
		words[#words + 1] = word
	end
	if words[#words] then words[#words] = words[#words]:gsub("%.$", "") end
	local function airport(word) return word and string.match(word, "^%u%u%u%u$") end
	local function runway(word)
		local number = string.match(word or "", "^(%d%d)[LRC]?$")
		return number and number >= "01" and number <= "36"
	end
	local first, origin, pos = words[1], nil, 2
	local prefix = (first or ""):match("^[%u%d]+")
	if prefix == "FSM" or ((prefix == "CLD" or prefix == "PDC") and first ~= prefix) then
		return "notice"
	end
	if airport(first) and (words[2] or ""):match("^[%u%d]+") == "PDC" and words[2] ~= "PDC" then
		return "notice"
	end
	if airport(first) and words[2] == "PDC" then
		origin = first
	elseif first ~= "CLD" and first ~= "PDC" then
		if words[2] ~= "CLRD" then return nil end
		-- The CDU removes @ rather than splitting on it. A truncated
		-- or visually ambiguous addressed grant must remain read-only.
		if addressed_text(text) ~= table.concat(words, " ") or attribute == "" then return "notice" end
		pos = 1
	elseif first == "CLD" and string.match(words[pos] or "", "^%d%d%d%d$") then
		local time = words[pos]
		if time:sub(1, 2) > "23" or time:sub(3) > "59" or
			not string.match(words[pos + 1] or "", "^%d%d%d%d%d%d$") or
			not airport(words[pos + 2]) then return "notice" end
		origin, pos = words[pos + 2], pos + 3
	elseif airport(words[pos]) and not predep_fields[words[pos]] and words[pos] ~= "WAIT" and
		words[pos + 1] ~= "CLEARANCE" then
		origin, pos = words[pos], pos + 1
	end
	local pdc = first == "PDC" or words[pos] == "PDC"
	if words[pos] == "PDC" then pos = pos + 1 end
	local token = words[pos]
	-- A verified I06 installation can interpret an unmarked four-letter
	-- payload in the active session. It cannot prove a standalone clearance.
	if D.legacy_effective_rsp and attribute == "" and airport(token) and (not origin or origin == sender)
		and token ~= "HOLD" and token ~= "VOID" and token ~= "STOP" and token ~= "DENY"
		and not predep_fields[token] and token ~= "WAIT" and token ~= sender
		and token ~= H.ref_icao and token ~= H.atc_ref_icao
		and words[pos + 1] == "CLEARANCE" and not words[pos + 2]
		and H.atc_logon_state == 5 and H.atc_logon == sender then return "session" end
	local addressed = pos == 1
	if addressed or (pdc and string.match(token or "", "^%d%d%d$")) then
		-- The PDC sequence is not an MRN. Require the addressed clearance,
		-- not just a destination or a squawk mentioned in a remark.
		local flight = words[pos + 1] or ""
		local joined = string.match(flight, "^(%u[%u%d]+)CLRD$")
		if addressed then flight, pos = first, 2
		elseif joined then flight, pos = joined, pos + 1
		elseif words[pos + 2] == "CLRD" then pos = pos + 2
		else return "notice" end
		local destination, sid = words[pos + 2], words[pos + 6] or ""
		if #flight > 8 or not string.match(flight, "^%u[%u%d]+$") or
			words[pos + 1] ~= "TO" or not airport(destination) or
			words[pos + 3] ~= "OFF" or not runway(words[pos + 4]) or words[pos + 5] ~= "VIA" or
			#sid > 8 or not string.match(sid, "^[%u%d]+$") or sid == "SQUAWK" or sid == "RMK" or
			sid == "WAIT" or sid == "PENDING" or sid == "STANDBY" or sid == "UNKNOWN" or sid == "NONE" then
			return "notice"
		end
		pos = pos + 7
		if addressed then
			if words[pos] ~= "INIT" or words[pos + 1] ~= "CLB" or
				not string.match(words[pos + 2] or "", "^%d%d%d%d?%d?FT$") then return "notice" end
			pos = pos + 3
		else
			if words[pos] == "TRANSITION" and string.match(words[pos + 1] or "", "^%u%u%u%u%u$") then pos = pos + 2 end
			if words[pos] == "IL" and string.match(words[pos + 1] or "", "^%d%d%d%d$") and words[pos + 2] == "FT" then
				pos = pos + 3
			end
		end
		if words[pos] ~= "SQUAWK" or not string.match(words[pos + 1] or "", "^[0-7][0-7][0-7][0-7]$") then
			return "notice"
		end
		if addressed and (words[pos + 2] ~= "NEXT" or words[pos + 3] ~= "FREQ" or
			not string.match(words[pos + 4] or "", "^%d%d%d%.%d%d%d$") or words[pos + 5]) then return "notice" end
		-- A terminal status following a quoted clearance overrides the grant.
		local after_not = false
		for i = pos + 2, #words do
			for status in words[i]:gmatch("[%u%d]+") do
				if status == "CANCELLED" or status == "CANCELED" or status == "REVOKED" or
					status == "REJECTED" or status == "DENIED" or status == "EXPIRED" or
					(after_not and status == "CLEARED") then return "notice" end
				after_not = status == "NOT"
			end
		end
		return "clearance", origin, flight, destination, addressed
	end
	while predep_subject[words[pos]] do pos = pos + 1 end
	local key, a, b = words[pos], words[pos + 1], words[pos + 2]
	pos = pos + 1
	if key == "VECT" and a == "TO" and string.match(b or "", "^%u%u%u%u%u$") then
		pos = pos + 2
	elseif (key == "CLEARED" or key == "ROUT" or key == "CLRD") and a == "AS" and b == "FILED" then
		pos = pos + 2
		if words[pos] == "RWY" and runway(words[pos + 1]) and words[pos + 2] == "NOT" and words[pos + 3] == "AVAILABLE" then
			pos = pos + 4
		end
	elseif key ~= "CLEARED" then return "notice" end
	if words[pos] then return "notice" end
	return "clearance", origin
end

-- A PREDEP TELEX carries no wire MIN. Only a unique, published request
-- to the actual origin can authorize a standalone clearance.
function D.match_predep(message, sender, airport, flight, destination, addressed)
	if H.atc_logon_state ~= 0 or identity() ~= last_identity or not cpdlc_enabled() then return end
	if message.response ~= 2 and message.response ~= 4 and not (flight and message.response == 3)
		and not (message.attribute == "" and D.legacy_effective_rsp) then return end
	-- Use the validated display tokens, including across resets.
	local text = addressed and addressed_text(message.text) or string.upper(message.text):gsub("%s+", " ")
	-- A local log number is not a transmitted MIN. Never match a numbered
	-- reply to it, or let a replay acquire a later request in this flight.
	if message.has_reference and message.reference ~= 0 then return end
	local scope = sender .. "/" .. tostring(message.sequence) .. "/"
	local key = scope .. text
	if seen_departures[key] then return end
	seen_departures[key] = {}
	departure_order[#departure_order + 1] = key
	if #departure_order > 128 then seen_departures[table.remove(departure_order, 1)] = nil end
	for _, receipt in pairs(seen_departures) do
		if receipt.scope == scope and receipt.generation == D.generation then return end
	end
	local found
	for id, item in pairs(departures) do
		local index = indexes[id]
		if index and item.generation == D.generation and item.to == sender
			and H.atc_msg_rcv_snd[index] == 1 and H.atc_msg_status[index] == 9
			and H.atc_msg_timer[index] > 0 and H.atc_msg_txt[index] == item.packet then
			if found then return end
			found = item
		end
	end
	if not found or (airport and airport ~= found.origin) then return end
	if flight then
		for _, proof in pairs(clearances) do
			if proof.from == sender and proof.up == message.sequence then return end
		end
		local requested, target = string.match(string.upper(found.packet),
			"^REQUEST PREDEP CLEARANCE (%w+) %w+ TO (%u%u%u%u) AT %u%u%u%u STAND ")
		if flight ~= requested or destination ~= target then return end
	end
	-- Reserve the MIN only after binding a bare addressed clearance. A
	-- corrected, previously unmatched notice may still bind, but a second
	-- format must not acquire the same reply reference.
	if addressed then
		seen_departures[key] = {scope = scope, generation = D.generation}
	end
	return found
end

function D.bind_predep(item)
	local index = indexes[item.message_id]
	departures[item.message_id] = nil
	H.atc_msg_status[index], H.atc_msg_timer[index] = 11, 0
	clearances[ids[1]] = {generation = D.generation, from = item.to, up = H.atc_msg_cpdlc_up[1],
		down = H.atc_msg_cpdlc_dn[1], rsp = D.response_class(1), text = H.atc_msg_txt[1],
		flight = item.packet:upper():match("^REQUEST PREDEP CLEARANCE (%w+) ")}
end

local function clearance_row(proof, index)
	local status = index and H.atc_msg_status[index]
	return (status == 0 or status == 2 or status == 3)
		and H.atc_msg_rcv_snd[index] == 0 and H.atc_msg_from[index] == proof.from
		and H.atc_msg_cpdlc_up[index] == proof.up and H.atc_msg_cpdlc_dn[index] == proof.down
		and H.atc_msg_txt[index] == proof.text
end

local function close_clearance(id, index)
	local final = 6
	if response and response.message_id == id then
		if response.envelope.published then
			H.atc_msg_txt[index] = response.msg
			if response.state ~= 2 then final = response.status end
		end
		D.cancel_response()
	end
	clearances[id] = nil
	H.atc_msg_status[index], H.atc_msg_timer[index] = final, 0
	for _, ctx in pairs(D.contexts) do
		if ctx.selected_id == id and ctx.verify then ctx.verify.dirty = true end
	end
end

function D.withdraw_predep(sender, reference, flight)
	if identity() ~= last_identity then return end
	-- A reused MIN cannot safely identify one of several open clearances.
	-- Close every matching reply right, never another station or flight.
	for id, proof in pairs(clearances) do
		local index = indexes[id]
		if proof.generation == D.generation and proof.from == sender and proof.up == reference
			and proof.flight == flight and clearance_row(proof, index) then
			close_clearance(id, index)
		end
	end
end

local function reply_authority(index, published)
	local status = H.atc_msg_status[index]
	if status ~= 0 and status ~= 2 and status ~= 3 then return end
	local proof = clearances[ids[index]]
	if D.response_class(index) == 0 then return end
	if not proof and H.atc_logon_state == 5 and H.atc_msg_from[index] == H.atc_logon then return "session" end
	-- The native 100 s counter can reach zero while an uplink stays OPEN.
	-- Only the outgoing PREDEP request needs a live timer for initial matching.
	if proof and H.atc_logon_state == 0 and proof.generation == D.generation
		and identity() == last_identity and (published or cpdlc_enabled())
		and clearance_row(proof, index) and proof.rsp == D.response_class(index)
		and (proof.rsp == 2 or proof.rsp == 3 or proof.rsp == 4) then return proof end
end

function D.reply_authority(index)
	return reply_authority(index, false)
end

function D.response_candidate(text, up, target)
	if response then return nil end
	local index = H.atc_resp_state_idx or 0
	local status = H.atc_msg_status[index]
	local state = H.atc_resp_state
	local authority = D.reply_authority(index)
	if not authority or not ids[index]
		or H.atc_msg_rcv_snd[index] ~= 0 or H.atc_msg_from[index] ~= target
		or H.atc_msg_cpdlc_up[index] ~= up or D.response_class(index) == 0
		or (status ~= 0 and status ~= 2 and status ~= 3)
		or (state ~= 1 and state ~= 2 and state ~= 3) then return nil end
	local candidate = {message_id = ids[index], id = ids[index], target = target, from = target, authority = authority,
		up = up, mrn = up, rsp = D.response_class(index), state = state, text = text,
		msg = H.atc_resp_state_msg, status = H.atc_resp_state_status,
		remaining = H.atc_resp_state_timer or 2, generation = D.generation}
	if D.validate_response and not D.validate_response(candidate, index) then return nil end
	return candidate
end

function D.capture_response(envelope, candidate)
	candidate.envelope = envelope
	response, D.response = candidate, candidate
	return candidate
end

local function valid_response(owner)
	if owner.generation ~= D.generation then return false end
	if owner.row_id and not indexes[owner.row_id] then return false end
	if not owner.message_id then return true end
	local index = indexes[owner.message_id]
	if not index then return false end
	local status = H.atc_msg_status[index]
	-- A radio change can prevent publication, not undo a bridge handoff.
	-- Continue to check the exact owner and row until the status is recorded.
	return reply_authority(index, owner.envelope.published) == owner.authority
		and H.atc_msg_rcv_snd[index] == 0 and H.atc_msg_from[index] == owner.from
		and H.atc_msg_cpdlc_up[index] == owner.up and D.response_class(index) == owner.rsp
		and (status == 0 or status == 2 or status == 3)
		and (not D.validate_response or D.validate_response(owner, index))
end

local function publish_response_fields()
	if not response then clear_response_fields() return end
	H.atc_resp_state = response.state
	H.atc_resp_state_idx = indexes[response.message_id] or 0
	H.atc_resp_state_timer = response.remaining
	H.atc_resp_state_msg, H.atc_resp_state_status = response.msg or "", response.status or 0
	H.atc_response = response.state
end

function D.reset_shared(reason)
	D.generation = D.generation + 1
	-- A reset revokes authority, but an already seen clearance can still be
	-- redelivered by the bridge after the next request.
	-- Do not let a later logon at the same station inherit a standalone CLD.
	local replaced = store_table ~= H.atc_msg_txt or #ids ~= (H.atc_msg_n or 0)
	for id, proof in pairs(clearances) do
		if replaced then
			-- A copied store has no stable indices. Retire only exact surviving
			-- rows, before the old IDs and their reply rights are discarded.
			for index = 1, H.atc_msg_n or 0 do
				if clearance_row(proof, index) then close_clearance(id, index) end
			end
		elseif clearance_row(proof, indexes[id]) then close_clearance(id, indexes[id]) end
	end
	departures, clearances = {}, {}
	for _, item in ipairs(D.queue) do
		local index = not replaced and indexes[item.message_id]
		if index then H.atc_msg_status[index], H.atc_msg_timer[index] = 12, 0 end
	end
	D.queue = {}
	local published_weather = discard_server_jobs()
	if D.logon and not D.logon.published and H.atc_logon == D.logon.to
		and (H.atc_logon_state == 1 or H.atc_logon_state == 2) then
		H.atc_logon_state, H.atc_logon_timer = 0, 0
	end
	D.logon, D.atis_retry, D.logoff_retry = nil, nil, nil
	if not published_weather then D.weather = nil end
	D.cancel_response()
	D.store_generation = D.store_generation + 1
	dirty_contexts()
	for _, ctx in pairs(D.contexts) do
		ctx.selected_id, ctx.loaded_id, ctx.confirm_generation = nil, nil, nil
		if ctx.env then
			ctx.env.atc_msg_log_cur, ctx.env.cpdlc_patch_loaded_msg, ctx.env.atc_msg_log_del = 0, 0, 0
		end
	end
	D.reset_reason = reason
	last_identity = identity()
end

function D.begin_manual(capacity)
	if manual or not D.can_submit(capacity or 2) or response or (H.atc_resp_state or 0) ~= 0 then return false, "NO COMM" end
	local snapshot = {}
	for _, key in ipairs(saved_fields) do snapshot[key] = copy(H[key]) end
	for _, key in ipairs(store_fields) do snapshot[key] = copy(H[key]) end
	manual = {capacity = capacity or 2, batch = {}, snapshot = snapshot, ids = copy(ids),
		targets = copy(D.sent_targets), attributes = copy(D.response_attributes),
		store_generation = D.store_generation, identity = identity(),
		phase = H.atc_logon_state, logon = D.logon, server_jobs = {}, contexts = {}}
	for index, job in ipairs(server_jobs) do manual.server_jobs[index] = job end
	for seat, ctx in pairs(D.contexts) do
		manual.contexts[seat] = {selected_id = ctx.selected_id, loaded_id = ctx.loaded_id,
			cursor = ctx.env.atc_msg_log_cur, loaded = ctx.env.cpdlc_patch_loaded_msg,
			verify = copy(ctx.verify), confirm_generation = ctx.confirm_generation}
	end
	return true
end

function D.end_manual()
	if not manual then return false, "NO TRANSACTION" end
	local frame = manual
	manual = nil
	if frame.failed or not ready() or #D.queue + #frame.batch > D.queue_limit then
		for _, key in ipairs(saved_fields) do H[key] = frame.snapshot[key] end
		for _, key in ipairs(store_fields) do H[key] = frame.snapshot[key] end
		ids, D.sent_targets = frame.ids, frame.targets
		D.response_attributes = frame.attributes
		D.logon, server_jobs = frame.logon, frame.server_jobs
		D.cancel_response()
		changed_store()
		D.store_generation = frame.store_generation
		for seat, state in pairs(frame.contexts) do
			local ctx = D.contexts[seat]
			ctx.selected_id, ctx.loaded_id, ctx.verify = state.selected_id, state.loaded_id, state.verify
			ctx.confirm_generation = state.confirm_generation
			ctx.env.atc_msg_log_cur, ctx.env.cpdlc_patch_loaded_msg = state.cursor, state.loaded
		end
		return false, "NO COMM"
	end
	if frame.identity ~= identity() or (frame.phase == 5 and H.atc_logon_state == 0) then
		local owner = response
		local logon = D.logon
		D.logon = nil
		D.reset_shared("manual session replacement")
		response, D.response = owner, owner
		D.logon = logon
		if owner then owner.generation = D.generation end
	elseif D.logon and D.logon ~= frame.logon then
		retire_logon_attempt(D.logon)
	end
	for _, item in ipairs(frame.batch) do item.generation = D.generation D.queue[#D.queue + 1] = item end
	last_identity = identity()
	return true
end

local parked_timers = {}
local parked_logon

local function unpublished_logon()
	return D.logon and not D.logon.published and D.logon.generation == D.generation
		and D.logon.to == H.atc_logon and (H.atc_logon_state == 1 or H.atc_logon_state == 2)
end

function D.before_tick()
	if not installed then return end
	if store_table ~= H.atc_msg_txt or #ids ~= (H.atc_msg_n or 0) then
		D.reset_shared("store replaced")
		ids, indexes, D.sent_targets, D.response_attributes = {}, {}, {}, {}
		for index = 1, H.atc_msg_n or 0 do next_id = next_id + 1 ids[index] = next_id end
		changed_store()
	end
	reconcile_identity()
	if not unpublished_logon() and H.atc_logon_state == 2 and (H.atc_logon_timer or 0) <= (H.SIM_PERIOD or 0) then
		D.reset_shared("forced session expiry")
	end
	if response and not valid_response(response) then D.cancel_response() end
	if D.weather and D.weather.published and (H.receive_msg or 0) == 0
		and (H.acars_atis_status or 0) == 0 then D.weather = nil end
	clear_response_fields()
	parked_timers = {}
	for _, item in ipairs(D.queue) do
		local index = indexes[item.message_id]
		if index then parked_timers[item.message_id] = H.atc_msg_timer[index] H.atc_msg_timer[index] = 0 end
	end
	-- The shared publisher handles bootstrap/recovery as well as occupied mailboxes.
	-- Suppress the native writer even for invalid identities and unknown tuples.
	H.hbdr_callsign_old = callsign()
	D.flush()
	if D.consume_unmatched_weather_info then D.consume_unmatched_weather_info() end
	parked_logon = nil
	if unpublished_logon() then
		parked_logon = {owner = D.logon, phase = H.atc_logon_state, timer = H.atc_logon_timer}
		-- Native states 1/2 still run, including real parser controls, but cannot
		-- consume their admission/timeout timer before this envelope is published.
		H.atc_logon_timer = math.max(H.atc_logon_timer or 0, 0) + (H.SIM_PERIOD or 0) + 1
	end
end

function D.after_tick()
	if not installed then return end
	if parked_logon and D.logon == parked_logon.owner and unpublished_logon()
		and H.atc_logon_state == parked_logon.phase then H.atc_logon_timer = parked_logon.timer end
	parked_logon = nil
	if D.logon and H.atc_logon_state ~= 1 and H.atc_logon_state ~= 2 then D.logon = nil end
	for id, timer in pairs(parked_timers) do
		local index = indexes[id]
		if index then H.atc_msg_timer[index] = timer end
	end
	sync_callsign()
	if response then
		if not valid_response(response) then D.cancel_response()
		elseif response.envelope.published then
			response.remaining = response.remaining - (H.SIM_PERIOD or 0)
			if response.remaining <= 0 then
				local index = indexes[response.message_id]
				if index then
					H.atc_msg_txt[index], H.atc_msg_status[index] = response.msg, response.status
					H.atc_msg_timer[index] = response.state == 2 and 100 or 0
					if response.state == 2 and clearances[response.message_id] then
						clearances[response.message_id].text = response.msg
					else clearances[response.message_id] = nil end
					for _, ctx in pairs(D.contexts) do
						if ctx.selected_id == response.message_id and ctx.verify then ctx.verify.dirty = true end
					end
				end
				response, D.response = nil, nil
			end
		end
	end
	publish_response_fields()
	local atis_retry = D.atis_retry
	if atis_retry and D.can_submit(1) and D.atis_retry == atis_retry and atis_retry.generation == D.generation then
		send_atis(atis_retry.network, atis_retry.icao, atis_retry.target)
	end
	local logoff_retry = D.logoff_retry
	if logoff_retry and D.can_submit(1) and D.logoff_retry == logoff_retry and logoff_retry.generation == D.generation then
		D.logoff_retry = nil
		send_direct(logoff_retry.text, logoff_retry.rsp, logoff_retry.up, logoff_retry.target)
	end
	D.flush()
end

function D.install_callbacks()
	for index = 1, H.server_req_n or 0 do
		local sim = H.server_req_type[index] == 0
		server_jobs[index] = {sim = sim, generation = not sim and D.generation or nil,
			callsign = not sim and callsign() or nil}
	end
	original.server_add_req = H.server_add_req
	if original.server_add_req then H.server_add_req = function(kind, ...)
		-- SIM METAR is a native simulator job, not a Hoppie submission.
		if kind ~= 0 and not D.can_submit(1) then return refuse() end
		local job = {sim = kind == 0, generation = kind ~= 0 and D.generation or nil,
			callsign = kind ~= 0 and callsign() or nil}
		original.server_add_req(kind, ...)
		server_jobs[H.server_req_n] = job
		return true
	end end
	for _, name in ipairs({"atc_atis_req", "acars_metar_req", "acars_atis_req"}) do
		local native = H[name]
		if native then H[name] = function(...)
			reconcile_identity()
			if stale_server_owner() then return false end
			if not D.can_submit(1) then return false end
			return native(...)
		end end
	end
	original.server_req = H.server_req
	if original.server_req then H.server_req = function(...)
		reconcile_identity()
		stale_server_owner()
		if H.server_req_status == 1 and H.receive_msg == 0 and H.acars_atis_status == 0
			and ((H.atc_atis_req_n or 0) ~= 0 or (H.acars_atis_req_n or 0) ~= 0
				or (H.acars_metar_req_n or 0) ~= 0) then return end
		local count = H.server_req_n or 0
		local start_metar = H.server_req_status == 0 and count > 0 and H.server_req_type[1] == 1
		local result = original.server_req(...)
		-- Reset at activation, not enqueue: a later job must not rearm the
		-- currently running multi-ICAO request or inherit its sent flags.
		if start_metar and H.server_req_status == 1 then H.acars_metar_req_send = {0, 0, 0} end
		if (H.server_req_n or 0) < count then table.remove(server_jobs, 1) end
		return result
	end end
	original.B738_read_atis = H.B738_read_atis
	if original.B738_read_atis then H.B738_read_atis = function(...)
		if D.atis_retry or (D.weather and not D.weather.published) then
			local status, timer = H.acars_atis_status, H.acars_timeout_timer
			H.acars_atis_status = -1
			original.B738_read_atis(...)
			H.acars_atis_status, H.acars_timeout_timer = status, timer
			return
		end
		return original.B738_read_atis(...)
	end end
	original.add_fmc_msg = H.add_fmc_msg
	if original.add_fmc_msg then H.add_fmc_msg = function(text, warning, seat)
		local result = original.add_fmc_msg(text, warning, seat)
		if seat == 0 and warning == 2 then
			for _, key in ipairs({"ATC_COMM_ESTABLISHED", "ATC_COMM_TERMINATED", "ATC_MESSAGE",
				"ATC_UPLINK", "RE_LOGON_TO_ATC_COMM", "CPDLC_LOGON_TIMED_OUT", "ATC_CENTER_NOTIFY_FAILED"}) do
				if H[key] and text == H[key] then original.add_fmc_msg(text, warning, 1) break end
			end
		end
		return result
	end end
end
end
-- END CPDLC PATCH DUAL SHARED MODULE
