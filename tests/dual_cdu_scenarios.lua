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
    local function fresh(mode, cmu, absent_ref, unbooted)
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
        H.raw_table = function(key)
            assert(key == "cpdlc_dual" or key == "apt_word", "unexpected raw table registration: " .. key)
        end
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
            B738DR_metar_source = 1,
            B738DR_atc_message = 0, B738DR_acars_message = 0, B738DR_ding_dong = 0,
            B738DR_fmc_message_warn = 0, B738DR_fmc_message_warn2 = 0,
            B738DR_fmc_beep_sound = 1, B738DR_fms_msg_sound = 0,
            HBDR_ready = 1, HBDR_comm_ready = 1, HBDR_mode = 0, HBDR_poll_queue_clear = 0,
            simDR_zulu_hours = 12, simDR_zulu_minutes = 34, simDR_zulu_seconds = 0,
            simDR_altitude_pilot = 35000,
            simDR_payload_weight = 0, B738DR_def_app_rnp = 0, B738DR_def_dme_update = 0,
            B738DR_b737_variant = 2, B738DR_wings_variant = 0, B738DR_73x = 0,
            B738DR_vnav_common = 0, B738DR_vnav_baro_comp = 0,
        }
        for name, value in pairs(numeric) do reference(name, "number", value) end
        reference("simDR_on_ground", "table", {[0] = 1, [1] = 1, [2] = 1})
        reference("simDR_fuel_tank_weight_kg", "table", {[0] = 0, [1] = 0, [2] = 0})
        for _, name in ipairs({"B738DR_nearest_apt_dist", "B738DR_nearest_apt_lat", "B738DR_nearest_apt_lon"}) do
            reference(name, "table", {})
        end
        H.is_timer_scheduled = function() return false end
        H.run_after_time = function(fn, delay)
            equal(type(fn), "function", "native timer callback")
            assert(delay == 3.5 or delay == 2, "native INIT or weather VHF timer")
        end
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
        if refs.HBDR_send_callsign then H.HBDR_send_callsign = "TEST123" end
        H.HBDR_callsign, H.hbdr_callsign_old = "TEST123", "TEST123"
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
        if not unbooted then
            assert(H.cpdlc_dual.boot(), H.cpdlc_dual.boot_error)
            H.cpdlc_dual.observe()
        end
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

    -- Same relative order as the native weather tail and datalink tick, with
    -- only unrelated aircraft physics omitted. Emptying the tuple is takeover.
    local function weather_step(H, seconds)
        H.SIM_PERIOD = seconds or 0.1
        H.B738_read_atis()
        H.acars_metar_req()
        H.acars_atis_req()
        H.B738_atc_comm()
        load_into(spec.after_tick_hook, "weather-after-tick-hook", H)
        H.server_req()
        H.atc_atis_req()
    end
    local function weather_start(H, kind, a, b, c)
        assert(H.server_add_req(kind, a or "EDDF", b or "----", c or "----", 1))
        for _ = 1, 4 do weather_step(H) end
    end
    local function weather_info(H, packet)
        H.HBDR_poll_message_from, H.HBDR_poll_message_type = "acars", "info"
        H.HBDR_poll_message_packet, H.HBDR_poll_queue_clear = packet, 0
        weather_step(H)
        equal(H.HBDR_poll_queue_clear, 1, "INFO consumed")
        H.HBDR_poll_message_packet, H.HBDR_poll_message_from = "", ""
        H.HBDR_poll_message_type, H.HBDR_poll_queue_clear = "", 0
    end
    local function weather_drain(H)
        for _ = 1, 5 do weather_step(H) end
        equal(H.server_req_n, 0, "completed weather job retires without timeout")
        equal(H.receive_msg, 0, "completed receive owner released")
        equal(H.acars_atis_status, 0, "completed timer retired")
    end

    function cases.helper_weather_publication()
        for _, profile in ipairs({"immediate", "delayed"}) do
            local H, D = fresh()
            assert(H.send_metar("EDDF", "SERVER"))
            assert(H.send_telex("AOC TEXT", "OPS"))
            D.flush()
            equal(mailbox(H), "SERVER|inforeq|METAR EDDF", "weather wire unchanged")
            local seq = H.atc_send_buf_n
            for _ = 1, profile == "immediate" and 0 or 3 do tick(H) end
            equal(mailbox(H), "SERVER|inforeq|METAR EDDF", "occupied outbox never overwritten")
            clear_mailbox(H) -- SI takes immediately; Hoppie may clear on completion.
            tick(H)
            equal(mailbox(H), "OPS|telex|AOC TEXT", profile .. " successor after takeover")
            equal(H.atc_send_buf_n, seq, "weather/TELEX do not consume CPDLC sequence")
            clear_mailbox(H)
            tick(H)
            equal(mailbox(H), "||", "no retry from empty tuple alone")
        end
        for _, network in ipairs({0, 1}) do
            local H = fresh()
            H.B738DR_online_network = network
            weather_start(H, 2)
            contains(mailbox(H), network == 0 and "SERVER|inforeq|VATATIS EDDF_D"
                or "SERVER|inforeq|IVAOATIS EDDF_GND", "native ATIS request vocabulary")
        end
        local H, D = fresh()
        H.HBDR_poll_send_message_to, H.HBDR_poll_send_message_type,
            H.HBDR_poll_send_message_packet = "HELD", "telex", "EXTERNAL"
        weather_start(H, 1)
        for _ = 1, 10 do weather_step(H, 5) end
        equal(H.server_req_n, 1, "unpublished weather cannot expire behind occupied mailbox")
        equal(H.acars_timeout_timer, 0, "weather clock parked before publication")
        assert(D.weather and not D.weather.published, "real weather envelope queued")
        clear_mailbox(H)
        weather_step(H)
        equal(mailbox(H), "SERVER|inforeq|METAR EDDF", "publication after occupied mailbox drains")
        weather_step(H)
        equal(H.acars_timeout_timer, 30, "native weather timeout starts after publication")
        clear_mailbox(H)
        weather_step(H, 1)
        equal(H.acars_timeout_timer, 29, "Helper takeover does not stop response timeout")
        equal(H.server_req_n, 1, "takeover is not weather completion")
        weather_info(H, "EDDF METAR REPORT UNAVAILABLE")
        weather_drain(H)
    end

    function cases.helper_weather_repeated()
        for _, body in ipairs({"EDDF 141200Z 24005KT CAVOK 10/05 Q1013", "UNAVAILABLE"}) do
            local H = fresh()
            for repeat_index = 1, 2 do
                weather_start(H, 1)
                equal(mailbox(H), "SERVER|inforeq|METAR EDDF", "identical METAR publication " .. repeat_index)
                clear_mailbox(H)
                weather_info(H, "EDDF METAR REPORT " .. body)
                weather_drain(H)
                equal(H.acars_msg_n, repeat_index, "each requested report retained, including identical text")
                contains(H.acars_msg_txt[1], "EDDF METAR REPORT " .. body, "report text retained")
                equal(H.acars_msg_vwd[1], "     ", "new report unread")
            end
        end
    end

    function cases.helper_weather_sequence()
        local H = fresh()
        weather_start(H, 1, "EDDF", "EGLL", "LFPG")
        for index, icao in ipairs({"EDDF", "EGLL", "LFPG"}) do
            equal(mailbox(H), "SERVER|inforeq|METAR " .. icao, "multi-ICAO publication " .. index)
            clear_mailbox(H)
            weather_info(H, icao .. " METAR REPORT UNAVAILABLE")
            for _ = 1, 4 do weather_step(H) end
        end
        weather_drain(H)
        equal(H.acars_msg_n, 3, "all three ICAOs stored")
        weather_start(H, 2)
        contains(mailbox(H), "SERVER|inforeq|VATATIS EDDF_D", "ATIS after METAR")
        clear_mailbox(H)
        weather_info(H, "EDDF ATIS REPORT EDDF INFORMATION A WIND 240/05 QNH 1013")
        weather_drain(H)
        equal(H.acars_msg_n, 4, "ATIS stored after METAR batch")
    end

    function cases.helper_weather_lifecycle()
        local H, D = fresh()
        weather_start(H, 1)
        clear_mailbox(H)
        for _ = 1, 33 do weather_step(H, 1) end
        equal(H.server_req_n, 0, "native timeout retires job")
        weather_start(H, 1)
        equal(mailbox(H), "SERVER|inforeq|METAR EDDF", "same request after timeout")
        clear_mailbox(H)
        weather_info(H, "EDDF METAR REPORT UNAVAILABLE")
        weather_drain(H)

        -- Pending native intents and unpublished envelopes cannot migrate.
        H.HBDR_poll_send_message_to, H.HBDR_poll_send_message_type,
            H.HBDR_poll_send_message_packet = "HELD", "telex", "EXTERNAL"
        weather_start(H, 1, "EGLL", "LFPG")
        H.atc_flt_num, H.flt_num_x = "NEW456", "NEW456"
        weather_step(H)
        clear_mailbox(H)
        for _ = 1, 4 do weather_step(H) end
        equal(mailbox(H), "||", "callsign change cancels old unpublished weather")
        equal(H.server_req_n, 0, "old native job removed")
        weather_start(H, 1, "EGLL")
        equal(H.HBDR_send_callsign, "NEW456", "new weather uses new identity")
        clear_mailbox(H)
        D.reset_shared("test explicit reset")
        weather_info(H, "EGLL METAR REPORT UNAVAILABLE")
        for _ = 1, 5 do weather_step(H) end
        equal(mailbox(H), "||", "published old result cannot create follow-up")

        H, D = fresh()
        weather_start(H, 1, "EDDF", "EGLL")
        clear_mailbox(H)
        H.B738_init2()
        equal(H.server_req_n, 0, "native INIT clears weather intents")
        equal(#D.queue, 0, "native INIT clears unpublished envelopes")
        H.atc_flt_num, H.flt_num_x = "RELOAD1", "RELOAD1"
        H.atc_logon = "EDYY"
        weather_start(H, 1)
        equal(mailbox(H), "SERVER|inforeq|METAR EDDF", "weather after native INIT")
    end

    function cases.helper_weather_info_isolation()
        for _, role in ipairs({1, 2, 3}) do
            local H, D = fresh()
            weather_start(H, role)
            clear_mailbox(H)
            for _, text in ipairs({"LOGON ACCEPTED", "LOGOFF", "CONTROLLER TERMINATED CPDLC",
                "PROCEED DIRECT TO NERDU", "/data2/1/1/WU/LOGOFF", "UNAVAILABLE"}) do
                local session, count = H.atc_logon_state, H.atc_msg_n
                weather_info(H, "EDDF " .. (role == 1 and "METAR" or "ATIS") .. " REPORT " .. text)
                equal(H.atc_logon_state, session, "weather cannot control session")
                equal(H.atc_resp_state, 0, "weather cannot arm response")
                equal(H.atc_proc_dir or "", "", "weather cannot arm direct-to")
                if H.atc_msg_n > count then
                    equal(H.atc_msg_rsp[1], 0, "INFO never requires CPDLC response")
                    equal(H.atc_msg_timer[1], 0, "INFO has no response timer")
                    for seat = 0, 1 do
                        local e = open(H, seat, "page_atc_uplink", 1)
                        render(H, seat)
                        equal(e.atc_proc_dir, "", "REPORT text cannot render a direct-to token")
                        assert(not D.contexts[seat].fn.cpdlc_patch_direct_loadable(), "INFO cannot LOAD")
                    end
                end
                equal(#D.queue, 0, "no weather control downlink")
                equal(mailbox(H), "||", "no automatic response/fallback for REPORT")
            end
        end
    end

    function cases.helper_weather_dual_ui()
        for seat = 0, 1 do
            local H, D = fresh()
            local e = open(H, seat, "page_dl_wxr_req")
            e.ac_atis_icao, e.ac_atis_icao2, e.ac_atis_icao3 = "EDDF", "----", "----"
            press(H, seat, "5R", "")
            equal(e.page_dl_requests, 1, "weather SEND returns to requests on own CDU")
            for _ = 1, 4 do weather_step(H) end
            equal(mailbox(H), "SERVER|inforeq|METAR EDDF", "CDU weather producer")
            clear_mailbox(H)
            weather_info(H, "EDDF METAR REPORT UNAVAILABLE")
            weather_drain(H)
            equal(H.acars_msg_n, 1, "both CDUs share received weather store")
            equal(D.contexts[1-seat].env.page_dl_wxr_req, 0, "other CDU navigation untouched")
        end
    end

    function cases.helper_weather_legacy()
        for _, role in ipairs({2, 3}) do
            local H = fresh()
            weather_start(H, role)
            equal(mailbox(H), "SERVER|inforeq|VATATIS EDDF_D", "Hoppie DEP attempt")
            clear_mailbox(H)
            weather_info(H, "THIS ATIS IS NOT AVAILABLE")
            equal(mailbox(H), "SERVER|inforeq|VATATIS EDDF", "native Hoppie fallback retained")
            equal(H.server_req_n, 1, "fallback is not a completed weather job")
            clear_mailbox(H)
            weather_info(H, "EDDF INFORMATION A WIND 240/05 QNH 1013")
            weather_drain(H)
        end
    end

    function cases.helper_weather_mismatch()
        for _, role in ipairs({1, 2, 3}) do
            local H = fresh()
            weather_start(H, role)
            clear_mailbox(H)
            local receive, counter, atis = H.receive_msg, H.acars_metar_req_n, H.atc_atis_state
            local atc_count = H.atc_msg_n
            local wrong_kind = role == 1 and "ATIS" or "METAR"
            for _, report in ipairs({"EDDF " .. wrong_kind .. " REPORT UNAVAILABLE",
                "EGLL " .. (role == 1 and "METAR" or "ATIS") .. " REPORT UNAVAILABLE",
                "EDDF " .. wrong_kind .. " REPORT",
                "EGLL " .. (role == 1 and "METAR" or "ATIS") .. " REPORT",
                "EGLL " .. (role == 1 and "METAR" or "ATIS") .. " REPORT\r\n"}) do
                weather_info(H, report)
                equal(H.receive_msg, receive, "unrelated REPORT preserves receive role")
                equal(H.acars_metar_req_n, counter, "unrelated REPORT preserves METAR progress")
                equal(H.atc_atis_state, atis, "unrelated REPORT preserves fallback stage")
                equal(H.server_req_n, 1, "unrelated REPORT cannot finish job")
                equal(H.atc_msg_n, atc_count, "unrelated REPORT is not an ATC uplink")
                contains(H.acars_msg_txt[1], string.gsub(report, "%s+$", ""), "unrelated REPORT remains readable")
                equal(mailbox(H), "||", "unrelated REPORT creates no fallback")
                assert(H.acars_timeout_timer > 0, "unrelated REPORT does not stop timeout")
            end
            weather_info(H, "EDDF " .. (role == 1 and "METAR" or "ATIS") .. " REPORT UNAVAILABLE")
            weather_drain(H)
        end
        local H = fresh()
        H.HBDR_comm_ready = 0
        H.HBDR_poll_message_from, H.HBDR_poll_message_type = "acars", "info"
        H.HBDR_poll_message_packet = "EDDF METAR REPORT UNAVAILABLE"
        weather_step(H)
        equal(H.HBDR_poll_queue_clear, 0, "unmatched INFO still respects native comm gate")
        equal(H.acars_msg_n, 0, "no bypass of native receive readiness")
        H.HBDR_comm_ready = 1
        weather_step(H)
        equal(H.HBDR_poll_queue_clear, 1, "unsolicited labeled weather drained once ready")
        equal(H.acars_msg_n, 1, "unsolicited labeled weather remains ACARS")
    end

    function cases.helper_weather_queued()
        local H = fresh()
        weather_start(H, 1, "EDDF", "EGLL")
        assert(H.server_add_req(1, "EDDF", "----", "----", 0))
        assert(H.server_add_req(2, "EDDF", "----", "----", 1))
        for _, request in ipairs({{"METAR EDDF", "EDDF METAR REPORT UNAVAILABLE"},
            {"METAR EGLL", "EGLL METAR REPORT UNAVAILABLE"},
            {"METAR EDDF", "EDDF METAR REPORT UNAVAILABLE"},
            {"VATATIS EDDF_D", "EDDF ATIS REPORT UNAVAILABLE"}}) do
            for _ = 1, 8 do
                if H.HBDR_poll_send_message_packet ~= "" then break end
                weather_step(H)
            end
            equal(mailbox(H), "SERVER|inforeq|" .. request[1], "queued job publication")
            clear_mailbox(H)
            weather_info(H, request[2])
        end
        weather_drain(H)
        equal(H.acars_msg_n, 4, "queued identical job does not rearm the active job")
        equal(mailbox(H), "||", "queue drains without duplicate requests")
    end

    function cases.native_lifecycle()
        for _, config in ipairs({{0, 0}, {1, 1}, {2, 1}, {2, 2}}) do
            local H, D, values = fresh(config[1], config[2], nil, true)
            H.HBDR_ready, H.HBDR_comm_ready = 0, 0
            H.HBDR_callsign, H.HBDR_send_callsign, H.hbdr_callsign_old = "", "", ""
            H.B738_init2() -- Actual stock body and installed entry hook, before first boot.
            equal(H.atc_logon_state, 0, "native cold logon state")
            equal(H.atc_flt_num, "--------", "native cold flight ID")
            assert(D.boot(), D.boot_error)
            tick(H)
            equal(H.HBDR_send_callsign, "", "no placeholder bootstrap")
            for seat = 0, 1 do
                local e = open(H, seat, "page_dl_menu")
                render(H, seat)
                contains(frame(values, seat), "DLNK", "cold CDU render")
                e.atc_req_spd = seat == 0 and "250" or "280"
                e.cpdlc_patch_aoc_target = seat == 0 and "CAPT" or "FO"
            end
            H.flt_num_x, H.HBDR_ready = "COLD123", 1
            tick(H)
            equal(H.HBDR_send_callsign, "COLD123", "native cold comm bootstrap")
            equal(#D.queue, 0, "bootstrap is not a network SEND")
            H.HBDR_callsign, H.HBDR_comm_ready = "COLD123", 1
            H.atc_logon, H.atc_logon_state = "EDYY", 5
            uplink(H, "CLIMB TO FL370", "WU")
            local id, count = D.message_id(1), H.atc_msg_n
            for seat = 0, 1 do open(H, seat, "page_atc_uplink", 1) end
            D.contexts[0].verify = {dirty = false}
            D.contexts[1].verify = {dirty = false}
            H.B738_init2() -- Same namespace reset after both contexts were used.
            equal(H.atc_msg_n, count, "native reset retains historical store")
            equal(D.message_id(1), id, "retained store keeps stable identity")
            equal(H.atc_logon_state, 0, "native reset terminates old session")
            equal(#D.queue, 0, "native reset purges pending sends")
            for seat = 0, 1 do
                local ctx = D.contexts[seat]
                assert(ctx.selected_id == nil and ctx.verify == nil, "reset clears both view bindings")
                equal(ctx.env.atc_req_spd, "---", "reset clears both speed drafts")
                equal(ctx.env.cpdlc_patch_aoc_target, "", "reset clears both AOC drafts")
                for _, page in ipairs(D.native_pages) do equal(ctx.env[page], 0, "reset page " .. page) end
                open(H, seat, "page_dl_menu")
                render(H, seat)
                contains(frame(values, seat), "DLNK", "post-reset CDU render")
            end
            H.B738_init2()
            tick(H)
            equal(H.atc_logon_state, 0, "repeated reset remains logged off")
            equal(H.atc_msg_n, count, "repeated reset does not delete history")
        end
    end

    function cases.reconnect_lifecycle()
        for _, profile in ipairs({"biuti", "yal"}) do
            local H, D = fresh(2, 2)
            local b = bridge(H, profile)
            assert(H.send_cpdlc_direct("FIRST", 0, 0, "EDYY"))
            assert(H.send_cpdlc_direct("SECOND", 0, 0, "EDYY"))
            D.flush()
            local first = mailbox(H)
            H.HBDR_ready, H.HBDR_comm_ready = 0, 0
            tick(H, 0.1)
            equal(mailbox(H), first, "disconnect preserves owned mailbox")
            equal(#D.queue, 1, "disconnect preserves unpublished FIFO")
            for seat = 0, 1 do
                open(H, seat, "page_atc_req_alt")
                press(H, seat, "1L", seat == 0 and "370" or "390")
            end
            H.HBDR_ready = 1
            H.HBDR_callsign, H.HBDR_send_callsign = "", ""
            tick(H)
            equal(H.HBDR_send_callsign, "TEST123", "reconnect republishes owned identity before comm")
            equal(mailbox(H), first, "reconnect does not overwrite mailbox")
            H.HBDR_callsign, H.HBDR_comm_ready = "TEST123", 1
            assert(b.take())
            b.finish(true)
            tick(H)
            contains(H.HBDR_poll_send_message_packet, "SECOND", "reconnect drains FIFO in order")
            equal(#b.sent, 1, "publisher did not replay first envelope")
            assert(b.take())
            b.finish(true)
            tick(H)
            equal(mailbox(H), "||", "reconnect drains exactly once")
            equal(#D.queue, 0, "reconnect FIFO empty")
            H.HBDR_ready, H.HBDR_comm_ready = 0, 0
            H.atc_flt_num, H.flt_num_x = "NEW456", "NEW456"
            tick(H)
            H.HBDR_ready = 1
            tick(H)
            equal(H.HBDR_send_callsign, "NEW456", "empty-mailbox new identity bootstraps offline")
            equal(#D.queue, 0, "new identity does not resurrect old FIFO")
            H.HBDR_callsign, H.HBDR_comm_ready = "NEW456", 1
            tick(H)
            equal(mailbox(H), "||", "comm recovery has no unsolicited send")
        end
    end

    function cases.logon_attempt_lifecycle()
        for seat = 0, 1 do
            local H, D = fresh(2, 2)
            H.atc_logon_state, H.atc_logon_timer = 1, 2
            assert(H.send_cpdlc_direct("REQUEST LOGON", 0, 0, "EDYY"))
            D.flush()
            clear_mailbox(H) -- External takeover; no delivery acknowledgement is invented.
            tick(H, 2.1)
            equal(H.atc_logon_state, 2, "first logon genuinely entered progress")
            H.HBDR_comm_ready = 0
            tick(H, 121)
            equal(H.atc_logon_state, 3, "first logon times out while disconnected")
            assert(D.logoff_retry, "native timeout schedules unavailable LOGOFF")
            tick(H, 2.1)
            equal(H.atc_logon_state, 0, "first attempt returns to idle")
            local retry = D.logoff_retry
            H.HBDR_comm_ready = 1
            open(H, seat, "page_atc_logon")
            local generation, send = D.generation, H.send_cpdlc_direct
            H.send_cpdlc_direct = function(...)
                local ok = send(...)
                H.HBDR_comm_ready = 0 -- Admission succeeded, commit must roll back.
                return ok
            end
            press(H, seat, "6R")
            equal(H.atc_logon_state, 0, "failed commit restores idle state")
            equal(D.generation, generation, "failed commit cannot replace attempt")
            equal(D.logoff_retry, retry, "failed commit retains old retry owner")
            equal(#D.queue, 0, "failed commit publishes no new attempt")
            H.send_cpdlc_direct, H.HBDR_comm_ready = send, 1
            press(H, seat, "6R") -- Same facility/callsign, before another automatic tick.
            equal(H.atc_logon_state, 1, "same-facility second attempt admitted")
            assert(D.logoff_retry == nil, "old LOGOFF retry must not survive new attempt")
            tick(H)
            contains(H.HBDR_poll_send_message_packet, "/REQUEST LOGON", "new attempt publishes logon")
            clear_mailbox(H)
            tick(H)
            equal(mailbox(H), "||", "old timeout cannot LOGOFF the new attempt")
            assert(retry ~= D.logoff_retry, "old retry owner retired")
        end
        local H, D = fresh(2, 2)
        H.atc_logon_state, H.HBDR_comm_ready = 0, 0
        equal(H.send_cpdlc_direct("LOGOFF", 0, 0, "EDYY"), false, "automatic old LOGOFF cannot send offline")
        assert(D.logoff_retry, "direct-path prior retry exists")
        H.HBDR_comm_ready = 1
        assert(H.send_cpdlc_direct("LOGOFF", 0, 0, "EDYY")) -- Already queued, but unpublished.
        H.atc_logon_state, H.atc_logon_timer = 1, 2
        assert(H.send_cpdlc_direct("REQUEST LOGON", 0, 0, "EDYY"))
        equal(#D.queue, 1, "direct logon replaces old unpublished control work")
        assert(D.logoff_retry == nil, "direct logon retires old retry")
        D.flush()
        contains(H.HBDR_poll_send_message_packet, "/REQUEST LOGON", "direct new logon is not purged")
        for _, manual in ipairs({false, true}) do
            H, D = fresh(2, 2)
            H.atc_logon_state = 0
            assert(H.send_telex("KEEP AOC", "DISPATCH"))
            assert(H.server_add_req(1, "EDDF", "EGLL", "----", 0))
            local generation = D.generation
            if manual then
                open(H, 1, "page_atc_logon")
                press(H, 1, "6R")
            else
                H.atc_logon_state, H.atc_logon_timer = 1, 2
                assert(H.send_cpdlc_direct("REQUEST LOGON", 0, 0, "EDYY"))
            end
            equal(D.generation, generation, "same-identity logon preserves transport generation")
            equal(#D.queue, 2, "new logon preserves independent AOC queue")
            equal(H.server_req_n, 1, "new logon preserves network-weather queue")
            D.flush()
            equal(H.HBDR_poll_send_message_packet, "KEEP AOC", "AOC remains ahead of new logon")
        end
        for _, kind in ipairs({"cpdlc", "telex"}) do
            H, D = fresh(2, 2)
            if kind == "cpdlc" then
                uplink(H, "CLIMB TO FL370", "WU")
                open(H, 1, "page_atc_uplink", 1)
                press(H, 1, "5R")
            else
                H.atc_resp_state, H.atc_resp_state_timer = 4, 2
                assert(H.send_telex("ACTIVE AOC", "DISPATCH"))
            end
            local owner = assert(D.response, "actual response owner exists")
            equal(owner.envelope.type, kind, "actual envelope ownership")
            H.atc_logon_state, H.atc_logon_timer = 1, 2
            assert(H.send_cpdlc_direct("REQUEST LOGON", 0, 0, "EDYY"))
            if kind == "cpdlc" then
                assert(D.response == nil, "new attempt cancels preceding CPDLC response")
                equal(#D.queue, 1, "canceled CPDLC response cannot follow new logon")
            else
                equal(D.response, owner, "new attempt preserves independent active AOC response")
                equal(#D.queue, 2, "active AOC envelope stays ahead of new logon")
            end
        end
    end

    function cases.logon_accept_admission()
        for seat = 0, 1 do
          for _, phase in ipairs({1, 2}) do
            local H, D = fresh(2, 2)
            H.atc_logon_state = 0
            H.HBDR_poll_send_message_to, H.HBDR_poll_send_message_type,
                H.HBDR_poll_send_message_packet = "HELD", "telex", "EXTERNAL"
            open(H, seat, "page_atc_logon")
            press(H, seat, "6R")
            local owner = assert(D.logon)
            equal(owner.published, nil, "logon really remains unpublished")
            equal(H.parse_cpdlc("/data2/700//N/LOGON ACCEPTED", "EDYY", 0), false,
                "unpublished attempt cannot accept delayed previous-session control")
            equal(H.atc_logon_state, 1, "unpublished logon remains sending")
            equal(D.logon, owner, "rejected old control retains actual logon owner")
            clear_mailbox(H)
            tick(H)
            assert(owner.published, "accepted logon eventually publishes")
            if phase == 2 then tick(H, 2.1) end
            equal(H.atc_logon_state, phase, "actual published native phase")
            D.logon = nil
            equal(H.parse_cpdlc("/data2/703//N/LOGON ACCEPTED", "EDYY", 0), false, "missing attempt owner rejected")
            D.logon, owner.generation = owner, D.generation - 1
            equal(H.parse_cpdlc("/data2/704//N/LOGON ACCEPTED", "EDYY", 0), false, "old generation owner rejected")
            owner.generation, owner.to = D.generation, "OTHER"
            equal(H.parse_cpdlc("/data2/705//N/LOGON ACCEPTED", "EDYY", 0), false, "wrong owner target rejected")
            owner.to = "EDYY"
            equal(H.parse_cpdlc("/data2/701//N/LOGON ACCEPTED", "OTHER", 0), false, "wrong station cannot accept")
            equal(H.parse_cpdlc("/data2/702//N/LOGON ACCEPTED", "EDYY", 0), true, "published owner accepts facility response")
            tick(H, 2.1)
            equal(H.atc_logon_state, 5, "published accepted attempt establishes")
          end
        end
    end

    function cases.verify_edit_lifecycle()
        for seat = 0, 1 do
            for _, value in ipairs({"DUE TO TRAFFIC", ">DELETE"}) do
                local H, D, values = fresh(2, 2)
                local e = open(H, seat, "page_atc_request")
                e.atc_req_spd = "250"
                e.req_ver_due_txt = "ORIGINAL NOTE"
                D.contexts[seat].fn.add_req_msg(1)
                press(H, seat, "6R")
                local snapshot = D.contexts[seat].verify
                press(H, seat, "4L")
                equal(D.contexts[seat].verify, snapshot, "empty edit cannot approve a new snapshot")
                press(H, seat, "4L", "ORIGINAL NOTE")
                equal(D.contexts[seat].verify, snapshot, "identical edit cannot approve a new snapshot")
                press(H, seat, "4L", value)
                local ctx = D.contexts[seat]
                assert(ctx.verify and not ctx.verify.dirty, "successful own VERIFY edit must refresh snapshot")
                render(H, seat)
                local expected = value == ">DELETE" and "" or value
                equal(e.req_ver_due_txt, expected, "native free-text edit contract")
                assert(not string.find(frame(values, seat), "ORIGINAL NOTE", 1, true), "old note not frozen")
                if expected ~= "" then contains(frame(values, seat), expected, "new note visible") end
                local sequence = H.atc_send_buf_n
                press(H, seat, "5R")
                equal(H.atc_send_buf_n, sequence % 2000 + 1, "edited VERIFY admits exactly one request")
                tick(H)
                equal(H.HBDR_poll_send_message_to, "EDYY", "edited request reaches correct facility")
                equal(H.HBDR_poll_send_message_type, "cpdlc", "edited request is CPDLC")
                contains(H.HBDR_poll_send_message_packet, "/REQUEST SPEED @250@", "DELETE still publishes the base request")
                if expected ~= "" then contains(H.HBDR_poll_send_message_packet, expected, "verified note sent") end
                assert(not string.find(H.HBDR_poll_send_message_packet, "ORIGINAL NOTE", 1, true), "old note cannot send")
                equal(e.entry, "", "only successful own scratchpad consumed")
            end
            for _, mutation in ipairs({"destination", "facility reference", "draft ABA"}) do
                local H, D = fresh(2, 2)
                local e = open(H, seat, "page_atc_request")
                e.atc_req_spd = "250"
                D.contexts[seat].fn.add_req_msg(1)
                press(H, seat, "6R")
                if mutation == "destination" then H.des_icao = "LFPG"
                elseif mutation == "facility reference" then H.atc_ref_icao = "LFPG"
                else e.atc_req_spd = "260" e.atc_req_spd = "250" end
                press(H, seat, "4L", "DUE TO TRAFFIC")
                assert(D.contexts[seat].verify.dirty, "own edit cannot launder " .. mutation)
                local sequence = H.atc_send_buf_n
                press(H, seat, "5R")
                equal(H.atc_send_buf_n, sequence, "externally stale VERIFY still cannot send")
            end
        end
    end

    function cases.verify_restore_lifecycle()
        for seat = 0, 1 do
            for _, variant in ipairs({{"page_dl_cpdlc_req", "page_dl_cpdlc_req_ver", 33, "5R"},
                {"page_dl_atc_request", "page_dl_atc_req_verify", 22, "6R"}}) do
                local H, D = fresh(1, 1)
                local e = open(H, seat, variant[1])
                if variant[3] == 33 then
                    press(H, seat, "1L", "35000")
                    press(H, seat, "5R")
                else
                    press(H, seat, "2L")
                    press(H, seat, "2L", "250")
                    press(H, seat, "6R")
                end
                equal(e[variant[2]], 1, "native verify before leaving datalink")
                D.observe()
                e.dl_last, e.dl_last_act_page = variant[3], 1
                if seat == 0 then H.reset_fmc_pages() else H.reset_fmc_pages_fo() end
                e.page_menu, e.dlnk_selected = 1, 0.1
                H.dlnk_sel()
                equal(e[variant[2]], 0, "unverified restored page redirects to editor")
                equal(e[variant[1]], 1, "correct request editor restored")
                equal(e.act_page, 1, "restored editor starts at page one")
                equal(e.atc_req_spd, variant[3] == 33 and "---" or "250", "restore retains local draft")
                equal(D.contexts[1 - seat].env[variant[1]], 0, "restore cannot navigate opposite CDU")
                if variant[3] == 33 then press(H, seat, "5R")
                else press(H, seat, "2L") press(H, seat, "6R") end
                equal(e[variant[2]], 1, "restored editor can VERIFY again")
                assert(D.contexts[seat].verify and not D.contexts[seat].verify.dirty, "new actual verification is current")
                local sequence = H.atc_send_buf_n
                press(H, seat, variant[4])
                assert(H.atc_send_buf_n ~= sequence, "restored draft can SEND after actual re-verification")
            end
        end
    end

    function cases.pagination_wrap()
        for seat = 0, 1 do
            local H, D = fresh(2, 2)
            local e = open(H, seat, "page_atc_logon")
            press(H, seat, "prev_page")
            equal(e.act_page, 2, "PREV from first wraps to last")
            press(H, seat, "next_page")
            equal(e.act_page, 1, "NEXT from last wraps to first")
            equal(D.contexts[1 - seat].env.act_page, 1, "wrap cannot move opposite CDU")
            e = open(H, seat, "page_dl_menu")
            press(H, seat, "prev_page")
            equal(e.act_page, 1, "one-page PREV stays one")
            press(H, seat, "next_page")
            equal(e.act_page, 1, "one-page NEXT stays one")
            for index = 1, 11 do uplink(H, "PAGE ROW " .. index, "N", index) end
            e = open(H, seat, "page_atc_log")
            e.act_page = 3
            for index = 1, 10 do assert(H.del_msg_log(1)) end
            press(H, seat, "next_page")
            equal(e.act_page, 1, "shrunken store clamps before navigation")
        end
    end

    -- HoppieBridge v2.2 loopCallback consumes identity before polling. A
    -- successful first poll, not merely a callsign write, makes comm ready.
    function cases.callsign_bootstrap()
        local function consume_identity(H, poll_ok)
            if H.HBDR_send_callsign ~= "" then
                H.HBDR_callsign, H.HBDR_send_callsign = H.HBDR_send_callsign, ""
            end
            if H.HBDR_callsign == "" or not poll_ok then H.HBDR_comm_ready = 0
            else H.HBDR_comm_ready = 1 end
        end
        for seat = 0, 1 do
            local H, D, _, writes = fresh(2, 2)
            H.atc_logon_state = 0
            H.HBDR_comm_ready, H.HBDR_callsign, H.HBDR_send_callsign = 0, "", ""
            H.hbdr_callsign_old = ""
            local e = open(H, seat, "page_atc_logon")
            local sequence, count = H.atc_send_buf_n, H.atc_msg_n
            press(H, seat, "6R")
            equal(H.atc_logon_state, 0, "cold SEND cannot create a session without comm readiness")
            equal(H.atc_send_buf_n, sequence, "cold refusal preserves sequence")
            equal(H.atc_msg_n, count, "cold refusal preserves store")
            equal(mailbox(H), "||", "cold refusal cannot publish a packet")
            tick(H)
            equal(H.HBDR_send_callsign, "TEST123", "cold bridge receives callsign before comm readiness")
            consume_identity(H, false)
            equal(H.HBDR_callsign, "TEST123", "bridge consumes identity without readiness")
            local before = #writes
            tick(H)
            for index = before + 1, #writes do
                assert(writes[index][1] ~= "HBDR_send_callsign", "acknowledged callsign is not rewritten")
            end
            equal(D.can_submit(1), false, "identity alone does not bypass failed/unfinished network poll")
            consume_identity(H, true)
            press(H, seat, "6R")
            equal(H.atc_logon_state, 1, "same native LOGON succeeds after real readiness")
            tick(H)
            equal(H.HBDR_poll_send_message_to, "EDYY", "LOGON keeps facility target")
            contains(H.HBDR_poll_send_message_packet, "/REQUEST LOGON", "original LOGON packet")
            equal(H.HBDR_send_callsign, "TEST123", "packet retains admitted flight ID")

            H, D = fresh(2, 2)
            H.HBDR_comm_ready, H.HBDR_callsign, H.HBDR_send_callsign = 0, "", ""
            H.atc_flt_num, H.flt_num_x = "--------", "FALL123"
            tick(H)
            equal(H.HBDR_send_callsign, "FALL123", "native flight-number fallback bootstraps bridge")
            consume_identity(H, true)
            H.atc_flt_num = "EXPLICIT7"
            tick(H)
            equal(H.HBDR_send_callsign, "EXPLICIT7", "explicit ATC flight ID wins fallback")
            consume_identity(H, true)
            -- A bridge reload clears both refs while the native old-value
            -- cache is unchanged. No artificial FMC flight-ID edit is needed.
            H.HBDR_comm_ready, H.HBDR_callsign, H.HBDR_send_callsign = 0, "", ""
            tick(H)
            equal(H.HBDR_send_callsign, "EXPLICIT7", "bridge reload recovers same cached flight ID")
            consume_identity(H, true)
            open(H, seat, "page_dl_misc")
            press(H, seat, "4R")
            press(H, seat, "1L", "DISPATCH")
            press(H, seat, "2L", "AFTER RELOAD")
            press(H, seat, "6R")
            press(H, seat, "6R")
            tick(H)
            equal(H.HBDR_poll_send_message_type, "telex", "AOC still uses telex, not CPDLC")
            equal(H.HBDR_poll_send_message_to, "DISPATCH", "AOC explicit recipient preserved")
            equal(H.HBDR_poll_send_message_packet, "AFTER RELOAD", "AOC original verified text")
            equal(H.HBDR_send_callsign, "EXPLICIT7", "AOC shares recovered identity")
        end
        for _, invalid in ipairs({"", "--------", "BAD ID", "BAD*ID", "BAD\nID"}) do
            local H = fresh(2, 2)
            H.atc_flt_num, H.flt_num_x = invalid, "--------"
            H.HBDR_comm_ready, H.HBDR_callsign, H.HBDR_send_callsign = 0, "", ""
            tick(H)
            equal(H.HBDR_send_callsign, "", "invalid/blank flight ID cannot bootstrap")
            equal(mailbox(H), "||", "invalid identity cannot publish packet")
        end
        for _, ref in ipairs({"HBDR_ready", "HBDR_send_callsign"}) do
            local H = fresh(2, 2, ref)
            H.HBDR_comm_ready, H.HBDR_callsign = 0, ""
            if ref == "HBDR_ready" then H.HBDR_send_callsign = "" end
            -- The shared owner must tolerate missing providers; the unmodified
            -- stock tick separately assumes its HBDR_ready dataref exists.
            H.cpdlc_dual.flush()
            equal(H[ref], nil, "missing bridge ref must not be manufactured")
        end
        local H, D = fresh(2, 2)
        H.HBDR_ready, H.HBDR_comm_ready, H.HBDR_callsign, H.HBDR_send_callsign = 0, 0, "", ""
        tick(H)
        equal(H.HBDR_send_callsign, "", "disabled bridge cannot be written")
        H.HBDR_ready = 1
        tick(H)
        equal(H.HBDR_send_callsign, "TEST123", "bridge enable bootstraps without flight-ID edit")
        consume_identity(H, true)
        H.HBDR_send_callsign = "FOREIGN123"
        tick(H)
        equal(H.HBDR_send_callsign, "TEST123", "idle pending foreign identity cannot relabel current flight")
        H.HBDR_send_callsign = ""
        H.HBDR_poll_send_message_to = "UNKNOWN"
        H.HBDR_callsign, H.HBDR_comm_ready = "", 0
        tick(H)
        equal(H.HBDR_send_callsign, "", "unknown partial mailbox identity cannot be adopted")
        equal(mailbox(H), "UNKNOWN||", "unknown partial mailbox untouched")
        clear_mailbox(H)
        tick(H)
        equal(H.HBDR_send_callsign, "TEST123", "identity publication resumes after unknown mailbox clears")
        equal(D.submit({{to = "EDYY", type = "cpdlc", packet = "/data2/1//N/TEST"}}), false,
            "bootstrap does not grant message readiness")
        consume_identity(H, true)
        assert(D.submit({{to = "EDYY", type = "cpdlc", packet = "/data2/1//N/TEST"}}))
        D.flush()
        H.atc_flt_num = "NEXT123"
        H.HBDR_send_callsign = "FOREIGN123"
        H.HBDR_poll_send_message_type = "" -- Demonstrably owned partial takeover.
        tick(H)
        equal(H.HBDR_send_callsign, "TEST123", "owned partial tuple keeps original identity")
        H.HBDR_poll_send_message_to = "FOREIGN" -- Published pointer is not ownership proof.
        H.HBDR_send_callsign = "FOREIGN123"
        tick(H)
        equal(H.HBDR_send_callsign, "FOREIGN123", "conflicting tuple identity remains untouched")
        H.HBDR_poll_send_message_to = ""
        tick(H)
        equal(H.HBDR_send_callsign, "FOREIGN123", "cleared contradiction cannot re-adopt unknown partial tuple")
        clear_mailbox(H)
        tick(H)
        equal(H.HBDR_send_callsign, "NEXT123", "idle takeover adopts current valid identity")
        assert(D.submit({{to = "EDYY", type = "cpdlc", packet = "/data2/2//N/NEXT"}}))
        D.flush()
        H.HBDR_ready = 0
        H.HBDR_poll_send_message_to, H.HBDR_send_callsign = "FOREIGN", "FOREIGN123"
        tick(H)
        equal(H.HBDR_send_callsign, "FOREIGN123", "disabled bridge cannot publish identity")
        H.HBDR_poll_send_message_to, H.HBDR_ready = "", 1
        tick(H)
        equal(H.HBDR_send_callsign, "FOREIGN123", "disabled contradiction is retired before re-enable")
        clear_mailbox(H)
        tick(H)
        equal(H.HBDR_send_callsign, "NEXT123", "full clear recovers after disabled contradiction")
    end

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

    -- Shared native work-frame boundaries, including partial opposite-seat pages.
    function cases.preview_frame_isolation()
        local suffixes = {"l", "s", "m", "c", "g", "x", "inv", "si", "lx", "gx"}
        local function scratch(H)
            local result = {}
            for row = 0, 6 do
                for _, suffix in ipairs(suffixes) do
                    local key = "line" .. row .. "_" .. suffix
                    if type(H[key]) == "string" then result[#result + 1] = key .. "=" .. H[key] end
                end
            end
            return table.concat(result, "\n")
        end
        for _, config in ipairs({{1, 1}, {1, 2}, {2, 1}, {2, 2}}) do
            for _, seat in ipairs({1, 0}) do
                local H, D, values = fresh(config[1], config[2])
                H.ident_str, H.engine_1k = "737-800", "26K"
                H.airac_navdata, H.airac_navdata_active = "TEST NAV DATA", "CURRENT"
                local other = 1 - seat
                if other == 0 then H.reset_fmc_pages() H.page_ident = 1
                else H.reset_fmc_pages_fo() H.page_ident2 = 1 end
                render(H, other)
                local expected = frame(values, other)
                local function unchanged(label)
                    render(H, other)
                    equal(frame(values, other), expected, label .. " preserves every opposite native IDENT layer")
                end
                open(H, seat, "page_atc_free_txt")
                press(H, seat, "1L", "ISOLATED FO/CPT TEXT")
                unchanged("key preview")
                press(H, seat, "next_page")
                unchanged("NEXT preview")
                press(H, seat, "prev_page")
                unchanged("PREV preview")
                local e = open(H, seat, "page_atc_request")
                e.atc_req_alt, e.atc_req_alt_due = "FL370", 2
                e.atc_req_spd, e.atc_req_spd_due = "250", 1
                e.atc_req_off, e.atc_req_off_id, e.atc_req_off_due = "R10", "FIX01", 1
                e.atc_req_rte_id = "FIX02"
                for kind = 0, 3 do D.contexts[seat].fn.add_req_msg(kind) end
                press(H, seat, "6R")
                equal(e.page_atc_req_ver, 1, "real request VERIFY transition")
                assert(D.contexts[seat].verify, "VERIFY snapshot retained")
                assert(D.contexts[seat].verify.maximum > 1, "real native request needs multiple VERIFY pages")
                unchanged("VERIFY snapshot")
                render(H, seat)
                contains(frame(values, seat), "REQUEST CLIMB TO FL370", "first captured VERIFY page is not blank")
                press(H, seat, "next_page")
                render(H, seat)
                contains(frame(values, seat), "FIX02", "next captured VERIFY page retains final route target")
                unchanged("multipage VERIFY publication")
                open(H, seat, "page_atc_free_txt")
                H.null_fmc_disp()
                for row = 0, 6 do
                    for _, suffix in ipairs(suffixes) do
                        local key = "line" .. row .. "_" .. suffix
                        if type(H[key]) == "string" then H[key] = "CALLER " .. key end
                    end
                end
                local before = scratch(H)
                local own, opposite = frame(values, seat), frame(values, other)
                D.navigation(seat, 1)
                equal(scratch(H), before, "preview restores every caller work-frame field")
                H.display_update = 0
                assert(D.render(seat))
                equal(scratch(H), before, "skipped publication restores caller work frame")
                equal(frame(values, seat), own, "skipped publication preserves own output")
                equal(frame(values, other), opposite, "skipped publication preserves opposite output")
                H.display_update = 1
                assert(D.render(seat))
                contains(frame(values, seat), "FREE TEXT", "successful original publisher uses intended frame")
                equal(scratch(H), before, "successful publication restores caller work frame")
                equal(frame(values, other), opposite, "successful publication preserves opposite output")
                local enabled = seat == 0 and "fmc_enable" or "fmc2_enable"
                H[enabled] = 0
                assert(D.render(seat))
                equal(scratch(H), before, "disabled-CDU publication restores caller work frame")
                equal(frame(values, other), opposite, "disabled-CDU publication preserves opposite output")
                local prefix = "B738DR_fmc" .. (seat + 1) .. "_Line"
                for key, value in pairs(values) do
                    if string.sub(key, 1, #prefix) == prefix then
                        assert(string.match(value, "^%s*$"), "disabled-CDU output must be blank: " .. key)
                    end
                end
                H[enabled] = 1
                assert(D.render(seat))
                own = frame(values, seat)
                local ctx = D.contexts[seat]
                local native, rendering = ctx.fn.render, ctx.rendering
                ctx.fn.render = function() H.line3_inv = "PARTIAL ERROR FRAME" error("expected preview failure") end
                local ok, err = pcall(D.navigation, seat, 1)
                assert(not ok and string.find(err, "expected preview failure", 1, true), "render error must propagate")
                equal(scratch(H), before, "render error restores caller work frame")
                equal(ctx.rendering, rendering, "render error restores rendering context")
                equal(frame(values, seat), own, "render error cannot publish own output")
                equal(frame(values, other), opposite, "render error cannot publish opposite output")
                ctx.fn.render = native
                local publisher = seat == 0 and "B738_fmc_display" or "B738_fmc_display2"
                local publish = H[publisher]
                H[publisher] = function() H.line4_si = "PUBLISH ERROR" error("expected publisher failure") end
                ok, err = pcall(D.render, seat)
                assert(not ok and string.find(err, "expected publisher failure", 1, true), "publisher error must propagate")
                equal(scratch(H), before, "publisher error restores caller work frame")
                equal(frame(values, other), opposite, "publisher error cannot publish opposite output")
                H[publisher] = publish
                e = open(H, seat, "page_atc_request")
                e.atc_req_spd = "250"
                ctx.fn.add_req_msg(1)
                local snapshotting = ctx.snapshotting
                ctx.fn.render = function()
                    if ctx.snapshotting then H.line2_lx = "SNAPSHOT ERROR" error("expected snapshot failure") end
                    return native()
                end
                ok, err = pcall(press, H, seat, "6R")
                assert(not ok and string.find(err, "expected snapshot failure", 1, true), "snapshot error must propagate")
                equal(scratch(H), before, "snapshot error restores caller work frame")
                equal(ctx.snapshotting, snapshotting, "snapshot error restores snapshot guard")
                equal(ctx.rendering, rendering, "snapshot error restores rendering guard")
                equal(frame(values, other), opposite, "snapshot error cannot publish opposite output")
                ctx.fn.render = native
                H.null_fmc_disp()
                unchanged("post-error native render")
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

    local function predep_request(seat, legacy, publish, flight, station, destination, mode, cmu, atis, stand, remark)
        local H, D, values = fresh(mode or 2, cmu or 2)
        H.B738DR_b737_variant = 0
        station = station or "EDDN"
        if flight then
            H.atc_flt_num, H.flt_num_x, H.cpdlc_flt_num = flight, flight, flight
            H.HBDR_callsign, H.hbdr_callsign_old = flight, flight
            H.des_icao = destination or "LOWS"
        end
        H.atc_logon, H.atc_logon_state = "********", 0
        H.ref_icao, H.ref_icao2, H.atc_facility, H.cpdlc_facility = station, station, station, station
        local e = open(H, seat, legacy and "page_dl_atc_req_dep" or "page_dl_req_dep_clx")
        e.atc_req_dep_id, e.atc_req_dep_stand, e.dep_clx_delivery = atis or "A", stand or "A1", 0
        if remark then e.atc_req_dep_txt1 = remark end
        press(H, seat, legacy and "6R" or "5R")
        equal(H.atc_msg_status[1], 9, "native departure request")
        equal(#D.queue, 1, "one departure envelope")
        if publish then
            tick(H, 2.1)
            equal(H.HBDR_poll_send_message_to, station, "departure target")
            equal(H.HBDR_poll_send_message_type, "telex", "departure transport")
            contains(H.HBDR_poll_send_message_packet, "REQUEST PREDEP CLEARANCE " .. (flight or "TEST123"), "departure text")
            clear_mailbox(H)
        end
        return H, D, values
    end

    function cases.predep_egll()
        -- 30 Dec: separate polls, no MRN and no CPDLC logon.
        local notice = "ok {EGLL cpdlc {/data2/10270//NE/DEPART MESSAGE REQUEST RECEIVED 1212Z 301226 REQUEST BEING PROCESSED}}"
        local clearance = "ok {EGLL cpdlc {/data2/10273//R/@EIGXN@ CLRD TO @LOWW@ OFF @27L@ VIA @DET2G@ INIT CLB @6000FT@ SQUAWK @2675@ NEXT FREQ @118.505@}}"
        for seat = 0, 1 do
            local H, D, values = predep_request(seat, false, true, "EIGXN", "EGLL", "LOWW", 2, 2, "B", "231", "JUST FOR TESTING")
            equal(H.atc_msg_txt[1], "REQUEST PREDEP CLEARANCE EIGXN B738 TO LOWW AT EGLL STAND 231 ATIS B JUST FOR TESTING", "EGLL request")
            for _, poll in ipairs({notice, clearance}) do
                H.HBDR_poll_message_from, H.HBDR_poll_message_type = "EGLL", "cpdlc"
                H.HBDR_poll_message_packet, H.HBDR_poll_queue_clear = assert(poll:match("{EGLL cpdlc {(.-)}}")), 0
                tick(H, 0.1)
                H.HBDR_poll_message_packet, H.HBDR_poll_message_from, H.HBDR_poll_message_type = "", "", ""
                if poll == notice then
                    equal(H.atc_msg_status[2], 9, "EGLL processing leaves request SENT")
                    equal(D.response_class(1), 0, "EGLL processing is informational")
                end
            end
            equal(H.atc_msg_status[3], 11, "EGLL request closed")
            equal(H.atc_msg_cpdlc_up[1], 10273, "EGLL clearance")
            equal(D.response_class(1), 3, "EGLL R")
            for _, cdu in ipairs({seat, 1-seat}) do
                local e = open(H, cdu, "page_atc_log")
                press(H, cdu, "1R")
                render(H, cdu)
                equal(e.max_page, 1, "EGLL fits in four lines")
                equal(e.act_page, 1, "EGLL single page")
                local display = frame(values, cdu)
                contains(display, "SEND>", "EGLL response prompt")
                contains(display, "ROGER", "EGLL response label")
                assert(not display:find("REJECT") and not display:find("WILCO") and not display:find("ACCEPT"), "EGLL wrong prompt")
            end
            tick(H, 101)
            local sequence = H.atc_send_buf_n
            press(H, 1-seat, "5R")
            assert(D.response, "EGLL response admitted")
            tick(H, 2.1)
            equal(H.HBDR_poll_send_message_to, "EGLL", "EGLL origin")
            equal(H.HBDR_poll_send_message_type, "cpdlc", "EGLL response transport")
            equal(H.HBDR_poll_send_message_packet, "/data2/" .. sequence .. "/10273/N/ROGER", "EGLL response")
            equal(H.atc_logon_state, 0, "EGLL no logon")
            equal(H.atc_msg_status[1], 4, "EGLL accepted")
            clear_mailbox(H)
            press(H, seat, "5R")
            equal(#D.queue, 0, "EGLL no duplicate")
            local e = open(H, seat, "page_dl_req_dep_clx")
            e.atc_req_dep_id, e.atc_req_dep_stand, e.dep_clx_delivery = "B", "231", 0
            press(H, seat, "5R")
            tick(H, 2.1)
            clear_mailbox(H)
            local packet = clearance:match("{EGLL cpdlc {(.-)}}")
            H.parse_cpdlc(packet:gsub(" CLRD", "  CLRD"), "EGLL", 0)
            equal(H.atc_msg_status[2], 9, "EGLL replay cannot close successor")
            assert(not D.reply_authority(1))
            H.parse_cpdlc("/data2/10273//WU/CLD EGLL PDC CLEARED", "EGLL", 0)
            equal(H.atc_msg_status[3], 9, "EGLL cross-format replay")
            assert(not D.reply_authority(1))
            D.reset_shared("EGLL test reset")
            e = open(H, seat, "page_dl_req_dep_clx")
            e.atc_req_dep_id, e.atc_req_dep_stand, e.dep_clx_delivery = "B", "231", 0
            press(H, seat, "5R")
            tick(H, 2.1)
            clear_mailbox(H)
            H.parse_cpdlc(packet:gsub(" CLRD", "  CLRD"), "EGLL", 0)
            equal(H.atc_msg_status[2], 9, "EGLL replay after reset")
            H.parse_cpdlc("/data2/10273//WU/CLD EGLL PDC CLEARED", "EGLL", 0)
            equal(H.atc_msg_status[3], 9, "EGLL cross-format replay after reset")
            H.parse_cpdlc(packet:gsub("@", ""), "EGLL", 0)
            equal(H.atc_msg_status[4], 9, "EGLL display-equivalent replay after reset")
            assert(not D.reply_authority(1))
            H.parse_cpdlc(packet:gsub("118%.505", "118.510"), "EGLL", 0)
            assert(D.reply_authority(1), "EGLL different clearance after reset")
            equal(H.atc_msg_status[5], 11, "EGLL different clearance bound")
            H, D = predep_request(seat, false, true, "EIGXN", "EGLL", "LOWW")
            H.parse_cpdlc("/data2/10273//WU/CLD EGLL PDC CLEARED", "EGLL", 0)
            e = open(H, 1-seat, "page_dl_req_dep_clx")
            e.atc_req_dep_id, e.atc_req_dep_stand, e.dep_clx_delivery = "B", "231", 0
            press(H, 1-seat, "5R")
            tick(H, 2.1)
            clear_mailbox(H)
            H.parse_cpdlc(packet, "EGLL", 0)
            equal(H.atc_msg_status[2], 9, "EGLL live MIN cannot bind twice")
            assert(not D.reply_authority(1) and D.reply_authority(3), "EGLL live MIN collision")
            for _, reason in ipairs({"flight", "destination", "sender", "mrn", "truncated", "joined", "missing", "ambiguous"}) do
                local a, d = predep_request(seat, false, true, "EIGXN", "EGLL", reason == "destination" and "EDDF" or "LOWW")
                local wire = packet
                if reason == "flight" then wire = wire:gsub("EIGXN", "TST99") end
                if reason == "mrn" then wire = wire:gsub("//", "/" .. a.atc_msg_cpdlc_dn[1] .. "/") end
                if reason == "truncated" then wire = wire:match("^(.-) TO ") end
                if reason == "joined" then wire = wire:gsub("CLRD TO", "CLRD@TO") end
                if reason == "missing" then wire = wire:gsub("/R/", "//") end
                if reason == "ambiguous" then
                    local other = open(a, 1-seat, "page_dl_req_dep_clx")
                    other.atc_req_dep_id, other.atc_req_dep_stand, other.dep_clx_delivery = "B", "231", 0
                    press(a, 1-seat, "5R")
                    tick(a, 2.1)
                    clear_mailbox(a)
                end
                a.parse_cpdlc(wire, reason == "sender" and "EDDF" or "EGLL", 0)
                equal(d.response_class(1), 0, "EGLL read-only " .. reason)
                assert(not d.reply_authority(1))
                for i = 2, a.atc_msg_n do equal(a.atc_msg_status[i], 9, "EGLL request retained: " .. reason) end
                if reason == "flight" then
                    a.parse_cpdlc(packet, "EGLL", 0)
                    assert(d.reply_authority(1), "EGLL corrected flight")
                    equal(a.atc_msg_status[3], 11, "EGLL corrected clearance bound")
                elseif reason == "truncated" then
                    a.atc_logon, a.atc_logon_state = "EGLL", 5
                    a.parse_cpdlc("/data2/10274/" .. a.atc_msg_cpdlc_dn[2] .. "/R/EIGXN CLRD", "EGLL", 0)
                    equal(d.response_class(1), 0, "EGLL truncated active session")
                    assert(not d.reply_authority(1))
                    equal(a.atc_msg_status[3], 9, "EGLL truncated MRN cannot close request")
                end
            end
        end
    end

    function cases.predep_eddk()
        -- HoppieBridge delivers the two frames of the 29 Dec poll separately.
        local poll = "ok {EDDK cpdlc {/data2/1//NE/FSM 1223 261229 EDDK RYR2277@RYR2277@ RCD RECEIVED @REQUEST BEING PROCESSED @STANDBY}} {EDDK cpdlc {/data2/2//WU/CLD 1223 261229 EDDK PDC 001 RYR2277CLRD TO @EBBR@ OFF @24@ VIA @NVO2D@ SQUAWK @2675@ NEXT FREQ @124.980@ ATIS @D@ REPORT TOBT AT VATS.IM|VDGS REPORT READY ON @124.980@ ACC TSAT}}"
        local function receive(seat, mode)
            local H, D, values = predep_request(seat, false, true, "RYR2277", "EDDK", "EBBR", mode, 2, "D", "B12")
            equal(H.atc_msg_txt[1], "REQUEST PREDEP CLEARANCE RYR2277 B738 TO EBBR AT EDDK STAND B12 ATIS D", "EDDK request")
            for packet in poll:gmatch("{EDDK cpdlc {(.-)}}") do
                H.HBDR_poll_message_from, H.HBDR_poll_message_type = "EDDK", "cpdlc"
                H.HBDR_poll_message_packet, H.HBDR_poll_queue_clear = packet, 0
                tick(H, 0.1)
                H.HBDR_poll_message_packet, H.HBDR_poll_message_from, H.HBDR_poll_message_type = "", "", ""
            end
            equal(H.atc_msg_cpdlc_up[1], 2, "EDDK CLD")
            for _, cdu in ipairs({seat, 1-seat}) do
                local e = open(H, cdu, "page_atc_log")
                press(H, cdu, "1R")
                equal(e.page_atc_uplink, 1, "EDDK ATC LOG selection")
                render(H, cdu)
                press(H, cdu, "next_page")
                render(H, cdu)
                equal(e.act_page, 2, "EDDK final page")
                contains(frame(values, cdu), "SEND>", "EDDK response prompt")
            end
            return H, D, values
        end
        for seat = 0, 1 do
            for _, mode in ipairs({1, 2}) do
                local H, D, values = receive(seat, mode)
                local other = 1 - seat
                tick(H, 101)
                equal(H.atc_msg_status[1], 2, "EDDK still OPEN")
                equal(H.atc_msg_timer[1], 0, "native counter elapsed")
                render(H, other)
                contains(frame(values, other), "SEND>", "EDDK still offered after 100 s")
                local sequence = H.atc_send_buf_n
                press(H, other, "5R")
                assert(D.response, "EDDK must remain answerable while OPEN")
                tick(H, 2.1)
                equal(H.HBDR_poll_send_message_to, "EDDK", "EDDK origin")
                equal(H.HBDR_poll_send_message_packet, "/data2/" .. sequence .. "/2/N/WILCO", "EDDK response")
                equal(H.atc_logon_state, 0, "no logon")
                equal(H.atc_msg_status[1], 4, "EDDK accepted")
                clear_mailbox(H)
                press(H, seat, "5R")
                equal(#D.queue, 0, "no duplicate")
            end

            local H, D, values = receive(seat, 1)
            tick(H, 99)
            assert(H.send_telex("OTHER", "OPS"))
            tick(H, 0.1)
            press(H, seat, "4L")
            tick(H, 2)
            equal(H.HBDR_poll_send_message_packet, "OTHER", "busy bridge preserves tuple")
            assert(D.response and not D.response.envelope.published, "queued across timer boundary")
            clear_mailbox(H)
            tick(H, 2.1)
            contains(H.HBDR_poll_send_message_packet, "/2/N/STANDBY", "EDDK standby")
            equal(H.atc_msg_status[1], 3, "standby retained")
            clear_mailbox(H)
            tick(H, 101)
            render(H, 1-seat)
            assert(not frame(values, 1-seat):find("<SEND", 1, true), "no repeated standby prompt")
            press(H, 1-seat, "5R")
            tick(H, 2.1)
            contains(H.HBDR_poll_send_message_packet, "/2/N/WILCO", "final response after standby")

            H, D = receive(seat, 1)
            tick(H, 101)
            press(H, seat, "5R")
            H.HBDR_poll_message_from, H.HBDR_poll_message_type, H.HBDR_poll_queue_clear = "EDDK", "cpdlc", 0
            H.HBDR_poll_message_packet = "/data2/4/2/NE/FSM 1233 261229 EDDK RYR2277@RYR2277@ ACK NOT RECEIVED @CLEARANCE CANCELLED @REVERT TO VOICE PROCEDURES"
            tick(H)
            equal(H.atc_msg_status[2], 6, "EDDK cancelled")
            equal(mailbox(H), "||", "no queued WILCO after cancellation")
            assert(not D.response and #D.queue == 0, "cancelled owner retired")

            H, D, values = receive(seat, 1)
            H.atc_logon, H.atc_logon_state = "EDDK", 5
            tick(H)
            equal(H.atc_msg_status[1], 6, "old PREDEP not inherited by session")
            assert(not D.reply_authority(1), "no revived clearance")
            open(H, seat, "page_atc_uplink", 1)
            render(H, seat)
            press(H, seat, "next_page")
            render(H, seat)
            assert(not frame(values, seat):find("SEND>", 1, true), "no stale send prompt")
            press(H, seat, "5R")
            equal(#D.queue, 0, "retired clearance cannot send")

            H, D, values = receive(seat, 1)
            H.B738DR_com3_data = 0
            render(H, seat)
            assert(not frame(values, seat):find("SEND>", 1, true), "no ATN send without COM3 data")
            press(H, seat, "5R")
            assert(not D.response and #D.queue == 0, "no ATN reply without COM3 data")
            open(H, 1-seat, "page_dl_cpdlc_message", 1)
            render(H, 1-seat)
            press(H, 1-seat, "next_page")
            render(H, 1-seat)
            assert(not frame(values, 1-seat):find("WILCO>", 1, true), "no legacy ATN offer without COM3 data")
            open(H, seat, "page_dl_cpdlc_unable", 1)
            render(H, seat)
            assert(not frame(values, seat):find("SEND=", 1, true), "no UNABLE offer without COM3 data")
            H.B738DR_com3_data = 1
            open(H, seat, "page_atc_uplink", 1)
            render(H, seat)
            press(H, seat, "next_page")
            render(H, seat)
            contains(frame(values, seat), "SEND>", "ATN offer restored")
            press(H, seat, "5R")
            assert(D.response, "reply queued before store replacement")
            H.atc_msg_txt = {unpack(H.atc_msg_txt)}
            tick(H)
            equal(H.atc_msg_status[1], 6, "copied clearance retired")
            equal(H.atc_msg_status[3], 11, "completed request untouched")
            equal(mailbox(H), "||", "no stale send on store replacement")
            H.atc_logon, H.atc_logon_state = "EDDK", 5
            tick(H)
            assert(not D.reply_authority(1), "no copied reply right after logon")

            for _, published in ipairs({false, true}) do
                H, D, values = receive(seat, 1)
                press(H, seat, "5R")
                if published then
                    tick(H, 0.1)
                    contains(H.HBDR_poll_send_message_packet, "/2/N/WILCO", "handoff before COM3 loss")
                    clear_mailbox(H)
                end
                H.B738DR_com3_data = 0
                tick(H, 2.1)
                equal(mailbox(H), "||", "no traffic with COM3 down")
                equal(H.atc_msg_status[1], published and 4 or 2, "handoff determines finality")
                H.B738DR_com3_data = 1
                render(H, 1-seat)
                press(H, 1-seat, "5R")
                equal(#D.queue, published and 0 or 1, "only unpublished response can be retried")
            end
        end
    end

    function cases.predep_without_logon()
        local corpus = {}
        do
            local H, D = fresh(2, 2)
            H.atc_logon_state, H.atc_logon = 0, "********"
            local count = 0
            for line in spec.predep_formats:gmatch("[^\r\n]+") do
                if line:sub(1, 1) ~= "#" then
                    local id, kind, origin, flight, destination, body = line:match(
                        "^([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]+)\t(.+)$")
                    assert(body, "bad PREDEP corpus row: " .. line)
                    count = count + 1
                    corpus[count] = {id, kind, origin, flight, destination, body}
                    local actual, airport, callsign, target = D.predep_header(body, "EDDF", "WU")
                    equal(actual or "ordinary", kind, id)
                    if kind == "clearance" then
                        equal(airport or "-", origin, id .. " origin")
                        equal(callsign or "-", flight, id .. " flight")
                        equal(target or "-", destination, id .. " destination")
                    elseif kind == "notice" then
                        H.parse_cpdlc("/data2/" .. count .. "//WU/" .. body, "EDDF", 0)
                        equal(D.response_class(1), 0, id .. " response")
                        equal(H.atc_msg_timer[1], 0, id .. " timer")
                    end
                end
            end
            equal(count, 90, "PREDEP corpus size")
            for _, header in ipairs({"PDC", "CLD", "EDDN PDC", "CLD EDDN PDC", "CLD 1017 261226 EDDN PDC"}) do
                for _, tail in ipairs({"CLEARANCE", "STATUS", "STATUS: ACCEPTED", "CLEARANCE STATUS CLEARED",
                    "CLEARANCE IS", "CLEARANCE IS PENDING", "WAIT", "WAIT FOR CLEARANCE", "CLEARANCE NOT AVAILABLE",
                    "CLEARANCE IS PROCESSING", "CLEARANCE AWAITING APPROVAL", "CLEARANCE IS ACCEPTED",
                    "REQUEST DENIED", "STANDBY", "ERROR", "CANCELLED", "EXPIRED", "IN PROGRESS", "ON HOLD",
                    "CLEARANCE WILL FOLLOW", "CLEARANCE TO FOLLOW", "CLEARANCE HAS NOT BEEN ISSUED",
                    "ROUT", "VECT", "CLRD", "UNKNOWN TEXT", "REVISED", "REVISED CLEARANCE WILL FOLLOW",
                    "ROUT WILL FOLLOW", "VECT NOT AVAILABLE", "CLRD PENDING", "VECT TO"}) do
                    equal(D.predep_header(header .. " " .. tail, "EDDN"), "notice", header .. " " .. tail)
                end
                for _, tail in ipairs({"CLEARED", "CLRD AS FILED", "ROUT AS FILED", "VECT TO ABCDE",
                    "CLEARANCE IS CLEARED AS FILED RWY 25R NOT AVAILABLE"}) do
                    equal(D.predep_header(header .. " " .. tail, "EDDN"), "clearance", header .. " " .. tail)
                end
            end
        end
        do
            local H, D = fresh(2, 2)
            H.parse_cpdlc("/data2/98//WU/CLD 0954 261227 EDYY PDC 001 RYR2277CLRD TO LOWS OFF 28 VIA BOLSI1G SQUAWK 6654", "EDYY", 0)
            equal(D.response_class(1), 0, "foreign flight not a session reply")
        end
        for seat = 0, 1 do
            local H, D = fresh(2, 2)
            assert(D.contexts[seat].fn.cpdlc_patch_send("REQUEST FL370", 1))
            local id, down = D.message_id(1), H.atc_msg_cpdlc_dn[1]
            tick(H, 2.1)
            H.parse_cpdlc("/data2/79/" .. down .. "/WU/CLD EDYY PDC CLEARED", "EDYY", 0)
            equal(H.atc_msg_status[D.message_index(id)], 2, "active session cannot close an altitude request")
            equal(D.response_class(1), 0, "active session cannot authorize a conflicting MRN")
            uplink(H, "CLD EDDF PDC TEST CLEARANCE", "")
            equal(D.response_class(1), 0, "I06 does not bypass the station check")
            H.atc_logon_state, H.atc_logon = 0, "********"
            H.parse_cpdlc("/data2/80/" .. down .. "/WU/CLD EDYY PDC CLEARED", "EDYY", 0)
            equal(H.atc_msg_status[D.message_index(id)], 2, "PREDEP cannot close an altitude request")
            equal(D.response_class(1), 0, "no session, no reply")
            H.atc_logon_state, H.atc_logon = 5, "EDYY"
            assert(not D.reply_authority(1), "a later session cannot authorize this row")
            uplink(H, "CONTACT ATC ABOUT PDC CLEARED", "")
            equal(D.response_class(1), 0, "an incidental PDC reference cannot infer WILCO")
            uplink(H, "CLD$1020$261227$EDYY$PDC$001@TST123CLRD TO EGLL OFF 25C VIA MARUN2G SQUAWK 1200", "")
            equal(D.response_class(1), 0, "no standalone PREDEP owner")
            uplink(H, "CLD$1020$261227$EDYY$PDC$CLEARED", "")
            equal(D.response_class(1), D.legacy_effective_rsp and 2 or 0, "formatted I06 clearance")
        end
        local request = predep_request
        for seat = 0, 1 do
            for _, delay in ipairs({30, 600, 0}) do
                local H, D = request(seat, false, true, "RYR2277", "EDDN", "LOWS")
                local other = 1 - seat
                local prefix = "FSM 1004 261227 EDDN RYR2277@RYR2277@ "
                local cancellation = "ACK NOT RECEIVED @CLEARANCE CANCELLED @REVERT TO VOICE PROCEDURES"
                H.parse_cpdlc("/data2/1//NE/" .. prefix .. "RCD RECEIVED @REQUEST BEING PROCESSED @STANDBY", "EDDN", 0)
                H.parse_cpdlc("/data2/2//WU/CLD 0954 261227 EDDN PDC 001 RYR2277CLRD TO @LOWS@ OFF @28@ VIA @BOLSI1G@ SQUAWK @6654@", "EDDN", 0)
                local cld = D.message_id(1)
                local e = open(H, other, "page_atc_uplink", 1)
                render(H, other)
                for page = 2, e.max_page do press(H, other, "next_page") render(H, other) end
                for n, packet in ipairs({"//NE/" .. prefix .. cancellation, "/9/NE/" .. prefix .. cancellation,
                    "/2/NE/" .. prefix .. "ACK NOT RECEIVED", "/2/NE/" .. prefix .. "RCD RECEIVED",
                    "/2/NE/FSM 1004 261227 EDDN OTHER " .. cancellation, "/2/NE/" .. prefix .. cancellation}) do
                    H.parse_cpdlc("/data2/" .. (10 + n) .. packet, n == 6 and "EDDF" or "EDDN", 0)
                    assert(D.reply_authority(D.message_index(cld)), "non-matching FSM cannot withdraw CLD")
                end
                if delay == 0 then
                    press(H, other, "5R")
                    assert(D.response and not D.response.envelope.published, "queued WILCO")
                else tick(H, delay) end
                H.HBDR_poll_message_from, H.HBDR_poll_message_type = "EDDN", "cpdlc"
                H.HBDR_poll_message_packet, H.HBDR_poll_queue_clear = "/data2/3/2/NE/" .. prefix .. cancellation, 0
                tick(H)
                local index = D.message_index(cld)
                equal(H.HBDR_poll_queue_clear, 1, "FSM poll drained")
                equal(H.atc_msg_status[index], 6, "withdrawn CLD")
                equal(H.atc_msg_timer[index], 0, "withdrawn timer")
                equal(D.response_class(1), 0, "FSM readable only")
                equal(H.atc_msg_status[H.atc_msg_n], 11, "PREDEP remains answered")
                assert(not D.reply_authority(index) and not D.response and #D.queue == 0, "withdrawn reply")
                for cdu = 0, 1 do
                    open(H, cdu, "page_atc_uplink", index)
                    render(H, cdu)
                    press(H, cdu, "5R")
                end
                tick(H, 2.1)
                equal(H.HBDR_poll_send_message_packet, "", "no WILCO after cancellation")
                H.atc_logon_state, H.atc_logon = 5, "EDDN"
                assert(not D.reply_authority(index), "logon cannot restore cancelled authority")
            end
            for _, published in ipairs({false, true}) do
                local H, D = request(seat, false, true, "RYR2277", "EDDN", "LOWS")
                H.parse_cpdlc("/data2/2//WU/PDC CLEARED", "EDDN", 0)
                local first = D.message_id(1)
                if published then
                    open(H, 1 - seat, "page_atc_uplink", 1)
                    render(H, 1 - seat)
                    press(H, 1 - seat, "5R")
                    tick(H)
                    assert(D.response and D.response.envelope.published, "published WILCO")
                else
                    local e = open(H, seat, "page_dl_req_dep_clx")
                    e.atc_req_dep_id, e.atc_req_dep_stand, e.dep_clx_delivery = "A", "A1", 0
                    press(H, seat, "5R")
                    tick(H, 2.1)
                    clear_mailbox(H)
                    H.parse_cpdlc("/data2/2//WU/PDC CLEARED AS FILED", "EDDN", 0)
                    assert(D.reply_authority(1) and D.reply_authority(D.message_index(first)), "two open MINs")
                end
                H.parse_cpdlc("/data2/3/2/NE/FSM 1004 261227 EDDN RYR2277 PDC CANCELLED", "EDDN", 0)
                local index = D.message_index(first)
                equal(H.atc_msg_status[index], published and 4 or 6, "short PDC status")
                if published then
                    contains(H.HBDR_poll_send_message_packet, "/2/N/WILCO", "published packet retained")
                    contains(H.atc_msg_txt[index], "WILCO", "published response retained")
                else equal(H.atc_msg_status[2], 6, "colliding MIN blocked") end
                assert(not D.reply_authority(index) and not D.response, "short PDC not replyable")
            end
            local idle, idle_dual = request(seat, false, true)
            local pending = idle_dual.message_id(1)
            for number, item in ipairs(corpus) do
                local id, kind, origin, flight, destination, body = unpack(item)
                local grant = kind == "clearance"
                local station = origin == "-" and "EDDN" or origin
                local H, D = idle, idle_dual
                if grant then
                    H, D = request(seat, false, true, flight ~= "-" and flight or nil,
                        station, destination ~= "-" and destination or nil)
                end
                local owner = grant and D.message_id(1) or pending
                local reference = kind == "notice" and H.atc_msg_cpdlc_dn[D.message_index(owner)] or ""
                H.parse_cpdlc("/data2/" .. number .. "/" .. reference .. "/WU/" .. body, station, 0)
                local label = id .. " CDU " .. seat
                equal(H.atc_msg_status[D.message_index(owner)], grant and 11 or 9, label .. " request")
                if kind ~= "ordinary" then
                    equal(D.response_class(1), grant and 2 or 0, label .. " response class")
                    local other = 1 - seat
                    local e = open(H, other, "page_atc_uplink", 1)
                    render(H, other)
                    for page = 2, e.max_page do
                        press(H, other, "next_page")
                        render(H, other)
                    end
                    press(H, other, "5R")
                    if grant then
                        assert(D.response, label .. " response admitted")
                        tick(H, 2.1)
                        equal(H.HBDR_poll_send_message_to, station, label .. " reply station")
                        contains(H.HBDR_poll_send_message_packet, "/" .. number .. "/N/WILCO", label)
                    else
                        assert(not D.response and #D.queue == 0, label .. " no reply")
                    end
                end
            end
            for _, legacy in ipairs({false, true}) do
                for _, item in ipairs({
                    {"WU", "FSM 1015 261226 EDDN RCD RECEIVED REQUEST BEING PROCESSED"},
                    {"Y", "FSM 1027 261226 EDDN PDC EXPIRED"},
                    {"WU", "PDC REQUEST REJECTED"}, {"Y", "CLD EDDN PDC UNABLE"},
                    {"Y", "EDDN PDC REQUEST DENIED"}, {"WU", "PDC NOT AVAILABLE"},
                    {"N", "PDC REQUEST REJECTED"}, {"", "CLD EDDN PDC NOT AVAILABLE"},
                    {"Y", "CLD 1017 261226 EDDN"}, {"WU", "EDDN PDC"},
                    {"WU", "CLD EDDN PDC"}, {"Y", "CLD 1017 261226"},
                    {"WU", "CLD EDDN PDC CLEARANCE"}, {"Y", "EDDN PDC STATUS"},
                    {"WU", "CLD EDDN PDC CLEARANCE IS PENDING"}, {"Y", "PDC STATUS: ACCEPTED"},
                    {"WU", "CLD EDDN PDC CLEARANCE WILL FOLLOW"}, {"Y", "PDC CLEARANCE TO FOLLOW"},
                    {"WU", "PDC REVISED CLEARANCE WILL FOLLOW"},
                    {"WU", "PDC ROUT WILL FOLLOW"}, {"Y", "PDC VECT NOT AVAILABLE"},
                    {"WU", "PDC WAIT FOR CLEARANCE"}, {"", "CLD WAIT"}, {"WU", "CLD TEST CLEARANCE"},
                    {"WU", "PDC PREDEP CLEARANCE IS"}, {"", "CLD 1017 261226 EDDN PDC DEPARTURE CLEARANCE"},
                    {"WU", "PDC CLEARANCE NOT AVAILABLE"}, {"Y", "EDDN PDC CLEARANCE DENIED"},
                    {"WU", "CLD 1017 261226 EDDN PDC REQUEST REJECTED"},
                    {"WU", "PDC REQUEST REJECTED."}, {"Y", "PDC CLEARANCE UNAVAILABLE"},
                    {"WU", "PDC CLEARANCE STANDBY"}, {"", "CLD EDDN PDC CLEARANCE STANDBY"},
                    {"WU", "PDC CLEARANCE IS NOT AVAILABLE"}, {"", "CLD EDDN PDC CLEARANCE IS DENIED"},
                }) do
                    local H, D = request(seat, legacy, true)
                    local other = 1 - seat
                    local label = item[1] .. "/" .. item[2]
                    local reference = item[2]:sub(1, 3) == "FSM" and H.atc_msg_cpdlc_dn[1] or ""
                    H.parse_cpdlc("/data2/80/" .. reference .. "/" .. label, "EDDN", 0)
                    equal(H.atc_msg_txt[1], item[2], "notice retained: " .. label)
                    equal(H.atc_msg_status[2], 9, "notice does not close PREDEP: " .. label)
                    equal(D.response_class(1), 0, "no response class: " .. label)
                    equal(H.atc_msg_timer[1], 0, "no response timer: " .. label)
                    assert(not D.reply_authority(1), "no notice authority: " .. label)
                    open(H, other, "page_atc_uplink", 1)
                    render(H, other)
                    press(H, other, "5R")
                    assert(not D.response and #D.queue == 0, "no notice reply: " .. label)
                    H.parse_cpdlc("/data2/81//WU/CLD EDDN PDC CLEARED", "EDDN", 0)
                    equal(H.atc_msg_status[3], 11, "later clearance closes PREDEP: " .. label)
                    assert(D.reply_authority(1), "later clearance eligible: " .. label)
                end
                for _, body in ipairs({"PDC VECT TO ABCDE", "PDC CLRD AS FILED", "PDC ROUT AS FILED",
                    "CLD EDDN PDC CLEARANCE IS CLEARED AS FILED",
                    "CLD EDDN PDC CLEARED AS FILED RWY 25R NOT AVAILABLE"}) do
                    local H, D = request(seat, legacy, true)
                    H.parse_cpdlc("/data2/80//WU/" .. body, "EDDN", 0)
                    equal(H.atc_msg_status[2], 11, "clearance payload is not an ICAO: " .. body)
                    assert(D.reply_authority(1), "clearance authority: " .. body)
                end
                do
                    local H, D = request(seat, legacy, true)
                    H.parse_cpdlc("/data2/80//WU/CLD EDDF PDC CLEARED", "EDDN", 0)
                    H.atc_logon_state, H.atc_logon = 5, "EDDN"
                    open(H, 1 - seat, "page_atc_uplink", 1)
                    render(H, 1 - seat)
                    press(H, 1 - seat, "5R")
                    assert(not D.response and #D.queue == 0, "later logon cannot revive mismatched clearance")
                    equal(H.atc_msg_status[2], 9, "later logon does not close PREDEP")
                    H.parse_cpdlc("/data2/81//WU/CLD EDDN PDC CLEARED", "EDDN", 0)
                    equal(D.reply_authority(1), "session", "new session traffic still eligible")
                end
                local prefix = "CLD 0954 261227 EDDN PDC 001 "
                local fields = " OFF 28 VIA BOLSI1G SQUAWK 6654"
                for _, tail in ipairs({"RYR2278CLRD TO LOWS" .. fields, "RYR2277CLRD TO EDDF" .. fields, "RYR2277CLRD TO",
                    "RYR2277CLRD TO WAITING", "RYR2277CLRD PENDING", "RYR2277 STATUS CLRD TO LOWS"}) do
                    local H, D = request(seat, legacy, true, "RYR2277")
                    H.parse_cpdlc("/data2/80//WU/" .. prefix .. tail, "EDDN", 0)
                    equal(H.atc_msg_status[2], 9, "unmatched request stays SENT: " .. tail)
                    assert(not D.reply_authority(1), "no reply: " .. tail)
                    equal(D.response_class(1), 0, "read only: " .. tail)
                end
                for _, body in ipairs({"CLD EDDN PDC CLEARED",
                    prefix .. "RYR2277CLRD TO LOWS OFF 28 VIA BOLSI1G SQUAWK 6654 ADT MDI NEXT FREQUENCY 118.305 ATIS D REQ STARTUP ACC EOBT OR CTOT ON 118.305",
                    prefix .. "RYR2277 CLRD TO LOWS" .. fields}) do
                for _, attr in ipairs({"Y", "WU"}) do
                    local H, D = request(seat, legacy, true, body:find("RYR2277") and "RYR2277")
                    local other = 1 - seat
                    local min = attr == "Y" and 77 or 0
                    H.parse_cpdlc("/data2/" .. min .. "//" .. attr .. "/" .. body, "EDDN", 0)
                    equal(H.atc_msg_status[2], 11, "matching request closed")
                    local e = open(H, other, "page_atc_uplink", 1)
                    render(H, other)
                    equal(H.atc_msg_status[1], 2, "clearance open")
                    if body:find("NEXT FREQUENCY", 1, true) then
                        equal(e.max_page, 2, "long CLD has a response page")
                        press(H, other, "next_page")
                        render(H, other)
                        equal(e.act_page, 2, "response page reached")
                    else
                        equal(e.max_page, 1, "short clearance fits on one page")
                    end
                    local sequence = H.atc_send_buf_n
                    press(H, other, "5R")
                    assert(D.response, "standalone PREDEP response admitted: " .. attr .. " " .. body)
                    tick(H, 2.1)
                    equal(H.HBDR_poll_send_message_to, "EDDN", "reply to actual origin")
                    equal(H.HBDR_poll_send_message_packet, "/data2/" .. sequence .. "/" .. min
                        .. "/N/" .. (attr == "Y" and "ACCEPT" or "WILCO"), "exact departure reply")
                    equal(H.atc_msg_status[1], 4, "accepted once")
                    equal(H.atc_logon_state, 0, "no synthetic logon")
                    clear_mailbox(H)
                    press(H, other, "5R")
                    equal(#D.queue, 0, "closed clearance cannot be resent")
                end
                end
            end
            local H, D, values = request(seat, false, true)
            H.parse_cpdlc("/data2/10//N/FSM 1015 261226 EDDN", "EDDN", 0)
            H.parse_cpdlc("/data2/11//Y/CLD 1017 261226 EDDN PDC CLEARED", "EDDN", 0)
            H.parse_cpdlc("/data2/12//N/FSM 1027 261226 EDDN", "EDDN", 0)
            local e = open(H, seat, "page_atc_log")
            for _, key in ipairs({"1R", "3R", "2R"}) do
                press(H, seat, key)
                render(H, seat)
                if key ~= "2R" then e = open(H, seat, "page_atc_log") end
            end
            equal(e.atc_msg_log_cur, 2, "CLD selected between two FSM entries")
            tick(H)
            equal(H.atc_new_msg, 0, "all messages viewed")
            equal(H.atc_msg_status[2], 2, "clearance still open")
            equal(values.B738DR_atc_message, 1, "open response keeps ATC cue lit")
            press(H, seat, "5R")
            tick(H, 2.1)
            equal(H.atc_msg_status[2], 4, "ATC LOG clearance accepted")
            tick(H)
            equal(values.B738DR_atc_message, 0, "final reply clears ATC cue")
            for _, reason in ipairs({"unpublished", "wrong sender", "wrong airport", "wrong MRN", "local MRN", "expired", "reset",
                "callsign", "ordinary", "N", "NE", "unknown", "space", "INFO", "no request"}) do
                local H, D = request(seat, false, reason ~= "unpublished")
                if reason == "expired" then tick(H, 271) end
                if reason == "reset" then D.reset_shared("test reset") end
                if reason == "callsign" then H.atc_flt_num = "OTHER" end
                if reason == "no request" then H.del_msg_log(1) end
                local attribute = (reason == "N" or reason == "NE" or reason == "unknown") and reason or "Y"
                if reason == "space" then attribute = " " end
                local mrn = reason == "wrong MRN" and "999" or reason == "local MRN" and H.atc_msg_cpdlc_dn[1] or ""
                H.parse_cpdlc("/data2/87/" .. mrn .. "/" .. attribute
                    .. "/" .. (reason == "ordinary" and "CLIMB TO FL350" or
                        reason == "wrong airport" and "CLD 1017 261226 EDDF PDC CLEARED" or "CLD EDDN PDC CLEARED"),
                    reason == "wrong sender" and "EDYY" or "EDDN", reason == "INFO" and 2 or 0)
                open(H, seat, "page_atc_uplink", 1)
                render(H, seat)
                local sequence = H.atc_send_buf_n
                press(H, seat, "5R")
                equal(H.atc_send_buf_n, sequence, "no response: " .. reason)
                assert(not D.response, "no response authority: " .. reason)
                if reason ~= "no request" then equal(H.atc_msg_status[2], 9, "request not consumed: " .. reason) end
                if attribute ~= "Y" then
                    H.parse_cpdlc("/data2/88//Y/CLD EDDN PDC CLEARED", "EDDN", 0)
                    equal(H.atc_msg_status[3], 11, "later clearance remains eligible: " .. reason)
                    assert(D.reply_authority(1))
                end
            end
            for _, reason in ipairs({"replay", "reset replay", "ambiguous"}) do
                local H, D = request(seat, false, true)
                local packet = "/data2/81//Y/CLD EDDN PDC CLEARED"
                if reason ~= "ambiguous" then H.parse_cpdlc(packet, "EDDN", 0) end
                if reason == "reset replay" then D.reset_shared("test reset") end
                local e = open(H, 1 - seat, "page_dl_req_dep_clx")
                e.atc_req_dep_id, e.atc_req_dep_stand, e.dep_clx_delivery = "A", "A1", 0
                press(H, 1 - seat, "5R")
                tick(H, 2.1)
                clear_mailbox(H)
                H.parse_cpdlc(packet, "EDDN", 0)
                equal(H.atc_msg_status[2], 9, "no false closure: " .. reason)
                open(H, seat, "page_atc_uplink", 1)
                render(H, seat)
                press(H, seat, "5R")
                assert(not D.response and #D.queue == 0, "no false acknowledgement: " .. reason)
                if reason == "reset replay" then
                    H.parse_cpdlc("/data2/81//Y/CLD EDDN PDC CLRD AS FILED", "EDDN", 0)
                    assert(D.reply_authority(1), "different clearance may reuse the MIN after reset")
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
                    {"UNKNOWN", "CLD UNKNOWN ATTRIBUTE", 0}, {" ", "CLD SPACE ATTRIBUTE", 0},
                    {"", "CLD INFO", 2}}) do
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

    function cases.datalink_sound()
        local H, D, values = fresh()
        -- Execute complete native output/receive functions. Unrelated FMC
        -- warning generation stays outside this focused sound experiment.
        H.fmc_enable, H.fmc2_enable = 0, 0
        H.sim_metar_msg_n, H.acars_atis_status = 0, 0
        H.is_timer_scheduled = function() return true end
        local routed = spec.sound_route == "levelup"
        local function output(expected, label)
            H.B738_fmc_msg()
            equal(values.B738DR_fms_msg_sound, expected, label)
        end
        H.fms_msg_sound = 0
        output(0, "idle")
        H.sim_metar_msg_n = 1
        H.sim_metar_msg_timer = {0.01}
        H.sim_metar_msg_txt, H.sim_metar_msg_from = {"EDDF METAR TEST"}, {"METAR"}
        H.B738_read_atis()
        equal(values.B738DR_acars_message, 1, "native weather arrival is unread")
        equal(values.B738DR_ding_dong, 1, "native weather arrival starts chime")
        output(routed and 1 or 0, "LevelUp weather reaches actual native FMOD output")
        for i = 1, 120 do output(routed and 1 or 0, "held input is stable") end
        H.B738DR_fmc_beep_sound = 0
        output(0, "beep option mutes datalink")
        H.B738DR_fmc_beep_sound = 1
        H.ding_dong_timer = 0
        tick(H)
        output(0, "native chime timer clears sound while message remains unread")
        equal(values.B738DR_acars_message, 1, "sound completion does not acknowledge message")
        H.fms_msg_sound = 1
        output(1, "ordinary FMC sound preserved")
        H.B738DR_ding_dong = 1
        output(1, "overlapping FMC and datalink use one output")
        H.rst_fms_msg()
        output(routed and 1 or 0, "ordinary FMC reset retains active LevelUp datalink")
        H.ding_dong_timer = 0
        tick(H)
        output(0, "both timers clear")
        H.atc_logon, H.atc_logon_state = "EDYY", 5
        uplink(H, "CLIMB TO FL370", "WU")
        output(1, "response-required CPDLC reaches native sound")
        H.B738DR_fmc_beep_sound = 0
        output(0, "beep option mutes both inputs")
    end

    function cases.message_annunciators()
        local H, D, values = fresh()
        H.sim_metar_msg_n, H.acars_atis_status = 0, 0
        local function check(atc, acars, label)
            H.B738_read_atis()
            tick(H)
            equal(values.B738DR_atc_message, atc, label .. " ATC")
            equal(values.B738DR_acars_message, acars, label .. " ACARS")
        end
        check(0, 0, "empty mailboxes")
        H.acars_msg_n = 2
        H.acars_msg_txt = {"EDDF METAR TEST", "EDDM METAR TEST"}
        H.acars_msg_from = {"METAR", "METAR"}
        H.acars_msg_sent = {"12:33", "12:33"}
        H.acars_msg_vwd = {"     ", "     "}
        check(0, 1, "weather only")
        H.atc_logon, H.atc_logon_state = "EDYY", 5
        uplink(H, "CLIMB TO FL370", "WU")
        check(1, 1, "both pending")
        open(H, 0, "page_dl_rcvd_msgs")
        press(H, 0, "1L", "")
        equal(H.acars_msg_vwd[1], "12:34", "Captain native key marks weather read")
        check(1, 1, "one weather message remains unread")
        open(H, 1, "page_dl_rcvd_msgs")
        press(H, 1, "2L", "")
        equal(H.acars_msg_vwd[2], "12:34", "FO native key marks weather read")
        check(1, 0, "weather read leaves ATC pending")
        H.atc_msg_status[1] = 3
        check(1, 0, "STANDBY still needs final response")
        H.del_msg_log(1)
        check(0, 0, "ATC cleared independently")
        H.acars_msg_n, H.acars_msg_vwd = 1, {"     "}
        check(0, 1, "new weather reply reactivates ACARS")
        H.acars_msg_n = 0
        check(0, 0, "empty weather store clears ACARS")
    end

    assert(cases[spec.scenario], "Unknown focused scenario " .. tostring(spec.scenario))()
    print("SCENARIO " .. spec.scenario .. " OK")
    print("LIMIT: dry owner contracts only; full init/flight/landing/LOAD-EXEC, HTTP and simulator NOT EXECUTED")
end
