# Runtime test plan

## Repeatable local startup regression

The tests in `tests/test_xlua_startup.py` run the original XLua initializer and
the whole installed FMS. They also remove the table registration as a negative
control: that copy must reproduce the published 1.3.0 load error. Only the
X-Plane SDK boundary is stubbed. Defining `flight_start` is not a simulator test.

Keep original aircraft and test captures outside this repository. Set these
paths to the untouched Zibo 4.05.35, LU .50 and LU .51C aircraft directories:
`ZIBO_40535_ROOT`, `LEVELUP_V2S150_ROOT`, `LEVELUP_V2S151C_ROOT`.
`CPDLC_LUA51` selects an actual Lua 5.1 or LuaJIT executable; Lua 5.4 is rejected.
Set `CPDLC_OPTIMIZED_INIT` to `init.lua` from the published Optimized XLua
1.3.7r5 archive. Each startup case runs with both initializers, whose hashes are
checked before execution.

Prepare disposable Zibo and LU .51C copies using the MTK group installer with
the companion modules selected, then capture them into the same local directory:

```sh
python3 tools/capture_startup_fixture.py --aircraft-root /path/to/installed-zibo --product zibo-737ng --output /path/to/startup-fixtures
python3 tools/capture_startup_fixture.py --aircraft-root /path/to/installed-lu --product levelup-737ng --output /path/to/startup-fixtures
```

Set `CPDLC_GROUP_FIXTURES_DIR=/path/to/startup-fixtures` and
`CPDLC_STARTUP_RESOURCES=/path/to/startup-fixtures/resources.json`.
Set `CPDLC_V130_ARCHIVE` to the unchanged public 1.3.0 ZIP; its exact published
hash is checked before the standalone upgrade test extracts it.

```sh
CPDLC_STARTUP_REQUIRED=1 python3 -m unittest discover -s tests -v
```

With `CPDLC_STARTUP_REQUIRED=1`, missing inputs or a wrong interpreter fail the
required tests rather than silently skipping them. Ordinary source-only runs
may skip tests that need private aircraft files. To put temporary startup and
upgrade copies in a chosen local directory, set `CPDLC_TEST_TMP` to that directory.
Capturing a file is not proof of installation, update, repair or restore: those
must also pass through the real MTK operation and state store on disposable copies.

## Simulator checks

Prerequisites: Hoppie logon, a CPDLC-capable controller client (TopSky,
EuroScope CPDLC or the Hoppie web client), CMU enabled, CPDLC ATN B1 or FANS.

| # | Step | Expected |
|---|------|----------|
| 1 | Controller sends an uplink with an empty or unusual response attribute (e.g. free text with rsp `NE`, or a malformed `/data2/1/2//TEXT`) | Message shows without WILCO/UNABLE prompts and without ATC MSG timer; log status closes when viewed. |
| 2 | Controller sends a WU clearance; press STANDBY | Intermediate response persists: FANS/DLK log label `OPEN`, ATN CMU900 `STANDBY`; WILCO/UNABLE remain available, STANDBY is not offered again. |
| 3 | After step 2 send WILCO | Status becomes ACCEPTED/WILCO; controller receives WILCO with the correct MRN. |
| 4 | Leave a WU uplink unanswered for more than 100 s | Message stays OPEN, ATC MSG cue stays on; no ABORTED entry. |
| 5 | Send a request and get no answer for more than 270 s | Request entry expires (TIMEOUT/EXPIRED label) as before. |
| 6 | Captain, tablet CPDLC = FANS, standard CDU; no established logon; MENU, DLK, L2 `<ATC` | LOGON/STATUS opens, not a blank page. Repeat on the CDU with a physical ATC key. |
| 7 | ATC INDEX (CPDLC FANS) / DLK ATC MENU / CPDLC REPORTS-REQUESTS menu after logon | New prompts have arrows; each opens its page; RETURN / ATC INDEX goes back to the menu it came from; MENU key leaves the page cleanly. |
| 8 | WHEN CAN WE: press HIGHER ALT; enter `350` on CLIMB TO | VERIFY page shows `WHEN CAN WE EXPECT HIGHER ALTITUDE` / `... CLIMB TO FL350`; SEND delivers it; log entry OPEN; controller receives it. |
| 9 | REPORT: press LEVEL and PASSING without entry | Texts `LEVEL FLxxx` (present level) and `PASSING <previous waypoint>`; entries `100` and `M.78` are accepted on CLIMBING TO / ASSIGNED SPD. |
| 10 | POSITION REPORT with an active route in flight | Overhead, next with ETA and ensuing filled; VERIFY composes `POSITION REPORT OVERHEAD ... ESTIMATING ... AT ...Z NEXT ...`; without route: NO ACTIVE ROUTE. |
| 11 | EMERGENCY: MAYDAY, `100` DESCENDING TO, `EDDF` DIVERT TO, `0130/150` FUEL/SOULS, VERIFY, SEND; then CANCEL EMERGENCY | Text `MAYDAY MAYDAY MAYDAY. DESCENDING TO FL100. DIVERTING TO EDDF. 0130 OF FUEL REMAINING AND 150 SOULS ON BOARD`; CANCEL sends `CANCEL EMERGENCY` and clears the fields. |
| 12 | VOICE: `121.5` then REQUEST VOICE CONTACT | `REQUEST VOICE CONTACT 121.500`. |
| 13 | CMU request: NEXT PAGE, enter `330/350` BLOCK, `270` HEADING, `5L` OFFSET, `10R` WX DEV, toggle PILOT DISC, VERIFY | Text `REQUEST BLOCK FL330 TO FL350. REQUEST HEADING 270. REQUEST OFFSET 5NM LEFT OF ROUTE. REQUEST WEATHER DEVIATION UP TO 10NM RIGHT OF ROUTE AT PILOTS DISCRETION`; SEND clears page 1 and page 2 fields. |
| 14 | Controller sends `PROCEED DIRECT TO <fix in route>` in flight | CMU: `=LOAD` on 5L; DLK: `LOAD>` on 4R; LOAD arms a MOD with EXEC light and intercept course; after EXEC the prompt shows LOADED; WILCO closes the message. Fix not in route: UNLOADABLE CLEARANCE. |
| 15 | ACARS-AOC MENU, MISC MENU, FREE TEXT: enter an explicit Hoppie station and four text lines, VERIFY, SEND | The verify page shows the unchanged recipient and text; SEND transmits one `telex` without requiring an ATC logon. |
| 16 | Repeat 15 with Hoppie transport unavailable | `NO COMM`; recipient and draft remain available for retry. |
| 17 | Uninstall, repeat 1, 4, 7 and inspect AOC MISC MENU | Stock behavior and stock menus return; FREE TEXT is absent. |
| 18 | Captain, FANS established; MENU/DLK/ATC with no new messages, then with one new uplink, then multiple new uplinks | ATC INDEX, the new UPLINK, then ATC LOG respectively; no blank frame persists. Existing ATC-key entry selects the same page in valid states. |
| 19 | Repeat 6/18 with scratchpad empty, text entered and DELETE selected | Scratchpad is unchanged by navigation; no logon, response or downlink is sent automatically. |
| 20 | FO is using a stock AOC datalink page; Captain MENU/DLK/ATC | MCDU IN USE, Captain stays on DLNK menu; FO page/entry/pagination remain unchanged. |
| 21 | Captain opens LOGON/STATUS or ATC LOG through DLNK/ATC; RETURN, then MENU/DLK/re-enter | RETURN goes to native ATC INDEX, mode-key exit clears old pages; no stale compose overlay, session or message loss. |
| 22 | CPDLC NONE or ATN B1; Captain MENU/DLK | Existing stock routing is unchanged; the FANS-only entry wrapper does not consume other keys or AOC access. |
| 23 | New-message cue is stale after log deletion/reset (controlled diagnostic only) | DLNK/ATC falls back to ATC INDEX for an empty/inconsistent store; a single-message invalid cursor selects entry 1 of a nonempty store. |
| 24 | FO ATC key and FO DLNK menu, both physical CDU layouts | FO native FANS/CMU/DLK pages and public extensions work through the local CDU context. Captain navigation, drafts, pagination and scratchpad remain independent. Classic CRZ remains CRZ. |
| 25 | Controller sends response-required MIN0; reply from either CDU | Reply includes explicit MRN0, acquires the shared response owner and finalizes the selected log row exactly once. |
| 26 | Delete the selected legacy detail, including the last stored row | Invoking CDU returns to the real ATC LOG with valid empty/paginated rendering; no blank or unrelated page. |

All runtime rows remain pending for the experimental 1.3.x releases, on
both supported baselines. The full FO/interleaving matrix V01-V25 is in
`Documentation/investigations/2026-12-01-fo-cpdlc-support-analysis.md`;
implementation and focused-test evidence is tracked separately in
`Documentation/investigations/2026-12-01-fo-cpdlc-implementation.md`.
No simulator validation is claimed. Packaging
checks: fresh install, 1.1.0/1.2.0/1.2.1 update, repeated verify/install,
uninstall, unrelated-byte preservation and CRLF retention.

## Local-source startup checks

On both aircraft, start with ordinary XLua and with a supported optimized
runtime, check that the source check completes once, and record its startup
impact. Repeat with a path containing spaces/non-ASCII characters. Confirm
that both CDUs can open the same native pages independently. On a disposable
copy only, deny read access to the FMS script and check that `Log.txt` reports
the local-source failure and stock handlers remain usable. Do not treat this
fallback as proof that an arbitrary modified script is safe. Repeat the
response and WEATHER cases with Intentional Fixes installed. These simulator
checks are still pending; local Lua tests cover the corresponding source and
failure boundaries only.

## LevelUp Upper DU ATC and ACARS (1.3.4)

Runtime acceptance remains open. On each of the five S1.51C variants, exercise
none, ATC only, ACARS only, and both indications. Obtain a real SIM weather/AOC
reply for ACARS and a real CPDLC uplink for ATC. Check each label at the native
position, both day/night images, its bus/power behavior and display rheostat.
Read the ACARS reply from Captain and FO, including more than one unread reply;
only the last unread reply clears ACARS. Acknowledge an ATC uplink independently;
OPEN/STANDBY requiring a final response must keep ATC indicated. Switch CDU pages,
power cycle and reload the aircraft. Confirm native Zibo indications are unchanged.
Dry Lua/ACF tests do not establish simulator or live-provider acceptance.

## LevelUp notification sound (1.3.5; simulator acceptance open)

On each of the five S1.51C variants, enable the FMC beep setting and request a
SIM weather reply and, separately, a NETWORK ACARS/weather reply. Verify one
native LevelUp FMS notification tone on arrival, no continuous/repeated sound
while ACARS remains unread, and a new tone for the next arrival after the
native timer has cleared. Verify normal FMC alerts and simultaneous CPDLC/FMC
notifications, mute via the FMC beep setting, and restore the setting afterward.
Verify Captain and FO message reading independently of the tone. Compare Zibo
with its unchanged native datalink sound. Offline output/edge tests do not
replace this audible check or live-provider acceptance.
