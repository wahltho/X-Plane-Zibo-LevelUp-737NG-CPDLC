-- Focused dry definitions, not an X-Plane/HTTP/complete V01-V25 emulator.
-- Every environment loads actual installed native functions and marked modules.
return function(spec)
    assert(_VERSION == "Lua 5.1", "This fixture requires the actual Lua 5.1 language/runtime")
    local function equal(actual, expected, label)
        assert(actual == expected, (label or "value") .. ": expected " .. tostring(expected)
            .. ", got " .. tostring(actual))
    end
    local function contains(text, wanted, label)
        assert(type(text) == "string" and string.find(text, wanted, 1, true), label or wanted)
    end
    local function load_into(source, label, env)
        local chunk = assert(loadstring(source, "@installed/" .. label))
        setfenv(chunk, env)
        return chunk()
    end
    local function fresh(mode, cmu, absent_ref)
        local refs, values, writes = {}, {}, {}
        local H = {}
        setmetatable(H, {
            __index = function(_, key)
                if refs[key] then return values[key] end
                return _G[key] -- Missing globals stay nil; no automatic 0/stub function.
            end,
            __newindex = function(_, key, value)
                if refs[key] then
                    equal(type(value), refs[key], "SDK type " .. key)
                    values[key] = value
                    writes[#writes + 1] = {key, value}
                else rawset(H, key, value) end
            end,
        })
        H._G = H
        -- This focused proxy already keeps plain tables; the full-start test
        -- executes XLua's real raw_table/namespace implementation.
        H.raw_table = function(key) equal(key, "cpdlc_dual", "raw table registration") end
        local function reference(name, kind, value)
            assert(spec.refs[name], "Fixture used a dataref not declared in stock: " .. name)
            if name == absent_ref then return end
            equal(type(value), kind, name)
            refs[name], values[name] = kind, value
        end
        for name in pairs(spec.refs) do
            if string.match(name, "^B738DR_fmc[12]_Line") then reference(name, "string", "") end
        end
        local numeric = {
            B738DR_cpdlc = mode or 2, B738DR_cmu = cmu or 2, B738DR_fmc_type = 1,
            B738DR_com3_data = 1, B738DR_online_network = 0, B738DR_fms_key = 0,
            B738DR_atc_message = 0, B738DR_ding_dong = 0,
            B738DR_fmc_message_warn = 0, B738DR_fmc_message_warn2 = 0,
            HBDR_ready = 1, HBDR_comm_ready = 1, HBDR_mode = 0, HBDR_poll_queue_clear = 0,
            simDR_zulu_hours = 12, simDR_zulu_minutes = 34, simDR_zulu_seconds = 0,
            simDR_altitude_pilot = 35000,
        }
        for name, value in pairs(numeric) do reference(name, "number", value) end
        reference("simDR_on_ground", "table", {[0] = 1, [1] = 1, [2] = 1})
        for _, name in ipairs({"HBDR_send_queue", "HBDR_poll_queue", "HBDR_callsign",
            "HBDR_send_callsign", "HBDR_poll_message_from", "HBDR_poll_message_origin",
            "HBDR_poll_message_type", "HBDR_poll_message_packet", "HBDR_poll_send_message_to",
            "HBDR_poll_send_message_type", "HBDR_poll_send_message_packet"}) do
            reference(name, "string", "")
        end
        load_into(spec.prefix, "stock-literal-prefix", H)
        -- Both stocks: B738_init2 weather/queue literals, startup ACARS block
        -- (2998..3037), METAR send flags (1000..1003), ding-dong timer (4706).
        -- These are outside the prefix's column-zero literal extraction.
        H.ding_dong_timer = 0
        H.server_req_n, H.server_req_status = 0, 0
        H.server_req_type, H.server_req_icao, H.server_req_icao2 = {}, {}, {}
        H.server_req_icao3, H.server_req_atis_opt = {}, {}
        H.acars_timeout_timer, H.acars_atis_status, H.receive_msg = 0, 0, 0
        H.acars_metar_sim_req_n, H.acars_metar_req_n = 0, 0
        H.acars_atis_req_n, H.atc_atis_req_n = 0, 0
        H.acars_metar_req_send = {0, 0, 0}
        H.acars_metar_icao, H.acars_metar_icao2, H.acars_metar_icao3 = "----", "----", "----"
        H.ac_atis_icao_def, H.ac_atis_icao = "----", "----"
        H.ac_atis_icao2, H.ac_atis_icao3 = "----", "----"
        H.atis_time, H.atis_tick, H.atis_validtime = "", 0, 0
        H.vhf_in_prog = "            "
        H.acars_msg_n, H.acars_msg_received = 0, 0
        H.acars_msg_txt, H.acars_msg_vwd, H.acars_msg_from, H.acars_msg_sent = {}, {}, {}, {}
        H.acars_msg_log_cur, H.acars_msg_log_cur2, H.acars_msg_log_curn = 0, 0, 0
        H.acars_msg_log_curn_mem, H.acars_msg_log_curn_mem2 = 0, 0
        H.sim_metar_msg_n = 0
        H.sim_metar_msg_txt, H.sim_metar_msg_from, H.sim_metar_msg_timer = {}, {}, {}
        H.SIM_PERIOD, H.IN_REPLAY = 0.1, 0
        H.atc_logon, H.atc_logon_mod, H.atc_logon_state = "EDYY", "--------", 5
        H.atc_logon_timer, H.atc_logoff_timer = 0, 0
        H.atc_flt_num, H.flt_num_x, H.cpdlc_flt_num = "TEST123", "TEST123", "TEST123"
        H.tail_num = "N12345"
        H.HBDR_send_callsign, H.HBDR_callsign, H.hbdr_callsign_old = "TEST123", "TEST123", "TEST123"
        H.rte12_act, H.rte12_sel, H.rte12_sel_fo = 0, 0, 0
        H.ref_icao, H.des_icao, H.ref_icao7, H.des_icao7 = "EDDF", "EGLL", "EDDM", "LFPG"
        H.ref_gate, H.offset, H.legs_delete = "A1", 1, 0
        H.legs_data, H.legs_data7, H.legs_data2, H.legs_data8 = {}, {}, {}, {}
        H.fmc_enable, H.fmc2_enable, H.display_update = 1, 1, 1
        H.act_page, H.act_page2, H.max_page, H.max_page2 = 1, 1, 1, 1
        H.entry, H.entry2 = "", ""
        H.cpdlc_old, H.cmu_old = H.B738DR_cpdlc, H.B738DR_cmu
        H.file_path2 = spec.aircraft_root
        load_into(spec.native, "native-functions-with-installed-hooks", H)
        for index, source in ipairs(spec.modules) do load_into(source, "module-" .. index, H) end
        assert(type(H.cpdlc_dual) == "table", "Installed dual runtime missing")
        assert(H.cpdlc_dual.boot(), H.cpdlc_dual.boot_error)
        H.cpdlc_dual.observe()
        return H, H.cpdlc_dual, values, writes
    end
    local function open(H, seat, page, index)
        if seat == 0 then H.reset_fmc_pages() else H.reset_fmc_pages_fo() end
        local D, e = H.cpdlc_dual, H.cpdlc_dual.contexts[seat].env
        e[page], e.act_page = 1, 1
        if index then
            e.atc_msg_log_cur = index
            D.bind_cursor(D.contexts[seat])
        end
        return e
    end
    local function press(H, seat, key, entry)
        if entry ~= nil then H[seat == 0 and "entry" or "entry2"] = entry end
        H.fmc1_input_lag, H.fmc2_input_lag = 1, 1
        local fn = assert(H["B738_fmc" .. (seat + 1) .. "_" .. key .. "_CMDhandler"])
        fn(0, 0)
        equal(H["fmc" .. (seat + 1) .. "_input_lag"], 0, "native hook consumes local lag")
        fn(2, 0)
        equal(H.B738DR_fms_key, 0, "native release phase")
    end
    local function render(H, seat)
        H.display_update = 1
        H[seat == 0 and "B738_fmc_disp_capt" or "B738_fmc_disp_fo"]()
    end
    local function frame(values, seat)
        local names, result = {}, {}
        local prefix = "B738DR_fmc" .. (seat + 1) .. "_Line"
        for name in pairs(values) do if string.sub(name, 1, #prefix) == prefix then names[#names + 1] = name end end
        table.sort(names)
        for _, name in ipairs(names) do result[#result + 1] = name .. "=" .. values[name] end
        return table.concat(result, "\n")
    end
    local function tick(H, seconds)
        H.SIM_PERIOD = seconds or 0.1
        H.B738_atc_comm() -- Includes the installed before-tick source hook.
        load_into(spec.after_tick_hook, "actual-after-tick-hook", H)
    end
    local function uplink(H, text, rsp, number, station)
        H.parse_cpdlc("/data2/" .. (number or 101) .. "//" .. (rsp or "WU") .. "/" .. text,
            station or "EDYY", 0)
        return H.cpdlc_dual.message_id(1)
    end
    local function mailbox(H)
        return table.concat({H.HBDR_poll_send_message_to, H.HBDR_poll_send_message_type,
            H.HBDR_poll_send_message_packet}, "|")
    end
    local function clear_mailbox(H)
        H.HBDR_poll_send_message_to, H.HBDR_poll_send_message_type, H.HBDR_poll_send_message_packet = "", "", ""
    end
    local function bridge(H, profile)
        local b = {pending = nil, sent = {}}
        function b.take()
            if b.pending then return nil end
            if H.HBDR_poll_send_message_to == "" or H.HBDR_poll_send_message_type == ""
                or H.HBDR_poll_send_message_packet == "" then return nil end
            -- The external consumer captures from at takeover, not at Lua admission.
            H.HBDR_callsign = H.HBDR_send_callsign
            local item = {to = H.HBDR_poll_send_message_to, kind = H.HBDR_poll_send_message_type,
                packet = H.HBDR_poll_send_message_packet, from = H.HBDR_callsign, tuple = mailbox(H)}
            b.pending = item
            b.sent[#b.sent + 1] = item
            if profile == "biuti" then clear_mailbox(H) end
            return item
        end
        function b.finish(ok)
            assert(b.pending, "No external bridge job to complete")
            if profile == "yal" and ok and mailbox(H) == b.pending.tuple then clear_mailbox(H) end
            -- YAL transport failure leaves the tuple for bridge-owned retry.
            b.pending = nil
        end
        return b
    end
    local cases = {}

    -- A: real native hook/phase, publisher and per-CDU entry/route boundaries.
    function cases.ui_routing()
        for _, layout in ipairs({0, 1}) do
            for seat = 0, 1 do
                local H, D, values = fresh(2, 2)
                H.B738DR_fmc_type = layout
                H.entry, H.entry2 = "CAPTAIN", "FO"
                press(H, seat, "crz")
                local suffix = seat == 0 and "" or "2"
                equal(H[layout == 0 and "page_cruise" .. suffix or "page_atc" .. suffix], 1, "physical layout")
                equal(H.entry, "CAPTAIN", "physical key preserves Captain entry")
                equal(H.entry2, "FO", "physical key preserves FO entry")
                if layout == 0 then
                    open(H, seat, "page_dl_menu")
                    press(H, seat, "2L")
                    equal(D.contexts[seat].env.page_atc, 1, "classic DLNK ATC route")
                end
                open(H, 0, "page_atc_logon")
                open(H, 1, "page_atc_free_txt")
                render(H, 0)
                local captain = frame(values, 0)
                render(H, 1)
                equal(frame(values, 0), captain, "FO publisher cannot overwrite Captain")
                contains(values.B738DR_fmc2_Line00_L, "FREE TEXT", "FO original publisher")
                press(H, 1, "1L", "FO TEXT")
                equal(D.contexts[1].env.atc_free_txt1, "FO TEXT", "real generated FO edit")
                equal(D.contexts[0].env.atc_free_txt1, "", "separate Captain draft")
                equal(H.entry2, "", "FO edit consumes only own entry")
                equal(H.entry, "CAPTAIN", "Captain entry not substituted")
                open(H, 0, "page_atc_free_txt")
                press(H, 0, "1L", "CAPTAIN TEXT")
                equal(D.contexts[0].env.atc_free_txt1, "CAPTAIN TEXT", "real generated Captain edit")
                equal(D.contexts[1].env.atc_free_txt1, "FO TEXT", "Captain edit preserves FO draft")
                equal(getfenv(H.B738_fmc_display), H, "Captain publisher original environment")
                equal(getfenv(H.B738_fmc_display2), H, "FO publisher original environment")
                equal(getfenv(D.contexts[1].fn.fmc_atc_free_txt), D.contexts[1].env, "transitive native renderer env")
            end
        end
    end

    -- C: immutable native request verify and durable ABA, not an oracle-side builder.
    function cases.draft_verify()
        for seat = 0, 1 do
            local H, D = fresh(2, 2)
            local e = open(H, seat, "page_atc_request")
            e.atc_req_spd = "250"
            D.contexts[seat].fn.add_req_msg(1)
            press(H, seat, "6R")
            equal(e.page_atc_req_ver, 1, "native VERIFY transition")
            assert(D.contexts[seat].verify, "VERIFY snapshot not captured by adapter")
            local other = D.contexts[1 - seat].env
            other.atc_req_spd = "280"
            equal(e.atc_req_spd, "250", "other CDU cannot edit own draft")
            e.atc_req_spd = "260"
            e.atc_req_spd = "250"
            local sequence, count = H.atc_send_buf_n, H.atc_msg_n
            press(H, seat, "5R")
            press(H, seat, "5R")
            equal(H.atc_send_buf_n, sequence, "repeated stale action cannot send")
            equal(H.atc_msg_n, count, "stale verify cannot create log")
            equal(e.page_atc_req_ver, 1, "stale action not redispatched")
            assert(D.contexts[seat].verify.dirty, "ABA invalidation must stay dirty")
            equal(other.atc_req_spd, "280", "stale ACK does not clear other draft")
        end
    end

    -- B: busy/terminal/negative/WEATHER paths through actual lifted native branches.
    function cases.response_contract()
        for seat = 0, 1 do
            local zeroH, zeroD = fresh(2, 2)
            local zero_id = uplink(zeroH, "CLIMB TO FL370", "WU", 0)
            equal(zeroH.atc_msg_cpdlc_up[1], 0, "MIN zero is a valid received message number")
            open(zeroH, seat, "page_atc_uplink", 1)
            local zero_sequence = zeroH.atc_send_buf_n
            press(zeroH, seat, "5R")
            equal(zeroH.atc_resp_state, 1, "MIN zero response admitted")
            assert(zeroD.response, "MIN zero requires the normal response owner")
            equal(zeroD.response.message_id, zero_id, "MIN zero response owns the stable message")
            equal(zeroD.response.up, 0, "response owner retains reference zero")
            equal(zeroH.atc_send_buf_n, zero_sequence % 2000 + 1, "MIN zero response consumes one sequence")
            tick(zeroH, 2.1)
            assert(string.match(zeroH.HBDR_poll_send_message_packet, "^/data2/%d+/0/N/WILCO$"),
                "MIN zero response must serialize explicit MRN 0, not an absent reference")
            equal(zeroH.HBDR_poll_send_message_to, "EDYY", "MIN zero response targets the uplink origin")
            equal(zeroH.atc_msg_status[1], 4, "MIN zero WILCO finalizes ACCEPTED")
            contains(zeroH.atc_msg_txt[1], "WILCO", "MIN zero finalizer persists response text")
            equal(zeroH.atc_resp_state, 0, "MIN zero response completes once")
            assert(zeroD.response == nil, "MIN zero finalizer releases its owner")
            for busy = 1, 4 do
                local H, D = fresh(2, 2)
                uplink(H, "CLIMB TO FL370", "WU")
                open(H, seat, "page_atc_uplink", 1)
                H.atc_resp_state, H.atc_resp_state_idx = busy, 1
                H.atc_resp_state_timer, H.atc_resp_state_msg, H.atc_resp_state_status = 8, "OWNED", 4
                local sequence, count = H.atc_send_buf_n, H.atc_msg_n
                press(H, seat, "5R")
                equal(H.atc_resp_state, busy, "response busy state")
                equal(H.atc_resp_state_msg, "OWNED", "response busy text")
                equal(H.atc_resp_state_timer, 8, "response busy timer")
                equal(H.atc_send_buf_n, sequence, "busy sequence")
                equal(H.atc_msg_n, count, "busy store")
                equal(D.contexts[seat].fn.cpdlc_patch_send("REQUEST FL390", 1), false, "public send cannot steal response")
            end
            for _, status in ipairs({1, 4, 5, 6, 9, 11, 12}) do
                local H = fresh(2, 2)
                uplink(H, "CLIMB TO FL370", "WU")
                H.atc_msg_status[1] = status
                open(H, seat, "page_atc_uplink", 1)
                local sequence = H.atc_send_buf_n
                press(H, seat, "5R")
                equal(H.atc_send_buf_n, sequence, "nonpending response refused " .. status)
                equal(H.atc_msg_status[1], status, "terminal status preserved")
            end
            local H, D = fresh(2, 2)
            uplink(H, "CLIMB TO FL370", "WU")
            local e = open(H, seat, "page_atc_uplink", 1)
            press(H, seat, "5L")
            equal(e.page_atc_reject, 1, "native reject editor")
            press(H, seat, "1R")
            press(H, seat, "6R")
            render(H, seat)
            press(H, seat, "5R")
            equal(H.atc_resp_state, 3, "accepted negative response owner")
            tick(H, 2.1)
            equal(H.atc_msg_status[1], 5, "negative persisted status")
            contains(H.atc_msg_txt[1], "UNABLE DUE TO WEATHER", "WEATHER concatenation executes")
            contains(H.HBDR_poll_send_message_packet, "UNABLE DUE TO WEATHER", "verified/weather packet")
            assert(D.contexts[seat].verify == nil, "accepted own response closes verify")
            equal(e.page_atc_verify_rsp, 0, "own success does not remain stale verify")

            local values
            H, D, values = fresh(2, 2)
            uplink(H, "GENERIC RESPONSE REQUIRED", "Y")
            e = open(H, seat, "page_atc_uplink", 1)
            render(H, seat)
            contains(frame(values, seat), "<REJECT", "Y4 negative remains available")
            press(H, seat, "5L")
            equal(e.page_atc_reject, 1, "Y4 enters its native reject editor")
            press(H, seat, "6R")
            render(H, seat)
            contains(frame(values, seat), "UNABLE", "Y4 verified native negative text")
            press(H, seat, "5R")
            equal(H.atc_resp_state, 3, "Y4 negative admitted by shared class guard")
            tick(H, 2.1)
            equal(H.atc_msg_status[1], 5, "Y4 negative final status")
            contains(H.atc_msg_txt[1], "UNABLE", "Y4 persisted response")
            contains(H.HBDR_poll_send_message_packet, "/UNABLE", "Y4 transmitted response")

            for _, same_message in ipairs({false, true}) do
                H, D, values = fresh(2, 2)
                uplink(H, "FIRST AN", "AN", 101)
                uplink(H, "SECOND WU", "WU", 102)
                open(H, 1 - seat, "page_atc_uplink", 1)
                press(H, 1 - seat, "5L")
                press(H, 1 - seat, "6R")
                press(H, 1 - seat, "5R")
                equal(H.atc_resp_state, 3, "other CDU owns an actual accepted negative")
                equal(H.atc_resp_state_idx, 1, "other CDU response owner row")
                local selected = same_message and 1 or 2
                e = open(H, seat, "page_atc_uplink", selected)
                press(H, seat, "5L")
                press(H, seat, "6R")
                assert(D.contexts[seat].verify, "other CDU can capture its own verify while busy")
                render(H, seat)
                local body = same_message and "UNABLE" or "NEGATIVE"
                contains(frame(values, seat), body, "frozen response content is not transient status")
                assert(not string.find(frame(values, seat), "SENDING", 1, true), "snapshot cannot freeze another CDU's SENDING")
                tick(H, 2.1)
                equal(H.atc_msg_status[1], 5, "other response finalized once")
                render(H, seat)
                contains(frame(values, seat), body, "frozen content survives other CDU finalizer")
                assert(not string.find(frame(values, seat), "SENDING", 1, true), "SENDING cannot remain after owner completed")
                local sequence = H.atc_send_buf_n
                press(H, seat, "5R")
                if same_message then
                    equal(H.atc_send_buf_n, sequence, "other finalizer invalidates same-message verify")
                    equal(H.atc_resp_state, 0, "same-message stale SEND cannot re-answer")
                else
                    equal(H.atc_resp_state, 3, "independent valid verify becomes sendable after busy owner")
                    equal(H.atc_resp_state_idx, selected, "new response owns its selected message")
                end
            end
        end
    end

    -- D: row identity is independent of MIN/MRN/text/time and slot arithmetic.
    function cases.store_lifecycle()
        local H, D = fresh(2, 2)
        local first = uplink(H, "FIRST", "WU", 101)
        uplink(H, "SECOND", "N", 102)
        local e = open(H, 1, "page_atc_uplink", 2)
        H.acars_msg_log_cur, H.acars_msg_log_cur2 = 7, 9
        uplink(H, "THIRD", "N", 103)
        render(H, 1)
        equal(D.contexts[1].selected_id, first, "insert preserves selected ID")
        equal(e.atc_msg_log_cur, 3, "insert remaps detail")
        H.del_msg_log(1)
        render(H, 1)
        equal(e.atc_msg_log_cur, 2, "delete-before remaps detail")
        H.del_msg_log(2)
        render(H, 1)
        equal(e.page_atc_uplink, 0, "erased detail cannot clamp to another row")
        equal(e.page_atc_log, 1, "erased detail returns to ATC log")
        equal(H.acars_msg_log_cur, 7, "ATC mutation preserves ACARS Captain")
        equal(H.acars_msg_log_cur2, 9, "ATC mutation preserves ACARS FO")
        H.parse_cpdlc("/data2/88//N/REPEATED", "EDYY", 1)
        local a = D.message_id(1)
        H.parse_cpdlc("/data2/88//N/REPEATED", "EDYY", 1)
        assert(D.message_id(1) ~= a, "zero-wire-ID TELEX rows need distinct local identity")
        for seat = 0, 1 do
            for _, cmu in ipairs({1, 2}) do
                local values
                H, D, values = fresh(1, cmu)
                uplink(H, "ONLY LEGACY MESSAGE", "WU")
                e = open(H, seat, "page_dl_cpdlc_message", 1)
                render(H, seat)
                equal(H.del_msg_log(1), true, "erase selected last legacy detail")
                equal(H.atc_msg_n, 0, "legacy store is now empty")
                equal(e.page_dl_cpdlc_message, 0, "erased legacy detail closes")
                equal(e.page_dl_cpdlc_atc_log, 1, "legacy close selects the actual ATC LOG page")
                equal(e.atc_msg_log_cur, 0, "empty legacy detail has no clamped selection")
                assert(D.contexts[seat].selected_id == nil, "deleted legacy selection is unbound")
                render(H, seat)
                contains(values["B738DR_fmc" .. (seat + 1) .. "_Line00_L"],
                    cmu == 1 and "CPDLC-ATC LOG" or "DLK ATC MSG LOG",
                    "actual native renderer publishes the empty legacy ATC LOG")
            end
        end
        for _, page in ipairs({1, 2}) do
            for seat = 0, 1 do
                H, D = fresh(1, 2)
                for index = 1, 10 do uplink(H, "ROW " .. index, "N", index) end
                for index = 1, H.atc_msg_n do H.atc_msg_status[index] = 1 end
                e = open(H, seat, "page_dl_cpdlc_atc_log")
                e.act_page = page
                local ids = {}
                for index = 1, 10 do ids[index] = D.message_id(index) end
                press(H, seat, "5L", ">DELETE")
                equal(H.atc_msg_n, 9, "fifth displayed row deletion")
                local deleted = (page - 1) * 5 + 5
                for index = 1, 9 do equal(D.message_id(index), ids[index < deleted and index or index + 1], "row5 exact identity") end
            end
        end
        H, D = fresh(2, 2)
        uplink(H, "CLOSED", "N")
        H.atc_msg_status[1] = 1
        e = open(H, 1, "page_atc_log")
        press(H, 1, "6R")
        equal(e.atc_msg_log_del, 1, "FO local confirm armed")
        tick(H, 0.1)
        equal(e.atc_msg_log_del, 1, "FO-only log confirm survives ordinary tick")
        uplink(H, "INSERT", "N", 105)
        D.observe()
        equal(e.atc_msg_log_del, 0, "structural mutation invalidates confirm")

        -- Negative admission only: no route builder or fake EXEC is installed.
        for seat = 0, 1 do
            for _, active in ipairs({0, 1}) do
                H, D = fresh(2, 2)
                H.rte12_act = active
                uplink(H, "PROCEED DIRECT TO FIX01", "WU")
                e = open(H, seat, "page_atc_uplink", 1)
                local flags = {"legs_delete", "ref_exec", "des_exec", "rte_exec", "ref_exec2",
                    "des_exec2", "rte_exec2", "hold_exec", "hold_exec2", "calc_rte_enable2", "calc_rte_enable8"}
                for _, flag in ipairs(flags) do H[flag] = 0 end
                render(H, seat)
                equal(e.atc_proc_dir, "FIX01", "real rendered DIRECT token before guarded LOAD")
                local route1, route2 = H.legs_data2, H.legs_data8
                for _, flag in ipairs(flags) do
                    H[flag] = 1
                    equal(D.contexts[seat].fn.cpdlc_patch_load_direct(), false, "MOD/ref/des/hold/calc LOAD refusal " .. flag)
                    press(H, seat, "4R")
                    equal(H[flag], 1, "LOAD refusal preserves existing MOD flag")
                    equal(H.legs_data2, route1, "LOAD refusal preserves Route1 MOD table")
                    equal(H.legs_data8, route2, "LOAD refusal preserves Route2 MOD table")
                    assert(D.contexts[seat].loaded_id == nil, "refused LOAD cannot bind a loaded message")
                    equal(e.page_atc_uplink, 1, "refused LOAD stays on invoking uplink")
                    H[flag] = 0
                end
            end
        end
    end

    -- E: external consumers differ in when they clear, never in delivery proof.
    function cases.transport_takeover()
        for _, profile in ipairs({"biuti", "yal"}) do
            local H, D = fresh(2, 2)
            local b = bridge(H, profile)
            equal(H.send_telex("FIRST", "ONE"), true, "first FIFO admission")
            equal(H.send_telex("SECOND", "TWO"), true, "second FIFO admission")
            D.after_tick()
            local first = assert(b.take(), "first bridge takeover")
            equal(first.packet, "FIRST", "FIFO first packet")
            equal(first.from, "TEST123", "effective callsign at takeover")
            D.after_tick()
            if profile == "yal" then equal(mailbox(H), first.tuple, "occupied tuple cannot be overwritten")
            else contains(mailbox(H), "SECOND", "next packet may wait while first job runs") end
            b.finish(false)
            D.after_tick()
            if profile == "yal" then
                equal(mailbox(H), first.tuple, "failed YAL job retains exact retry tuple")
                local retry = assert(b.take(), "bridge-owned retry takeover")
                equal(retry.packet, "FIRST", "Lua cannot skip failed YAL first packet")
                equal(retry.from, first.from, "retry keeps admitted callsign")
                b.finish(true)
            else
                contains(mailbox(H), "SECOND", "biuti takeover is not a Lua delivery/retry ACK")
            end
            D.after_tick()
            local second = assert(b.take(), "second bridge takeover")
            equal(second.packet, "SECOND", "FIFO second packet")
            b.finish(true)
            D.after_tick()
            equal(mailbox(H), "||", "FIFO drained")
        end
        local H, D = fresh(2, 2)
        H.HBDR_poll_send_message_to = "PARTIAL"
        equal(H.send_telex("QUEUED", "TARGET"), true, "queue behind partial tuple")
        D.after_tick()
        equal(mailbox(H), "PARTIAL||", "partial tuple cannot be overwritten")
        clear_mailbox(H)
        D.after_tick()
        contains(mailbox(H), "QUEUED", "deferred item eventually published")
        for _, property in ipairs({"HBDR_ready", "HBDR_comm_ready"}) do
            for _, absent in ipairs({false, true}) do
                H, D = fresh(2, 2, absent and property or nil)
                if absent then equal(H[property], nil, "missing SDK ref stays absent")
                else H[property] = 0 end
                local sequence, count = H.atc_send_buf_n, H.atc_msg_n
                equal(D.contexts[1].fn.cpdlc_patch_send("REQUEST FL390", 1), false, "readiness refusal")
                equal(H.atc_send_buf_n, sequence, "refused sequence unchanged")
                equal(H.atc_msg_n, count, "refused log unchanged")
                equal(H.atc_resp_state, 0, "refused response unchanged")
            end
        end
        for _, profile in ipairs({"biuti", "yal"}) do
            H, D = fresh(2, 2)
            local b = bridge(H, profile)
            equal(H.send_telex("OLD PUBLISHED", "ONE"), true, "old identity first admission")
            equal(H.send_telex("OLD QUEUED", "TWO"), true, "old identity second admission")
            D.after_tick()
            H.atc_flt_num, H.flt_num_x, H.cpdlc_flt_num = "NEW456", "NEW456", "NEW456"
            tick(H, 0.1)
            local old = assert(b.take(), "published tuple survives identity change")
            equal(old.packet, "OLD PUBLISHED", "published envelope cannot be recalled")
            equal(old.from, "TEST123", "old envelope callsign bound until actual takeover")
            b.finish(true)
            D.after_tick()
            equal(mailbox(H), "||", "unpublished old-generation item discarded")
            equal(H.send_telex("NEW PUBLISHED", "THREE"), true, "new identity admission")
            D.after_tick()
            local new = assert(b.take(), "new identity takeover")
            equal(new.from, "NEW456", "new envelope has new callsign")
            b.finish(true)
        end
        H, D = fresh(2, 2)
        H.HBDR_poll_send_message_to = "OCCUPIED"
        local fills = 0
        while D.can_submit(2) do
            assert(fills < 1024, "bounded FIFO never fills")
            equal(H.send_telex("FILL " .. fills, "SERVER"), true, "fill admission")
            fills = fills + 1
        end
        assert(D.can_submit(1), "fixture must leave exactly one batch slot")
        open(H, 1, "page_atc_logon")
        H.atc_logon_mod = "EDGG"
        local sequence = H.atc_send_buf_n
        press(H, 1, "6R")
        equal(H.atc_logon, "EDYY", "two-packet switch cannot partially change target")
        equal(H.atc_logon_state, 5, "two-packet switch cannot partially change phase")
        equal(H.atc_send_buf_n, sequence, "batch refusal cannot consume sequence")
    end

    -- R1-R3: actual native queue admission, manual commit and LOGON clock owners.
    function cases.admission_lifecycle()
        for _, activated in ipairs({false, true}) do
            local H, D = fresh(2, 2)
            H.HBDR_comm_ready = 0
            equal(H.server_add_req(0, "EDDF", "EGLL", "----", 0), true, "SIM job needs no network readiness")
            if activated then
                H.server_req()
                H.acars_metar_sim_req()
                equal(H.receive_msg, 9, "actual native SIM owner activated")
            end
            H.atc_flt_num, H.flt_num_x, H.cpdlc_flt_num = "NEW456", "NEW456", "NEW456"
            tick(H, 0.1)
            equal(H.server_req_n, 1, "identity cleanup preserves native SIM intent")
            equal(H.server_req_type[1], 0, "preserved job remains SIM, not network")
            equal(H.server_req_icao[1], "EDDF", "preserved SIM target")
            equal(H.server_req_icao2[1], "EGLL", "preserved SIM second target")
            if not activated then
                H.server_req()
                H.acars_metar_sim_req()
            end
            equal(H.server_req_status, 1, "SIM owner remains active without Hoppie")
            equal(H.receive_msg, 9, "identity reset cannot cancel native SIM weather")
            equal(H.acars_atis_status, 1, "SIM read status preserved")
            equal(#D.queue, 0, "SIM owner creates no network envelope")
            equal(mailbox(H), "||", "SIM owner does not publish to Hoppie")
        end
        for _, activated in ipairs({false, true}) do
            local H, D = fresh(2, 2)
            H.server_add_req(3, "EDDF", "", "", 0)
            equal(H.server_req_n, 1, "native weather intent queued")
            if activated then
                H.server_req()
                equal(H.atc_atis_req_n, 1, "native queued job activated")
                H.HBDR_comm_ready = 0
                H.atc_atis_req()
                H.HBDR_comm_ready = 1
            end
            equal(#D.queue, 0, "native intent has no envelope yet")
            assert(D.weather == nil, "fixture must reach the pre-envelope lifecycle boundary")
            H.atc_flt_num, H.flt_num_x, H.cpdlc_flt_num = "NEW456", "NEW456", "NEW456"
            tick(H, 0.1)
            -- This is the real after-ATC weather tail, not an injected envelope.
            H.server_req()
            H.atc_atis_req()
            tick(H, 0.1)
            equal(H.server_req_n, 0, "identity reset retires stale native queued job")
            equal(H.server_req_status, 0, "identity reset clears native queue owner")
            equal(H.atc_atis_req_n, 0, "identity reset clears pre-envelope active flag")
            equal(mailbox(H), "||", "old native weather intent cannot migrate to new identity")
            H.server_add_req(3, "EGLL", "", "", 0)
            H.server_req()
            H.atc_atis_req()
            tick(H, 0.1)
            contains(H.HBDR_poll_send_message_packet, "EGLL", "fresh native job is not blocked by stale cleanup")
            equal(H.HBDR_send_callsign, "NEW456", "fresh weather job uses new identity")
        end
        for seat = 0, 1 do
            local H, D = fresh(2, 2)
            H.HBDR_poll_send_message_to, H.HBDR_poll_send_message_type,
                H.HBDR_poll_send_message_packet = "HELD", "telex", "EXTERNAL"
            equal(H.send_telex("OLD QUEUED", "ONE"), true, "old-generation admission")
            H.atc_flt_num, H.flt_num_x, H.cpdlc_flt_num = "NEW456", "NEW456", "NEW456"
            -- No backend tick between the identity writer and real manual SEND.
            open(H, seat, "page_dl_misc")
            press(H, seat, "4R")
            press(H, seat, "1L", "DISPATCH")
            press(H, seat, "2L", "NEW IDENTITY")
            press(H, seat, "6R")
            press(H, seat, "6R")
            clear_mailbox(H)
            D.after_tick()
            local b = bridge(H, "biuti")
            local sent = assert(b.take(), "new manual admission must remain publishable")
            equal(sent.packet, "NEW IDENTITY", "manual commit cannot hide stale queued identity")
            equal(sent.from, "NEW456", "new manual envelope callsign")
            b.finish(true)
            D.after_tick()
            equal(mailbox(H), "||", "old queued packet must not follow new manual SEND")

            H, D = fresh(2, 2)
            H.atc_logon_state = 0
            H.HBDR_poll_send_message_to, H.HBDR_poll_send_message_type,
                H.HBDR_poll_send_message_packet = "HELD", "telex", "EXTERNAL"
            open(H, seat, "page_atc_logon")
            press(H, seat, "6R")
            equal(H.atc_logon_state, 1, "real LOGON admitted behind occupied mailbox")
            local timer = H.atc_logon_timer
            for elapsed = 1, 130 do tick(H, 1) end
            equal(H.atc_logon_state, 1, "unpublished LOGON cannot become SENT or expire")
            equal(H.atc_logon_timer, timer, "unpublished LOGON parks native clock")
            equal(mailbox(H), "HELD|telex|EXTERNAL", "LOGON cannot overwrite occupied mailbox")
            clear_mailbox(H)
            tick(H, 0.1)
            local b2 = bridge(H, "biuti")
            local logon = assert(b2.take(), "held LOGON eventually published")
            contains(logon.packet, "/REQUEST LOGON", "published original LOGON packet")
            equal(logon.to, "EDYY", "published original LOGON target")
            b2.finish(true)
            tick(H, 2.1)
            equal(H.atc_logon_state, 2, "publication resumes native LOGON progression")
            for elapsed = 1, 120 do tick(H, 1) end
            equal(H.atc_logon_state, 3, "published unanswered LOGON still times out naturally")
            contains(H.HBDR_poll_send_message_packet, "/LOGOFF", "published session timeout retains forced LOGOFF")
        end
    end

    -- F: real poll fields + native backend; INIT hook only, not a full FMC reset replay.
    function cases.parser_reset()
        local function poll(H, kind, packet, station)
            H.HBDR_poll_message_type, H.HBDR_poll_message_packet = kind, packet
            H.HBDR_poll_message_from, H.HBDR_poll_queue_clear = station, 0
            tick(H, 0.01)
            equal(H.HBDR_poll_queue_clear, 1, "native poll ownership acknowledgement")
            local count = H.atc_msg_n
            tick(H, 0.01)
            equal(H.atc_msg_n, count, "uncleared inbox cannot ingest twice")
            H.HBDR_poll_message_packet, H.HBDR_poll_message_from = "", ""
            H.HBDR_poll_message_type, H.HBDR_poll_queue_clear = "", 0
        end
        for _, control in ipairs({"LOGOFF", "LOGON ACCEPTED", "CONTROLLER TERMINATED CPDLC"}) do
            local H = fresh(2, 2)
            H.atc_req_atis_icao2, H.atc_req_atis_icao3, H.atc_atis_state = "EDYY", "EDYY", 0
            poll(H, "info", control, "EDYY")
            equal(H.atc_logon_state, 5, "same-facility INFO is not session control")
            equal(H.atc_msg_n, 1, "ordinary INFO remains storeable")
        end
        local H, D = fresh(2, 2)
        poll(H, "cpdlc", "/data2/700//N/LOGOFF", "OTHER")
        equal(H.atc_logon_state, 5, "foreign CPDLC cannot terminate session")
        uplink(H, "CLIMB TO FL370", "WU")
        open(H, 1, "page_atc_uplink", 1)
        press(H, 1, "5R")
        equal(H.atc_resp_state, 1, "real accepted response before forced teardown")
        H.atc_abort_msgs()
        tick(H, 2.1)
        equal(H.atc_resp_state, 0, "terminal mutation cancels response")
        equal(H.atc_resp_state_idx, 0, "terminal mutation cancels binding")
        equal(H.atc_resp_state_msg, "", "terminal mutation cancels captured text")
        equal(H.atc_msg_status[1], 12, "no later finalizer resurrection")
        local count = H.atc_msg_n
        D.contexts[0].env.atc_req_spd = "250"
        D.contexts[1].env.atc_req_spd = "280"
        load_into(spec.init_hook, "installed-INIT-hook-only", H)
        equal(H.atc_msg_n, count, "transaction reset preserves native retained store")
        for seat = 0, 1 do
            local ctx = D.contexts[seat]
            assert(ctx.verify == nil and ctx.selected_id == nil, "INIT invalidates both UI bindings")
            equal(ctx.env.atc_req_spd, "---", "INIT clears local editable draft")
        end
    end

    function cases.aoc_delete()
        for seat = 0, 1 do
            local H, D = fresh(2, 2)
            open(H, seat, "page_dl_misc")
            press(H, seat, "4R")
            local e = D.contexts[seat].env
            press(H, seat, "1L", "DISPATCH")
            press(H, seat, "2L", "HELLO")
            press(H, seat, "6R")
            equal(e.cpdlc_patch_aoc_page, 2, "AOC VERIFY")
            press(H, seat, "6L")
            press(H, seat, "1L", ">DELETE")
            equal(e.cpdlc_patch_aoc_target, "", "AOC target DELETE")
            equal(e.cpdlc_patch_aoc_text[1], "HELLO", "target DELETE retains own text")
            local sequence = H.atc_send_buf_n
            press(H, seat, "6R")
            equal(e.cpdlc_patch_aoc_page, 1, "empty target cannot VERIFY")
            equal(H.atc_send_buf_n, sequence, "empty target cannot send")
            equal(D.contexts[1 - seat].env.cpdlc_patch_aoc_text[1], "", "AOC draft tables not aliased")
        end
    end

    function cases.protocol_realism()
        for seat = 0, 1 do
            local H, D, values = fresh(2, 2)
            uplink(H, "EXPECT FL370", "R")
            local e = open(H, seat, "page_atc_uplink", 1)
            render(H, seat)
            assert(not string.find(frame(values, seat), "<REJECT", 1, true), "FANS R cannot advertise UNABLE")
            local sequence = H.atc_send_buf_n
            press(H, seat, "5L")
            equal(e.page_atc_reject, 0, "FANS R cannot enter reject editor")
            equal(H.atc_send_buf_n, sequence, "FANS R negative cannot send")
            for _, text in ipairs({"MAYDAY MAYDAY MAYDAY", "PAN PAN PAN", "CANCEL EMERGENCY"}) do
                D.contexts[seat].fn.cpdlc_patch_compose_open("ATC EMERGENCY", text, 1)
                equal(e.cpdlc_patch_compose_rsp, 0, "FANS DM55/56/58 response attribute")
            end
            H, D = fresh(1, 2)
            uplink(H, "EXPECT FL370", "R")
            e = open(H, seat, "page_dl_cpdlc_message", 1)
            press(H, seat, "5L")
            equal(e.page_dl_cpdlc_unable, 1, "ATN R eligibility is not banned by FANS-only rule")
            H, D = fresh(2, 2)
            uplink(H, "CLIMB TO FL370", "WU")
            e = open(H, seat, "page_dl_cpdlc_message", 1)
            press(H, seat, "6R")
            equal(H.atc_resp_state, 2, "non-CMU1 FANS STANDBY reachable")
            tick(H, 2.1)
            equal(H.atc_msg_status[1], 3, "STANDBY persists")
            equal(H.msg_label(3), "OPEN", "FANS STANDBY retains OPEN log label")
            sequence = H.atc_send_buf_n
            press(H, seat, "6R")
            equal(H.atc_send_buf_n, sequence, "duplicate STANDBY refused")
            for _, mode in ipairs({1, 2}) do
                H, D, values = fresh(mode, 2)
                uplink(H, "CLIMB TO FL370", "WU")
                open(H, seat, "page_dl_cpdlc_message", 1)
                press(H, seat, "5R")
                tick(H, 2.1)
                equal(H.atc_msg_status[1], mode == 2 and 4 or 5, "mode-specific positive status")
                local label = mode == 2 and "ACCEPTED" or "CLOSED"
                equal(H.msg_label(H.atc_msg_status[1]), label, "persisted positive response label")
                for viewer = 0, 1 do
                    open(H, viewer, "page_atc_log")
                    render(H, viewer)
                    contains(frame(values, viewer), label, "both CDUs render committed positive label")
                end
            end
            H, D = fresh(2, 2)
            H.atc_send_buf_n = 2000
            equal(D.contexts[seat].fn.cpdlc_patch_send("REQUEST FL370", 1), true, "real outgoing request")
            equal(H.atc_send_buf_n, 1, "successful native request wraps sequence locally")
            local downlink = H.atc_msg_cpdlc_dn[1]
            local id = D.message_id(1)
            tick(H, 2.1)
            for _, reply in ipairs({{"OTHER", "WILCO"}, {"EDYY", " standby "}, {"EDYY", "REQUEST DEFERRED"}}) do
                H.parse_cpdlc("/data2/800/" .. downlink .. "/N/" .. reply[2], reply[1], 0)
                local row
                for index = 1, H.atc_msg_n do if D.message_id(index) == id then row = index end end
                assert(row, "outgoing row identity lost")
                equal(H.atc_msg_status[row], 2, "foreign/preliminary reply cannot close outgoing request")
                assert(H.atc_msg_timer[row] > 0, "nonclosing response retains timeout owner")
            end
            H.parse_cpdlc("/data2/801/" .. downlink .. "/N/WILCO", "EDYY", 0)
            for index = 1, H.atc_msg_n do
                if D.message_id(index) == id then
                    equal(H.atc_msg_status[index], 11, "correlated final response closes request")
                    equal(H.atc_msg_timer[index], 0, "final response clears timeout")
                end
            end
        end
    end

    function cases.intentional_response()
        for seat = 0, 1 do
            for _, mode in ipairs({1, 2}) do
                local H, D, values = fresh(mode, 2)
                local supported = D.legacy_effective_rsp ~= nil
                for _, text in ipairs({"CLD TEST CLEARANCE", "EDYY PDC TEST CLEARANCE"}) do
                    uplink(H, text, "")
                    equal(H.atc_msg_rsp[1], 0, "wire response remains absent")
                    equal(D.response_class(1), supported and 2 or 0, "known I06 exception only")
                    equal(H.atc_msg_timer[1], supported and 100 or 0, "effective response timer")
                    open(H, seat, "page_dl_cpdlc_message", 1)
                    render(H, seat)
                    local sequence = H.atc_send_buf_n
                    press(H, seat, "5R")
                    if supported then
                        assert(D.response, "advertised I06 WILCO must be admitted")
                        equal(D.response.rsp, 2, "response owner uses effective class")
                        tick(H, 2.1)
                        contains(H.HBDR_poll_send_message_packet, "/N/WILCO", "I06 response packet")
                        equal(H.atc_msg_status[1], mode == 2 and 4 or 5, "I06 response finalized")
                        clear_mailbox(H)
                    else
                        equal(H.atc_send_buf_n, sequence, "no new inference without verified I06")
                    end
                end
                for _, item in ipairs({{"", "ORDINARY FREE TEXT", 0},
                    {"N", "CLD NO RESPONSE", 0}, {"NE", "EDYY PDC NO RESPONSE", 0},
                    {"UNKNOWN", "CLD UNKNOWN ATTRIBUTE", 0}, {"", "CLD INFO", 2}}) do
                    H.parse_cpdlc("/data2/999//" .. item[1] .. "/" .. item[2], "EDYY", item[3])
                    equal(D.response_class(1), 0, "explicit/non-CPDLC no-response preserved")
                    equal(H.atc_msg_timer[1], 0, "no-response timer remains zero")
                    open(H, seat, "page_dl_cpdlc_message", 1)
                    render(H, seat)
                    local sequence = H.atc_send_buf_n
                    press(H, seat, "5R")
                    equal(H.atc_send_buf_n, sequence, "no-response row cannot emit WILCO")
                    assert(D.response == nil, "no-response row must have no owner")
                end
                -- Attribute evidence follows stable message identities, then is
                -- removed with the row and restored by a failed manual batch.
                local id = D.message_id(1)
                equal(D.response_attributes[id], false, "INFO source evidence")
                assert(D.begin_manual(1))
                H.del_msg_log(1)
                assert(D.response_attributes[id] == nil)
                H.HBDR_ready = 0
                equal(D.end_manual(), false, "failed batch rolls back")
                equal(D.response_attributes[id], false, "attribute evidence rolled back")
                H.HBDR_ready = 1
                H.del_msg_log(D.message_index(id))
                assert(D.response_attributes[id] == nil)
            end
        end
    end

    assert(cases[spec.scenario], "Unknown focused scenario " .. tostring(spec.scenario))()
    print("SCENARIO " .. spec.scenario .. " OK")
    print("LIMIT: dry owner contracts only; full init/flight/landing/LOAD-EXEC, HTTP and simulator NOT EXECUTED")
end
