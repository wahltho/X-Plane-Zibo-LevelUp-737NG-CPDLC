-- Actual whole-FMS namespace and SDK boundary, not a second UI implementation.
return function(n)
    local D = n.cpdlc_dual
    local pages = {}
    for page in pairs(D.pages) do pages[#pages + 1] = page end
    table.sort(pages)
    assert(#pages == 48, "Native page inventory changed")
    local function frame()
        local result = {}
        for row = 0, 6 do
            for _, suffix in ipairs({"l", "s", "m", "c", "g", "x", "inv", "si", "lx", "gx"}) do
                local name = "line" .. row .. "_" .. suffix
                if type(n[name]) == "string" then result[#result + 1] = name .. "=" .. n[name] end
            end
        end
        return table.concat(result, "\n")
    end
    for _, config in ipairs({{1, 1}, {1, 2}, {2, 1}, {2, 2}}) do
        n.B738_init2()
        n.B738DR_cpdlc, n.B738DR_cmu = config[1], config[2]
        n.B738DR_com3_data = 1
        n.SIM_PERIOD = 0.1
        n.B738_atc_comm()
        D.after_tick()
        n.atc_logon, n.atc_logon_state, n.atc_flt_num = "EDYY", 5, "TEST123"
        n.parse_cpdlc("/data2/101//WU/CLIMB TO FL370", "EDYY", 0)
        for _, page in ipairs(pages) do
            for seat = 0, 1 do
                local e = D.contexts[seat].env
                if seat == 0 then n.reset_fmc_pages() else n.reset_fmc_pages_fo() end
                e[page], e.act_page, e.atc_msg_log_cur = 1, 1, 1
                D.bind_cursor(D.contexts[seat])
                -- First render may legitimately mark the shared uplink viewed.
                assert(D.render(seat), page .. "/" .. seat)
            end
            assert(D.render(0), page)
            local captain = frame()
            assert(D.render(1), page)
            assert(frame() == captain, "Seat frame mismatch: " .. config[1] .. "/" .. config[2] .. "/" .. page)
            local e0, e1 = D.contexts[0].env, D.contexts[1].env
            local before = e0.act_page
            D.navigation(1, 1)
            assert(e0.act_page == before, "FO navigation moved Captain: " .. page)
            assert(e1.act_page >= 1 and e1.act_page <= e1.max_page, "Invalid page clamp: " .. page)
        end
    end
    print("COMPLETE DUAL CDU PAGE SURFACE: 48 pages x 4 configurations x 2 seats")
end
