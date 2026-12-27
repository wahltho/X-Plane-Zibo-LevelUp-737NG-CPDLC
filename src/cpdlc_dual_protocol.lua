-- BEGIN CPDLC PATCH DUAL PROTOCOL MODULE
-- Bounded replacement of the CPDLC control/correlation leaf in stock
-- parse_cpdlc (Z35 125730..125976; LevelUp equivalent). Native TELEX/AOC
-- parsing is retained. No parser call is followed by a global/store rollback.
do
local D = cpdlc_dual
local H = D.host
local installed = false

local function normalize(value)
	if type(value) ~= "string" then return "" end
	return string.upper((string.gsub(string.gsub(value, "^%s+", ""), "%s+$", "")))
end

local function station(value)
	local result = normalize(value)
	if result == "" or string.find(result, "[%s%*]") or string.match(result, "^%-+$") then return nil end
	return result
end

local function wire_number(value)
	if not string.match(value, "^%d+$") then return nil end
	local number = tonumber(value)
	if not number or number == math.huge then return nil end
	return number
end

local response_class = {N = 0, NE = 0, AN = 1, WU = 2, R = 3, RU = 3, Y = 4}
local function frame(buffer)
	if type(buffer) ~= "string" then return nil end
	-- Keep the native /data2/MIN/MRN/RSP/text contract. Only the first three
	-- separators are structural; slashes in the actual message remain intact.
	local minimum, reference, attribute, text = string.match(buffer, "^/data2/([^/]*)/([^/]*)/([^/]*)/(.*)$")
	if not minimum then return nil end
	local sequence = wire_number(minimum)
	local has_reference = reference ~= ""
	local mrn = 0
	if has_reference then
		mrn = wire_number(reference)
		if not mrn then return nil end
	end
	if not sequence or text == "" then return nil end
	return {sequence = sequence, reference = mrn, has_reference = has_reference,
		response = response_class[normalize(attribute)] or 0, attribute = attribute, text = text}
end

-- The reference in a cancellation names the inbound clearance MIN, not
-- the local log number of the original PREDEP TELEX.
local function withdrawal(message, sender)
	if message.reference <= 0 or message.sequence == message.reference then return end
	local body = normalize(message.text):gsub("[%s@$]+", " "):gsub("%.$", "")
	local station, flight, rest = body:match("^FSM %d%d%d%d %d%d%d%d%d%d (%u%u%u%u) (%w+) (.+)$")
	if station ~= sender then return end
	if rest:sub(1, #flight + 1) == flight .. " " then rest = rest:sub(#flight + 2) end
	rest = rest:gsub("^ACK NOT RECEIVED ", ""):gsub(" REVERT TO VOICE PROCEDURES$", "")
	if rest == "CLEARANCE CANCELLED" or rest == "CLEARANCE CANCELED" or rest == "PDC CANCELLED"
		or rest == "PDC CANCELED" or rest == "PDC EXPIRED" or rest == "CLEARANCE REVOKED" then
		return flight
	end
end

function D.withdrawal_waiting(owner)
	if not owner or owner.envelope.published or H.HBDR_poll_queue_clear ~= 0
		or H.HBDR_poll_message_type ~= "cpdlc" or station(H.HBDR_poll_message_from) ~= owner.from then return false end
	local message = frame(H.HBDR_poll_message_packet)
	return message and message.reference == owner.up and withdrawal(message, owner.from) ~= nil
end

local function weather_report(text)
	local icao, kind = string.match(text, "^(%u%u%u%u) (%u+) REPORT%f[%s%z]")
	if kind == "METAR" or kind == "ATIS" then return icao, kind end
end

local function complete_weather(message, source)
	local icao, kind = weather_report(message.text)
	if not icao or D.weather_report_matches(icao, kind) then D.complete_weather(source) end
end

local function preliminary(text)
	local value = normalize(text)
	value = string.gsub(value, "%s+", " ")
	value = string.gsub(value, "%.$", "")
	return value == "STANDBY" or value == "REQUEST DEFERRED"
end

local function correlated_row(message, sender)
	if not message.has_reference or not sender then return nil end
	local found = nil
	for index = 1, H.atc_msg_n do
		local status = H.atc_msg_status[index]
		if H.atc_msg_rcv_snd[index] == 1 and H.atc_msg_cpdlc_dn[index] == message.reference
			and H.atc_msg_rsp[index] ~= 0 and (status == 2 or status == 3) then
			local id = D.message_id(index)
			local target = id and station(D.sent_targets[id]) or nil
			if target == sender then
				-- A wrapping wire number is not a local identity. Ambiguous active
				-- matches must not close either request, even at the same station.
				if found then return nil end
				found = index
			end
		end
	end
	return found
end

local function notify_uplink()
	local message = nil
	if H.B738DR_cpdlc == 2 then message = H.ATC_MESSAGE
	elseif H.B738DR_cpdlc == 1 then message = H.ATC_UPLINK end
	if message then
		-- add_fmc_msg retains the native warning/acknowledgement mechanism.
		-- Its normal duplicate guard also tolerates a shared fanout wrapper.
		H.add_fmc_msg(message, 2, 0)
		H.add_fmc_msg(message, 2, 1)
	end
end

local function insert_uplink(message, sender, source)
	-- Native store-publication order, through the shared identity-aware shifter.
	H.atc_msg_shift()
	H.atc_msg_cpdlc_dn[1] = source == 0 and message.reference or 0
	H.atc_msg_cpdlc_up[1] = source == 0 and message.sequence or 0
	H.atc_msg_rsp[1] = source == 0 and message.response or 0
	H.atc_msg_txt[1] = message.text
	H.atc_msg_time[1] = string.format("%02d", H.simDR_zulu_hours) .. string.format("%02d", H.simDR_zulu_minutes)
	H.atc_msg_from[1] = sender
	H.atc_msg_status[1] = 0
	H.atc_msg_rcv_snd[1] = 0
	if source == 0 then D.record_response_attribute(1, message.attribute)
	else D.record_response_attribute(1, false) end
	local effective = D.response_class(1)
	H.atc_msg_timer[1] = effective == 0 and 0 or 100
	if effective ~= 0 then
		H.B738DR_ding_dong = 1
		H.ding_dong_timer = 1.5
	end
	notify_uplink()
end

local function control(message, sender)
	local text = normalize(message.text)
	local logon = text == "LOGON ACCEPTED"
	local logoff = text == "LOGOFF" or text == "CONTROLLER TERMINATED CPDLC"
	if not logon and not logoff then return false, false end
	-- Session-control messages have meaning only on the network CPDLC path,
	-- from the exact selected facility, and in a permitted native phase.
	if not sender or sender ~= station(H.atc_logon) then return true, false end
	local phase = H.atc_logon_state
	if logon then
		if phase ~= 1 and phase ~= 2 then return true, false end
		local owner = D.logon
		if not owner or not owner.published or owner.generation ~= D.generation
			or station(owner.to) ~= sender then return true, false end
		H.atc_logon_state = 4
		H.atc_logon_timer = 2
		return true, true
	end
	if phase ~= 1 and phase ~= 2 and phase ~= 4 and phase ~= 5 then return true, false end
	-- A received termination is forced local expiry, not a user LOGOFF send.
	-- Cancel unpublished envelopes and the entire shared pending response;
	-- never retry or send LOGOFF back to the controller on this receive path.
	D.reset_shared("REMOTE CPDLC LOGOFF")
	H.atc_abort_msgs()
	H.atc_logon_mod = "--------"
	H.atc_logon_state = 0
	H.atc_logon_timer = 0
	H.atc_logoff_timer = 0
	H.terminate_cpdlc()
	H.add_fmc_msg(H.ATC_COMM_TERMINATED, 2, 1)
	return true, true
end

function D.install_protocol()
	if installed then return end
	assert(type(D.message_id) == "function", "protocol requires shared message identities")
	assert(type(D.sent_targets) == "table", "protocol requires accepted target by stable message ID")
	assert(type(D.reset_shared) == "function", "protocol requires forced shared teardown")
	local native_parse = H.parse_cpdlc
	assert(type(native_parse) == "function", "protocol requires the native TELEX/AOC parser")
	D.consume_unmatched_weather_info = function()
		if H.B738DR_cpdlc == 0 or (H.B738DR_cpdlc == 1 and H.B738DR_com3_data == 0)
			or H.HBDR_ready == 0 or H.HBDR_comm_ready == 0 or H.HBDR_poll_queue_clear ~= 0
			or H.HBDR_poll_message_from ~= "acars" or H.HBDR_poll_message_type ~= "info" then return end
		local text = H.HBDR_poll_message_packet
		if type(text) ~= "string" then return end
		local icao, kind = weather_report(text)
		if not icao or D.weather_report_matches(icao, kind) then return end
		-- A visibly unrelated report remains readable ACARS information. Consume
		-- it before the native dispatcher can change the active weather owner.
		local receive = H.receive_msg
		H.receive_msg = 0
		local ok, result = pcall(native_parse, "/data2/99//N/" .. text, kind, 3)
		H.receive_msg = receive
		if not ok then error(result, 0) end
		H.HBDR_poll_queue_clear = 1
	end
	H.parse_cpdlc = function(buffer, from, source)
		-- These two native branches cannot mutate a CPDLC session or correlate
		-- a downlink. Retain their full formatting and ACARS receive lifecycle.
		if source == 1 then return native_parse(buffer, from, source) end
		if source == 3 then
			local result = native_parse(buffer, from, source)
			local message = frame(buffer)
			if message then complete_weather(message, source) end
			return result
		end
		if source ~= 0 and source ~= 2 then return false end
		local message = frame(buffer)
		if not message then return false end
		local sender = station(from)
		-- Do not infer the sender from the current facility, even for an
		-- otherwise plausible MRN or a network session-control message.
		if not sender then return false end
		local departure
		if source == 0 then
			local recognized, accepted = control(message, sender)
			if recognized then return accepted end
			local kind, origin, flight, destination = D.predep_header(message.text, sender, message.attribute)
			if kind == "notice" or (kind == "session" and message.reference ~= 0) then
				local cancelled = withdrawal(message, sender)
				if cancelled then D.withdraw_predep(sender, message.reference, cancelled) end
				-- Keep the text in the ATC log without response or correlation rights.
				message.response, message.attribute = 0, false
			elseif not preliminary(message.text) then
				if kind == "clearance" then departure = D.match_predep(message, sender, origin, flight, destination) end
				if kind == "clearance" and not departure and (flight or message.reference ~= 0 or
					(origin and origin ~= sender) or H.atc_logon_state ~= 5 or H.atc_logon ~= sender) then
					-- An unrelated future logon cannot grant an old row authority.
					message.response, message.attribute = 0, false
				end
				-- PREDEP is a TELEX without a wire MIN. A coincidental MRN
				-- cannot close a different CPDLC request, even on this station.
				local row = not kind and correlated_row(message, sender)
				if row then
					H.atc_msg_status[row] = 11
					H.atc_msg_timer[row] = 0
				end
			end
		end
		-- Source2 is ATIS/INFO text: never session control, downlink correlation
		-- or a response-requiring CPDLC clearance, regardless of its payload.
		insert_uplink(message, sender, source)
		if departure and (D.response_class(1) == 2 or D.response_class(1) == 4) then D.bind_predep(departure) end
		if source == 2 then complete_weather(message, source) end
		return true
	end
	installed = true
end
end
-- END CPDLC PATCH DUAL PROTOCOL MODULE
