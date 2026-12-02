-- BEGIN CPDLC PATCH ATC ENTRY MODULE
-- Keep prior marked modules unchanged so existing installations can upgrade.

function cpdlc_patch_open_fans_atc()
	reset_fmc_pages()
	act_page = 1
	if atc_logon == "********" or atc_logon_state ~= 5 then
		page_atc_logon = 1
	elseif atc_new_msg == 1 and atc_msg_n > 0 then
		if atc_new_msg_idx < 1 or atc_new_msg_idx > atc_msg_n then
			atc_msg_log_cur = 1
		else
			atc_msg_log_cur = atc_new_msg_idx
		end
		page_atc_uplink = 1
		page_selected = 1
	elseif atc_new_msg > 1 and atc_msg_n > 1 then
		page_atc_log = 1
		page_selected = 1
	else
		-- A stale message cue must not leave the CDU without an active page.
		page_atc = 1
	end
	display_update = 1
end

cpdlc_patch_atc_entry_lsk_orig = cpdlc_patch_lsk
function cpdlc_patch_lsk(key)
	if page_dl_menu == 1 and B738DR_cpdlc == 2 and key == "2L" then
		if dlnk_in_use ~= 0 then
			add_fmc_msg(MCDU_IN_USE, 1, 0)
		else
			cpdlc_patch_open_fans_atc()
		end
		display_update = 1
		return true
	end
	return cpdlc_patch_atc_entry_lsk_orig(key)
end
-- END CPDLC PATCH ATC ENTRY MODULE
