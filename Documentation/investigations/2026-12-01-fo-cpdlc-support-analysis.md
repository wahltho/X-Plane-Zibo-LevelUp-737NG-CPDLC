# FO CPDLC support: analysis and independent review

## Task, scope and gates

User request: analysis of FO support, with independent review throughout.
This document concerns the public Lua patch, not the private C++/No-Lua port.
The requested feature is a fully operable FO ATC interface, not a second
display of the Captain's selected page. Shared aircraft session and messages
are required; local navigation, pagination, entry and action ownership must
remain distinguishable.
"All" covers the public package across FANS, CMU and DLK layouts, plus its
AOC FREE TEXT feature. A FANS-only implementation would be a partial release,
not closure of the requested FO topic. Existing stock AOC functionality is a
preservation boundary, not a request to add every absent stock AOC service.

Repository: `/Users/wahltho/Documents/Projects/X-Plane-Zibo-LevelUp-737NG-CPDLC`,
existing `main` at `385e8501765f7b61f03cd2d0ead8e343844d6dce`. Existing dirty
1.2.1 Captain-routing work is preserved and is NOT changed by this analysis.
Only this evidence document may be written. No source/test changes, test
execution, build, deploy, publication, commit or Git-topology action.

Independent read-only reviewer: agent `01a231bf-d903-78d1-ba19-303767f0e002`
(Erdos). Review focuses on hidden UI/backend mutation boundaries, FO dispatch,
async message/response lifecycles and the eventual full matrix. No reviewer
source changes are permitted. Review round1 requested material corrections;
they are incorporated below. Independent final re-review found no material
analysis blockers. This is analysis approval, not implementation approval.

## References

| ID | Absolute path | SHA-256 |
|---|---|---|
| Z35 | `/Users/wahltho/dev/Zibo Mod/Original/Zibo Mod Original/B738X_XP12_4_05_35/plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua` | `ff313b0e88c62845ad1c4a2b1f4bd599f57d8799e8d6707bfc10a3369fd63a8e` |
| LU | `/Users/wahltho/dev/Zibo Mod/Original/737NG Series_V2.S1.50A/plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua` | `757057120c2953a9cdefbfebcd593bdb4fd9636721328fb1ce6d6550f8f49384` |

These are the public package's supported baselines. Source references below
use untouched Z35 line numbers unless explicitly marked LU. Baseline hashes
were reverified during this analysis.
The local candidate is 1.2.1 (unreleased); it has Captain-only LSK hooks,
Captain-only display overlay, two original modules and the additive ATC-entry
module. See `2026-12-01-dlnk-atc-routing.md` for the preceding fix, not FO proof.

## Initial inventory and target contract

- Native FANS: ATC INDEX, LOGON/STATUS (2 pages), REQUEST, ALT, SPEED,
  OFFSET, ROUTE, VERIFY REQUEST, ATC LOG, UPLINK, REJECT, VERIFY RESPONSE,
  FREE TEXT. FO native ATC state/render/handler paths are absent.
- Public additions: WHEN CAN WE, REPORT, POSITION REPORT, EMERGENCY, VOICE,
  COMPOSE VERIFY, CMU request page 2 and direct-clearance LOAD handling.
- Boundary surfaces: existing FO DLNK/AOC, AOC FREE TEXT, FMC COMM, ATN/CMU
  and DLK variants; physical ATC/CRZ keys; MENU, NEXT/PREV, CLR/DELETE/EXEC.
- Shared backend: one Hoppie transport, one logon/session, one message store,
  request/response send state and sequence owner. Do not duplicate or poll it
  per CDU.
- Local UI: page selection, return target, page count, message selection,
  reject/verify drafts and public compose state. Route mutation must use the
  initiating CDU's existing MOD/EXEC contract, never a Captain spoof.

## Static Findings

FO support is feasible as an additive public Lua extension. It is not a
one-flag fix and not safely implemented by calling Captain command handlers
with `entry2` temporarily substituted. The native FO renderer omits all 13
`page_atc*` families, all 12 FO LSK handlers omit their ATC branches, and the
public overlay and hook pipeline are Captain-only. The existing FO renderer
can already publish every font/color/inverse layer, so no XPL/aircraft-object
or Hoppie-plugin change is established as necessary.

Important distinction: missing upstream FO ATC support is a
`custom-extension` requirement, not a Lua-to-C++ parity regression. Existing
source defects and hazards exposed by a second CDU are listed separately.

### Baseline correspondence

Static source comparison (normalized line endings, no Lua execution) found
the following complete function bodies equal between Z35 and LU:
all 12 Captain LSK handlers; all 12 FO LSK handlers; both page resets; both
FMC render dispatchers; all 13 `fmc_atc*` renderer functions; `B738_atc_comm`,
`send_cpdlc`, `send_cpdlc_direct`, `terminate_cpdlc`, `parse_cpdlc`,
`atc_msg_shift`, both log deletion functions, `add_fmc_msg`, `landing_reset`,
`flight_start`, `dlnk_sel` and `after_physics`.
The legacy renderer regions Z35 127304..128650 and 129645..129955 are also
byte-identical to LU 127301..128647 and 129642..129952, respectively.

For native ATC renderers and Captain/FO LSKs below, LU = Z35 minus 3 lines.
This offset is NOT global: `dlnk_sel` starts at Z35 171357 / LU 171356,
`after_physics` at 171531 / 171530, and busy-state construction at
172715 / 172714. `B738_init2` starts at 164597 / 164596 and has unrelated
aircraft-variant differences; its relevant ATC reset assignments exist in
both. No equality claim is made for that entire init function.

## Page and Field Inventory

Every row is currently absent as an operable FO page and classified
`custom-extension`, except the explicitly marked existing/unsupported rows.
The target is the current Captain behavior, including the public extensions,
with independent FO page selection. Reusing the actual renderer preserves its
24-column formatters and layers; it does NOT make its global side effects safe.

`x/s/l` below identify existing small-label/small-value/large-value buffers.
Native renderers also use the existing global color/inverse layers; they must
be cleared with `null_fmc_disp()` and published by `B738_fmc_display2`, never
by the Captain publisher. Headers, page counts, prompts and disabled states
must be compared across all layers in later tests, not only flattened text.

| Page / renderer Z35 (LU = -3) | Fields, data sources and formatting | Keys / transitions / side effects | Concrete FO acceptance scenario |
|---|---|---|---|
| ATC INDEX `fmc_atc` 126310 + public overlay 815 | Public FANS labels: EMERGENCY/POS REPORT, REQUEST/WHEN CAN WE, REPORT/FREE TEXT, LOG/MONITOR, LOGON/STATUS/VOICE; logon-state eligibility | Public 1L/1R/2R/3L/3R/5R, native 2L/4L/5L; MONITOR is a label without an implemented action, not a real extra page | FO opens LOGON while Captain remains on LEGS; established prompts match Captain |
| LOGON/STATUS 1/2 `fmc_atc_logon` 126092 | LOGON TO/SELECT ON from `atc_logon/mod/state`, FLT NO from explicit `atc_flt_num` or `flt_num_x`, ORIGIN/DEST from overrides or ACT Route1/2, TAIL NO, ACT CTR/NEXT CTR; SELECT ON and NEXT CTR are inert; ground reference gate; large vs small fallback values; MAX U/L DELAY placeholder; state-specific SEND/SENDING/SENT/FAILED/ACCEPTED/READY/NO COMM | 1L facility, 2L flight ID, 3L tail, 2R origin, 3R destination; 5L select off, 6L index, 6R logon/facility switch; no invented SELECT ON/NEXT CTR key | FO enters facility and flight ID, submits once (ordered LOGOFF+LOGON for switch); Captain sees same session result; invalid/DELETE appears only on initiating CDU |
| LOGON/STATUS 2/2 same renderer | ADS INOP/ARM/ACT, ADS EMERG and bottom session/comm status | NEXT/PREV independent; SELECT ADS labels lack active stock handlers; no new ADS service may be claimed | FO page 2 does not move Captain page 1; inactive ADS controls remain explicitly unsupported |
| REQUEST 126337 | Altitude/speed/offset drafts, route request, ERASE eligibility, VERIFY; shared `atc_req_*`, `req_msg*`, due text | 1L/2L/3L enter or open ALT/SPD/OFFSET, 4L route, 5L erase, 6L return, 6R verify | FO prepares FL350, returns, verifies; Captain draft cannot be silently overwritten |
| ALT REQUEST 126365 | `atc_req_alt/step/due`, FL vs feet, CRZ CLB, VMC, PERFORMANCE, WEATHER, PILOT DISC; selected option l/s layers | 1L altitude, 1R/2R/3R/4R due options, 4L pilot disc, 6L request, 6R verify | FO DELETE clears altitude+dependent option, not another CDU's unowned draft |
| SPEED REQUEST 126413 | Speed draft, performance/weather selection; stock header incorrectly says ATC ALT REQUEST | 1L speed, 3R/4R due, 6L request, 6R verify; preserve validation Mach <= .82 or 100..340 KT unless separately approved improvement | Valid and invalid speed retain the intended scratchpad/error behavior; header defect separately classified |
| OFFSET REQUEST 126439 | Offset, OFFSET AT ident, weather option, return/verify; `atc_req_off/id/due` | 1L offset L/R numeric, 2L route ident, 4R weather, 6L request, 6R verify | DELETE and invalid ident tested with FO on a different ACT route selection from Captain |
| ROUTE REQUEST 126462 | DIRECT TO ident, HEADING, REQUEST/VERIFY; `atc_req_rte_id/hdg`; route validation against ACT route, not seat suffix | 1L direct ident, 1R heading (mutually exclusive), 6L/6R return/verify | FO selects Route2 on LEGS but request lookup follows documented ACT route semantics |
| VERIFY REQUEST 126645 | Concatenated `req_msg[]`, six wrapped lines/page using x/s, free due text, SEND/SENDING from shared `atc_resp_state` | 4L free text, 5R SEND, 6L request; publish one log row and one packet only | Captain edits while FO verifies: reject stale verification or hold explicit owner; never send different text than displayed |
| ATC LOG 126750 | Five rows/page, `atc_msg_time`, `msg_label(status)`, text preview/truncation, ERASE/CONFIRM; local page/cursor/confirm state vs shared arrays | 1L..5L DELETE selected row; 1R..5R detail; 6L index; 6R erase/confirm; direct store compaction | FO views older page while Captain/new poll inserts/deletes; selection and confirm stay bound to the correct rows |
| ATC UPLINK 126817 | FROM, timestamp, shared status, 24-column wrapped text, eight text lines/page, STANDBY/REJECT/ACCEPT/SENDING/LOAD prompts | 4L standby, 4R load, 5L reject, 5R AFFIRM/WILCO/ROGER/ACCEPT, 6L index, 6R log; render changes NEW->OLD/OPEN and writes pending-menu/direct ident | Two CDUs view different uplinks; response/LOAD uses initiating message even if other CDU renders last |
| REJECT DUE TO 127025 | PERFORMANCE, WEATHER, UNLOADABLE, NOT CONSISTENT RESEND; free-text draft, selected layers, VERIFY/UPLINK | 1L/1R/2L/3L reason, 4L text, 6L uplink, 6R verify; draft tied to message identity | FO reason draft survives Captain navigation; switching selected message invalidates/rebinds it explicitly |
| VERIFY RESPONSE 127058 | Stock always displays UNABLE at127062, but AN-type SEND constructs NEGATIVE at77257: existing mismatch F15; due/free text and SEND/SENDING from selected shared row | 5R send final response, 6L reject or uplink according state; shared transaction commit | Corrected verification must equal response packet; Captain WILCO before FO UNABLE must prevent a second final response |
| FREE TEXT 127113 | Five text lines, blank entry s-layer parentheses, footer eligibility; `atc_free_txt1..5` | 1L..5L edit/DELETE, empty entry is a no-op (not field copy); 6L return; 6R sends native `telex`, not a newly invented CPDLC packet; native medical side path remains shared | Independent FO scratchpad and explicit draft ownership; session station chosen consistently |
| WHEN CAN WE public 663/926 | HIGHER/LOWER, CLIMB/DESCENT, BACK ON ROUTE, SPEED, CRUISE CLIMB, title by CMU/FANS/DLK; parser helpers 129..321 | 1L/1R/3L immediate compose, 2L/2R/3R/4L edit+compose, 6L local origin menu | FO opens verify and returns without changing Captain's extension page or draft |
| REPORT public 676/958 | LEAVING/LEVEL, CLIMB/DESCENT, PASSING/BACK ON ROUTE, ASSIGNED ALT/SPD, PRESENT SPEED; actual aircraft and ACT-route helpers | 1L/1R/2L/2R/3L/3R/4L/4R/5L compose, 6L return; empty fields use present/route defaults | Report values follow ACT aircraft data, not Captain screen selection; FO invalid ident stays local |
| POSITION REPORT public 704/1019 | Overhead/current Zulu/altitude/next/ETA/ensuing/speed from active route and aircraft; VERIFY only if route available | 6R compose, 6L return; NO ACTIVE ROUTE feedback routed to FO | No active route then active Route2; return and long verify pagination local |
| EMERGENCY public 730/1032 | MAYDAY/PAN selection, DESCEND/DIVERT/OFFSET, HHMM/SOULS, CANCEL/ERASE/VERIFY | 1L/1R select, 2L/2R/3L/3R input, 4L cancel compose, 5L erase, 6R verify, 6L return | Captain and FO cannot silently combine two emergency drafts; cancel does not erase unrelated CDU input |
| VOICE public 754/1100 | Frequency (`121.500` formatter), REQUEST VOICE CONTACT | 1L edit/DELETE, 2L compose, 6L return | FO frequency error displays only on FO; request uses shared session destination |
| COMPOSE VERIFY public 763/1115 | Snapshot title/text/rsp, seven wrapped lines/page and page count; SEND at 5R, RETURN at 6L | 5R shared-send admission + exactly-once log/packet; 6L local compose origin | Two verify pages + one pending response cannot overwrite shared send/response state |
| CMU REQUEST 2/2 public 856/1142 | Block low/high, heading/offset/weather deviation, pilot disc, due cause; `cpdlc_patch_req_*` | 1L/1R/2L/2R/3L inputs, 4L toggle, 5L cause, 5R verify, 6L return; native CMU page1/request/verify prerequisite | FO ATN/CMU extension is not achieved just by adding this second page; all underlying native FO CMU pages are absent |
| CMU/DLK direct LOAD public 887/1291 | LOAD/LOADED via selected message and route mutation marker | 5L CMU or 4R DLK; identity-bound mark and ACT/MOD/EXEC owner required | New poll must not make a different message appear LOADED |
| AOC FREE TEXT public AOC module 77/95/138 | Explicit station + four text lines, compose/verify and SENT/NO COMM; independent of ATC logon | 1L target, 2L..5L text, 6L return, 6R verify/send; current open/overlay/reset still Captain-only | FO MISC page must not acquire Captain global AOC draft just because `entry2` helper exists |
| Existing FO AOC/DLNK/FMC COMM | FO renderer 131338..131366 and native `_2` page family; independent ACARS cursor already exists | Preserve existing 2R AOC, request/weather/messages/flightlog/sensors and FMC COMM handlers | Captain and FO may use unrelated AOC and flight pages without a new CPDLC overlay leaking onto them; `parity` preservation boundary |

### CMU / DLK Mode Inventory

These are not implicitly provided by mirroring the 13 FANS families. Native
Captain dispatcher branches are Z35 131032..131068 and 131099..131103. FO has
no corresponding independent page/handler families. Exception: its dispatcher
131367 tests the shared Captain `page_dl_atc_req_dep` directly and can render
that page; this is not an operable FO implementation or independent flag.
The missing independently operable paths are `custom-extension` requirements.
The same UI/shared-backend rules in the ownership matrix apply to every row.

All renderer addresses below are Z35; LU is minus 3. Key branch source
addresses are indexed separately in the following table. Native disabled
labels are identified rather than turned into fictitious FO functions.

| Native page / source | Visible data and formatting | Operable Captain keys / side effects / required FO behavior | Concrete scenario |
|---|---|---|---|
| DLK ATC MENU `dl_atc`127304 | REQUEST, REPORT/session gate, FREE TEXT, NOTIFY, DLK MENU, ATC LOG; public overlay adds common custom pages | 1L request; 3L native free text; 5R notify; 6L DLK; 6R log; public menu hooks supply custom entries | FO opens DLK menu while Captain remains in CMU message detail; correct local return |
| NOTIFY/STATUS127321 | Center/current/next, explicit/AUTO callsign, ACT route origin/destination overrides, ground origin gate, session/NO COMM text | 1L center; 2L callsign; 3L combined origin/destination; 3R terminate; 5L ATC; 6L DLK; 6R notify/switch | Facility modification appears on both views but a failed entry/DELETE remains local |
| TERMINATE VERIFY127466 | Termination text, CANCEL and SEND gated by logon/logoff timer | 5L cancel; 6L DLK; 6R aborts messages and calls local terminate, returns to notify, but does NOT send LOGOFF (F14) | FO cancel stays local; corrected termination must publish the required single LOGOFF to the old facility before clearing session |
| DLK REQUEST127478 | ALT/SPD/ROUTE enabled only established; ATIS/DEPART visible independently; PUSHBACK/TAXI/OCEANIC/TWIP are labels without corresponding actions | 1L altitude; 2L speed; 3L route; 1R ATIS; 2R departure; 5L ATC; 6L DLK | FO can reach every working request; inert labels must not dispatch another page |
| ALTITUDE127495 | `atc_req_alt`, FT vs FL layer, WX/PERF due, OPTIONS and VERIFY eligibility | 2L input/DELETE; 2R WX; 3R PERF; 4R options; 5L request; 6L DLK; 6R build/verify | Valid FL350/350/35000, invalid/empty and DELETE retain native field-specific contract |
| ALT OPTIONS127532 | CLIMB/DESCENT selected from `atc_req_alt_opt`, same verify eligibility | 2R/3R toggle; 5L altitude; 6L DLK; 6R build/verify | FO option does not leak into Captain's independent draft |
| SPEED127646 | `atc_req_spd/due`, Mach/IAS formatter, WX/PERF selection | 2L edit/DELETE; 2R/3R due; 5L request; 6L DLK; 6R verify | Send exact verified speed with correct due text after other CDU renders |
| ROUTE MOD127676 | DIRECT TO / WX DEVIATION choices | 1L direct chooser; 2L WX offset; 5L request; 6L DLK | Both seats choose different route-request type without shared `dl_atc_req` alias |
| DIRECT chooser127685 | WAYPOINT/NAV AID/AIRPORT labels | 1L waypoint, 2L navaid, 1R airport -> options with `dl_atc_req`2/3/4; 5L request; 6L DLK | FO navaid choice must not turn Captain waypoint into an airport request |
| DIRECT options127695 | Ident by type, database validation, WX/PERF due and type-specific visible VERIFY eligibility | 2L edit/DELETE; 2R/3R due; 5L request; 6L DLK; 6R build/verify; existing key gate defect F11 | Clean airport/navaid-only draft must be verifiable, with no stale waypoint required |
| WX DEVIATION127746 | NM offset and LEFT/RIGHT/EITHER from `atc_req_off/side` | 2L offset; 2R/3R/4R side; 5L request; 6L DLK; 6R build/verify | LEFT on FO does not change Captain RIGHT verified snapshot |
| DLK VERIFY127554 | `req_msg[1]` wraps at24, six text layers/page, EDIT, SEND gated by transaction/session | 5L edit according local `dl_atc_req`; 6L DLK; 6R shared send + store insertion | Local draft survives edit/return; no stale request text after other CDU input |
| DLK ATIS127847 | Airport, MCDU/format label, ARRIVAL/DEPARTURE/ENROUTE/AUTO/TERMINATE option, ATC MSG/RETURN, SEND | 1L ICAO; 2L arrival, 3L departure, 4L auto, 5L terminate, 2R enroute; 6L request/new ATC message; 6R `server_add_req(3,icao,...,opt)`; format label has no active key | FO ATIS uses single request backend, local inputs/return and native queue/annunciation; not FMC COMM ATIS |
| DLK DEPART127896 | Origin/destination overrides/AUTO, callsign, stand/gate, ATIS letter, two free-text lines, aircraft variant, SEND eligibility; `cpdlc_gate` fallback vs displayed raw stand must remain distinct | 1L origin/dest, 2L stand, 3L/4L text; 2R ATIS ID; 6L request; 6R attempts PREDEP `telex` but unbound `use_ref_icao/use_des_icao` cause F13 before publication; intended target from facility/session/ground fallback | Corrected accepted text must use effective origin/destination/gate shown to crew, not nil locals or raw placeholder; one accepted log/telex only |
| CPDLC MENU128028 | Session/logoff, LOGON/STATUS, ATC LOG, REPORT/REQUEST, FREE TEXT, ATN LINK STATUS, RETURN/ATC MSG and Zulu | 1L logon; 2L log; 3L reports/requests; 4L native free text; 1R logoff; 6L return; 6R new message; LINK STATUS is unimplemented | Entry and new-message routing stay local to initiating CDU and cannot steal other display |
| CPDLC LOGON128056 | CDA/NDA, explicit/AUTO ID, LOGON TO, ACT origin/destination, READY/FAILED/PROGRESS/LOGGED ON, SEND/UPDATE/LOGOFF and time | 2L ID, 3L origin, 2R facility, 3R dest; 5L logoff; 5R send/update; 6L return | FO-only session lifecycle including stale facility and invalid DELETE uses shared state and local errors |
| CPDLC/DLK LOG128526 | Five rows/page, timestamp layout differs by CMU, station, status, truncated preview; footer new-message/time | 1L..5L select or DELETE row; 6L layout-specific menu; CMU6R new message; incorrect row5 DELETE is F10 | Same row remains bound across new poll and opposite-seat deletion; page count clamps |
| CPDLC/DLK MESSAGE128197 | Shared viewed/status transition, wrapped text: CMU pending5 lines/page else7; DLK7; mode-specific response prompts, timestamp, public LOAD | CMU4L accept/WILCO/ROGER,4R negative/unable,5R standby,public5L LOAD; DLK5L reject,5R positive,6R standby intended but F09; public4R LOAD; CMU6R new message;6L return | Every supported response maps to selected from/MRN; STANDBY and LOAD independent of last renderer |
| UNABLE128481 | NONE/WEATHER/AIRCRAFT PERF selected reason, SEND, RETURN and new-message cue; writes global pending-menu | 1L/2L/3L due,5R send,6L selected message,6R new message | FO reason is message-bound; no second final response after Captain answers |
| CPDLC REPORTS/REQUESTS129645 | ALT/SPD/DIR, WX DEV, MONITORING, AOC newest-message footer; public overlay inserts custom pages | Native1L request resets all shared fields; public hooks provide other supported entries;6L CPDLC menu; native WX/MONITORING have no dedicated complete handler chain; AOC6R footer has no handler (F16) | Opening FO request must not erase Captain draft; existing inert AOC footer cannot be claimed as a working return path |
| CPDLC REQUEST129673 + public page2 | FT/FL mutually exclusive, IAS/Mach, fix/airport/navaid, LAT/LON placeholder, due selection, VERIFY and newest AOC footer; writes shared pending-menu while rendering | 1L/1R FT/FL,2L/2R IAS/Mach,3L fix,3R airport,4R navaid,5L cause,5R build+verify,6L return; public page2 adds remaining fields; native AOC6R no-op (F16) | FO enters all native fields plus page2 without changing Captain's draft/pagination; LAT/LON and footer not falsely claimed operable |
| CPDLC VERIFY129844 | Request list wraps24, seven text layers/page, exact public `dl_atc_build_msg2` DO-258A texts, SEND and AOC footer | 5R shared send,6L edit resets request fields in stock branch; no existing AOC6R handling (F16) | FO return/reset must not erase Captain; submitted snapshot equals rendered multi-page text; any footer repair needs a real side-aware handler |
| ATN LINK STATUS128510 | Constant IN COMM/SUCCESSFUL/AVAILABLE, DISABLE CPDLC label | No dispatcher/callsite/page flag; `obsolete-upstream-path`, not an implemented service to duplicate | Pressing dormant prompt must not claim live ATN-link monitoring or mutate another page |

The public parser fix, effective-response default, STANDBY persistence,
unanswered-uplink timeout protection and LOAD/intercept correction remain
shared `intentional-fix` behavior on both seats. New FO UI must not restore
their old upstream blocks. Legacy native ATIS and PREDEP transport are scope
boundaries to preserve safely, not evidence that FMC COMM ATIS is present.

### Legacy Key Dispatch Index

Each row extends the same twelve FO handler boundaries listed below. Addresses
are Captain Z35 branches (LU minus3). This indexes every live legacy ATC page
branch, including inert/duplicate branches, so a later implementation cannot
claim all modes from FANS coverage alone.

| Key | Legacy native branches / Z35 source anchors |
|---|---|
| 1L | notify61920; ATC62162; CPDLC62166; request62170; route62177; direct62181; ATIS62186; log62204; unable62220; req menu62233; req62246; depart62264 |
| 2L | notify64437; logon64457; CPDLC64554; request64558; route64565; direct64570; alt64575; spd64619; direct options64640; offset64699; depart64716; ATIS64728; log64730; unable64746; req64758 |
| 3L | ATC66183; notify66187; logon66232; request66246; depart66252; ATIS66260; log66262; unable66278; duplicate logon66280; CPDLC66302; req66308 |
| 4L | CPDLC67426; request67430; depart67434; ATIS67442; log67444; message67460 |
| 5L | notify68298; terminate68302; request68306; alt68310; alt options68314; speed68318; route68322; direct68326; direct options68330; offset68334; verify68338; ATIS68350; log68352; message68368; logon68377; req68394 |
| 6L | ATC69566; notify69570; logon69574; CPDLC69578; terminate69582; request69586; alt69590; alt options69594; speed69598; route69602; direct69606; direct options69610; offset69614; ATIS69618; depart69632; verify69636; log69640; message69648; unable69652; reqmenu69665; req69670; verify69674 |
| 1R | CPDLC71732; request71747; direct71751; req71780 |
| 2R | logon73326; request73364; alt73368; speed73377; direct options73386; offset73395; alt options73404; depart73413; ATIS73429; req73459 |
| 3R | notify75061; logon75067; alt75081; speed75090; direct options75099; offset75108; alt options75117; req75152 |
| 4R | alt76489; offset76493; message76502; req76519 |
| 5R | ATC77293; logon77297; message77331; unable77381; req77525; verify77536 |
| 6R | notify79166; ATC79367; terminate79371; alt79386; alt options79393; speed79400; direct79407; direct options79414; offset79421; verify79428; depart79457; ATIS79524; CPDLC79530; message79544; unable79555; log79569; unreachable duplicate message/STANDBY79592 |

### Explicit unsupported upstream surfaces

`MONITOR>` has no native/public action or renderer. ADS and ADS EMERG labels
are not a functional ADS implementation; MAX U/L DELAY is a placeholder.
They are `obsolete-upstream-path`/`out-of-scope` for a FO copy of existing
working features, not hidden implementation promises. Their displayed state
must be explicit; do not activate fictitious transport behavior.
FANS SELECT ON (126143/126150) and NEXT CTR are also display-only: no
corresponding native action/state producer is present. Facility modification
is the existing 1L + 6R sequence, not a fictional SELECT ON handler.
ALT REQUEST also displays STEP AT from `atc_req_alt_step` (126385), but none
of the twelve Captain ATC branches handles that field; 2L handles request
speed or OFFSET AT, not ALT STEP AT (64483..64531). This is an inert upstream
field, not a missing FO handler to invent. Its intended operational contract
is `unclear`; preserving its non-editability is the bounded extension target.
The SPEED page header is a confirmed visible upstream defect; correcting it
would be a separate `intentional-fix`, not a prerequisite for seat isolation.
No Gate field or FMC COMM ATIS implementation exists in this surface.

## Handler Coverage

Every stock FO LSK function is present, but none contains a native FANS ATC
branch. The public package inserts 12 hooks only in the Captain functions.
The table gives all twelve extension boundaries and native ATC branch owners;
public page-specific key mappings are exhaustive in the preceding table.
Unlisted native ATC key/page combinations remain no-ops, not generic fallthrough
to a non-ATC page. Empty/valid/invalid/DELETE behavior follows each specific
Captain branch, not an unconditional scratchpad transfer.

| Key | Captain handler Z35 / LU | FO handler Z35 / LU | Native ATC branch responsibilities (Z35) |
|---|---|---|---|
| 1L | 59256 / 59253 | 85454 / 85451 | Facility 61880; altitude 61960/62012, speed 62060, direct 62085, offset 62108; log row1 delete 62136; reject performance 62141; native free text 62154 |
| 2L | 62301 / 62298 | 88075 / 88072 | DLNK->ATC 64401; flight ID 64415; request speed 64483, offset AT 64511; log row2 delete 64532; reject unloadable 64537; free text line2 64546 |
| 3L | 64786 / 64783 | 90190 / 90187 | Tail 66107; request offset 66129; log row3 delete 66161; reject resend 66166; free text line3 66175 |
| 4L | 66355 / 66352 | 91494 / 91491 | Route request 67360; pilot disc 67364; log 67374/67378; STANDBY 67383; request/reject text 67402/67410; free text line4 67418 |
| 5L | 67512 / 67509 | 92508 / 92505 | Select off 68244; LOGON 68259; erase request 68263; log row5 delete 68281; reject 68286; free text line5 68290 |
| 6L | 68410 / 68407 | 93251 / 93248 | All return paths 69495..69564; FANS index vs CMU/DLK origin distinction; reject/verify response return depends on transaction state |
| 1R | 69697 / 69694 | 94341 / 94338 | Route heading 71683; CRZ CLB 71703; log row1 selection 71713; reject weather 71723 |
| 2R | 71830 / 71827 | 96334 / 96331 | VMC 73290; log row2 selection 73300; origin 73310; existing FO AOC entry 97796 must remain intact |
| 3R | 73487 / 73484 | 97846 / 97843 | Alt/speed performance 75015/75025; log row3 selection 75035; destination 75045 |
| 4R | 75182 / 75179 | 99406 / 99403 | Alt/speed/offset weather 76400..76420; log row4 76432; native LOAD 76442; ATC INDEX MONITOR has no implementation |
| 5R | 76549 / 76546 | 100662 / 100659 | Log row5 77185; request SEND 77195; positive final response 77224; negative response 77253 |
| 6R | 77588 / 77585 | 101395 / 101392 | Logon/switch 79130; verify request 79200; erase/confirm log 79208; uplink->log 79221; reject->verify 79225; native free-text SEND 79229 |

| Other entry point | Z35 / LU | Required boundary |
|---|---|---|
| FO CRZ/ATC key | 103304 / 103301 | Preserve classic CRZ; only ATC-key layout + FANS may open FO ATC; stock currently KEY INOP there |
| FO NEXT/PREV | 85324 / 85321; 85205 / 85202 | `act_page2/max_page2`, including logon page2, five-row log, long uplink/verify; no Captain command call |
| FO CLR/DELETE | 85041 / 85038; 85178 / 85175 | Keep native FO message/entry error lifecycle; DELETE sentinel consumed only by accepting field/action |
| FO alpha/numeric keys | 83966..85040 | Already write `entry2`; leave them native, do not spoof lag flags |
| FO MENU/mode keys | 103039 / 103036 and other stock mode commands | Clear FO extension page state at `reset_fmc_pages_fo`, preserve Captain; long MENU FMC-reset is a different lifecycle |
| FO EXEC | 103520 / 103517 | Keep real FO EXEC path for shared MOD route; route-edit code must not pretend `rte*_2` means FO |
| FMC reset | 105255 / 105252 | Calls init directly, not only page reset; both CDU UI contexts must be reset |

`add_fmc_msg(msg, annunciation, seat)` is the existing feedback owner:
seat 0 = Captain, seat 1 = FO. The AOC helper's input-lag heuristic is not
a valid substitute: each lag flag is independently enabled during a frame
(Z35 171668/171679), so both can be 1 before an FO key. Similarly, a temporary
`entry` swap does not reroute the native error queue or its CLR error state.

## Ownership and Lifecycle Matrix

| Owner / state | Current Lua contract / concrete source | Required FO contract / classification | Failure scenario / risk |
|---|---|---|---|
| Session | `atc_logon/mod/state/timer`, target/ref/dest/flight ID, `B738_atc_comm` 124958 | One shared aircraft session, no copy-back of session snapshots; `parity` shared backend | FO logon during Captain's pending facility switch must not replay old target; high |
| Page/nav | Captain `page_atc*`, `act_page`; FO only AOC `_2`; reset 50929/51033; dispatchers inherit `max_page`/`max_page2` at130908/131180, several single-page native ATC renderers do not set it | Separate page flags, return target, explicit page cardinality and clamp on each transition; `custom-extension` | Captain MENU/LEGS cannot close or move FO ATC; long log/detail->single-page must not retain phantom NEXT pages; high |
| Buffer/render | FO dispatcher 131115 swaps only existing page families; all ATC swap/render lines absent/commented | Side-aware renderer adapter, all text layers cleared and FO publisher used; `custom-extension` | Captain ATC flag must not leak into FO AOC; no double rendering/backend rollback; high |
| Shared reader mutations | UPLINK 126817 and VERIFY RSP 127058 write pending eligibility; UPLINK writes parsed direct and NEW status | Viewed status shared intentionally; action eligibility/direct token local to selected message and recalculated at key time; `intentional-fix` prerequisite | Last-rendered CDU changes which response/LOAD the other offers; critical |
| Log selection | `atc_msg_log_cur`, `atc_msg_log_del`, `atc_new_msg_idx`, `atc_resp_state_idx`; wire sequence wraps2000->1 at124973 and TELEX rows may have dn/up0/0 at125838 | Separate selection/confirm; one shared store. Remap every insertion/deletion or invalidate; identity cannot be only MIN/MRN/from because IDs wrap or are zero; `custom-extension` + `intentional-fix` | New poll, repeated text/time/from or reused wire ID must not rebind a cursor/answer/LOAD to another row; critical |
| Store insertion | `atc_msg_shift` 125978 moves arrays, one cursor and pending idx | Preserve row identity across shifts, including locally generated downlinks and telex-to-log paths; `intentional-fix` | FO is verifying UNABLE for A when request B inserts at1; critical |
| Store deletion | `del_msg_log_all` 127194, `del_msg_log` 127235 compact arrays without CDU cursor/confirmation repair | Both seats and pending response/LOAD bindings must resolve same message or cancel safely; no invalid indices; `intentional-fix` | Captain deletes row before FO selection; old index remains within bounds but points to B; critical |
| Confirm lifecycle | `B738_atc_comm` 125149 resets erase confirm whenever Captain log page is closed | Local confirm + store-generation/identity guard, survives FO-only log page; `custom-extension` | FO ERASE then CONFIRM resets between frames, or Captain arms FO's confirmation; high |
| Request drafts | `atc_req_*`, `req_msg[]/n`, due text shared, helpers `add/del_req_msg`126475/126543 | Explicit draft ownership: recommended local immutable verify snapshot + single shared send admission; either isolate draft per CDU or enforce visible edit ownership, never silent mixing; `custom-extension` | FO SEND text differs from its displayed verify after Captain input; high |
| Reject/free text drafts | `uplink_reject_due/txt`, `atc_free_txt1..5`; reset_fmc_pages clears reject and public AOC draft | Per-CDU UI draft/binding or explicit lease; reset only the leaving seat, not transaction; `custom-extension` | Captain page reset erases FO UNABLE weather reason; high |
| Public extension drafts | `cpdlc_patch_page/return/compose_*`, when/report/emergency/voice/request2/loaded fields; module lines5..36 | Seat-explicit public context with return/verify isolation; `custom-extension` | FO opens emergency while Captain report editor is visible; global compose_return sends both back incorrectly; high |
| Response transaction | `atc_resp_state*` commit in B738_atc_comm; native SEND 77224/77253 | One shared non-swapped response transaction, exact message identity/from/MRN and current status validation at send; `intentional-fix` | Two final responses, or second send changes first's pending status/text; critical |
| Downlink send | Native 77195 and public `cpdlc_patch_send`553 set `atc_resp_state=4` and publish log before readiness acceptance | Shared arbitration before any log/status/sequence mutation; drafts retained on refusal; `intentional-fix` | FO report overwrites in-progress Captain response; missing Hoppie still logs successful send; critical |
| Hoppie boundary | All seven send helpers125423..125596 write the same mailbox; automatic ATIS retry and session timeout also call them; poll/read/clear in124958 | Keep one poll/drain/sequence owner; cover every writer including existing AOC, and ordered multi-packet operations; `parity` backend reuse + explicit hardening | AOC weather or timeout callback can overwrite FO/Captain response even without a second manual SEND; actual bridge consumption timing remains `unclear` |
| Server request owner | server_req124586/server_add_req124642 serialize ACARS and CPDLC ATIS/METAR through receive_msg/acars_atis_status, not the CPDLC response lock | Keep queue and receive-state transitions exactly once; send admission must cover both domains without setting a running/timeout state for an unsent item; `intentional-fix` prerequisite | CPDLC serialization alone still loses a weather request or deadlocks its completion; high |
| Callsign publication | B738_atc_comm125340..125357 derives `cpdlc_flt_num` from explicit `atc_flt_num` or `flt_num_x`, then updates HBDR_send_callsign on change/readiness | One shared publisher and existing AUTO/explicit fallback; FO edits affect the same aircraft identity, not a second station; `parity` preservation | Two UI snapshots must not alternate old and new transport callsigns; high |
| Async notifications | add_fmc_msg136323 has real seat0/1 queues; logon failure125169/171/173, terminated/established125699/719 and message/up-link125849/851/966/968 all hard-code seat0 | Explicit per-event notification policy for shared session/new-message events, distinct from initiating-seat-only field errors; `custom-extension` | FO-only logon times out but only Captain receives the warning; FO clears must not remove Captain queue entries; high |
| AOC annunciation boundary | B738DR_acars_message124241..124264 comes from ACARS viewed timestamps | Preserve AOC unread producer; do not substitute it for ATC_NEW/message/session notifications; `parity` preservation | FO reads CPDLC uplink while separate unread AOC message remains correctly announced; medium |
| LOAD/MOD | Native76442; public601; shared `legs_data2/8`, `legs_delete`, `legs_intdir_*`, ACT Route1/2 | Message identity + route generation + real initiating-CDU EXEC/ERASE; preserve shared ACT/MOD semantics; `intentional-fix` | Numerical loaded marker aliases another row after insertion/deletion; FO LOAD affects unreviewed route; critical |
| Busy ownership | 172715/172714 includes AOC and legacy CPDLC, not native page_atc; public hook only custom Captain page | Define CPDLC shared-read vs mutating ownership, preserve native AOC MCDU IN USE admission, avoid treating own page as foreign busy; `custom-extension` | FANS open on both seats but neither owns draft/send; or naive adding flags makes both permanently busy; high |
| Datalink entry/return | dlnk_sel171357/171356 Captain has message-cue/last-page routing; FO only AOC `dl_last2`0..9 at171489 | FO delayed menu completion and explicit new-message entry must be side-local, never steal other CDU screen; `custom-extension` | New message on Captain changes FO DLNK entry page/cursor; high |
| Refresh scheduler | Alternate Captain/FO screen passes 171960..171975; no atomic paired redraw | Revalidate actions at input time; backend must not depend on most recently rendered seat; `intentional-fix` | Both screens show SEND before first press, second press in same update sends duplicate; high |
| Mode/config change | B738_atc_comm124958 resets both seats and transforms messages | Reset FO extension contexts too; keep shared message transformation exactly once; `custom-extension` | FANS->NONE with FO verify open must not leave SEND usable; high |
| Aircraft startup/reload | Initial globals842..914; flight_start170237, page resets170684/85 | Initialize both UI contexts; no second transport/logon; `custom-extension` | Reload must not recover stale FO loaded/verify state; high |
| FMC/long-MENU reset | init2 direct reset166276..166344, command105255 and MENU103039 | Hook actual init boundary, not only page reset; invalidate both drafts/bindings; retain native store retention (array clearing is commented) unless separately changed; `custom-extension` | Session reset with old FO response armed must not answer retained pre-reset row; high |
| End-of-flight | landing_reset132526 saves/restores ordinary pages then calls init2; ATC save/restore commented | Explicit safe ATC exit and local snapshot invalidation; do not restore stale session pages after init; `custom-extension` | Landing reset leaves FO overlay valid while session is reset; high |
| Route/ID changes | ACT Route1/2 sources in126092 and public route helpers; session identity follows native backend | Invalidate route-dependent verify/LOAD when binding changes; ordinary navigation must not log off; `custom-extension` | Change origin/destination/flight ID while FO verify is open; reject stale packet or require reverify; high |
| Existing AOC | Independent `_2` pages and ACARS cursors already implemented; public AOC wrapper Captain-only | Preserve stock AOC; if full public FO support is claimed, add AOC module seat boundary too; `parity` preservation / `custom-extension` | FO AOC error is posted to Captain by existing hard-coded seat0 helper; medium |

Important naming constraint: `atc_ref_icao2` is not automatically an FO field;
`legs_data2`/`legs_data8` are route working images, not CDU seat images.
Blanket suffix-2 conversion would corrupt the ACT/MOD/session contract.

## Confirmed Defects and Prerequisites

| ID / risk | Concrete evidence | Classification and corrected invariant |
|---|---|---|
| F01 / P1 | Z35 77267 / LU 77264: `answer_msg = answer_msg " DUE TO WEATHER"`; public patch does not replace this branch | `intentional-fix` of an existing upstream defect: concatenate rather than call the string; affects Captain already, not caused by FO; matching faulty Lua is not a parity gap |
| F02 / P1 | Public553..578 unconditionally inserts log row and overwrites atc_resp_state4 with only nonempty text/target guards; native77195 likewise lacks key-time busy/readiness admission | `intentional-fix` prerequisite: one shared accepted submission before sequence/store/transaction mutation; no lost pending response |
| F03 / P1 | UPLINK/VERIFY renders write global action metadata; second renderer can overwrite it; reset_fmc_pages also clears it | `intentional-fix` prerequisite for dual-CDU: local presentation metadata, key-time status/from/MRN validation; shared viewed transition preserved |
| F04 / P1 | atc_msg_shift only repairs one cursor and response idx; deletes compact without reference repair; public loaded_msg is a raw slot | `intentional-fix` prerequisite: stable row identity/rebinding for both cursor/draft/response/LOAD chains; bounds checks alone cannot detect an aliased row |
| F05 / P1 | Native FANS omitted from dlnk_in_use; FO log not included in confirm lifetime gate | `custom-extension` + `intentional-fix`: explicit local UI/edit ownership and confirm scope; do not just sum native flags |
| F06 / P2 | Public AOC seat detection10; public field errors use seat0; both input lags may be1 | `custom-extension`: explicit invoking seat, independent entry/error/CLR state; helper existence is not FO support |
| F07 / P2 | Speed renderer126413 has ALT header; MONITOR/ADS prompts have no handlers | Header `intentional-fix` optional; unsupported functions `obsolete-upstream-path`, not a FO implementation target; no false functional claim |
| F08 / P1 for FO target | Async logon/session/uplink notifications always pass seat0 to add_fmc_msg; AOC unread is a different producer | `custom-extension`: define both-CDU shared-event visibility and independent acknowledgement/CLR queues; do not confuse it with local input errors or run the parser twice |
| F09 / P1 | Captain6R message79544 precedes a second identical `page_dl_cpdlc_message==1` branch79592 containing DLK STANDBY; first branch shadows second; existing public patch does not change that dispatch | `intentional-fix` of an existing upstream defect against displayed DLK STANDBY contract; do not copy unreachable code into FO |
| F10 / P1 | Legacy ATC LOG5L68352 uses row offset2 for DELETE but offset5 for selecting the displayed fifth row | `intentional-fix` of an existing upstream defect: same selected row for delete and open, on both CDUs and every page |
| F11 / P2 | DLK direct options79414 gates VERIFY only on `atc_req_rte_id`; renderer127695 has type2/3/4 eligibility and builder127783 supports waypoint/navaid/airport | `intentional-fix` of an existing upstream defect: validation/snapshot/build must use selected request type, not stale waypoint |
| F12 / P2 | Public AOC module111..135 converts DELETE to empty value then calls target_valid29..32, which requires length>=1; station clearing is rejected, text clearing succeeds | Existing `custom-extension` defect; corrected behavior is an `intentional-fix`: allow clearing the target draft, keep SEND disabled until target valid, do not allow transmission to an empty station |
| F13 / P1 | DLK DEPART6R Z35 79489 / LU79486 concatenates `use_des_icao/use_ref_icao`, neither bound in that branch; similarly named locals at77431 belong to a different5R branch | `intentional-fix` of upstream source-proved nil-concatenation path: build from the effective route/override/gate snapshot and preserve displayed/accepted text identity; no successful transport claim before builder completes |
| F14 / P2 | DLK TERMINATE6R79371 sets state0/mod placeholder/logoff timer and calls terminate_cpdlc125682, which only cleans/posts FMC notifications; no send_cpdlc_direct(LOGOFF); other logoff paths68254/68389/71742 explicitly send | `intentional-fix`: define remote LOGOFF plus local state/notification transition as one ordered accepted operation, with old target captured before mutation; the helper itself is not a session-clear owner |
| F15 / P2 | VERIFY RESPONSE127062 always renders UNABLE; AN response SEND77257 uses NEGATIVE | `intentional-fix`: derive verified and submitted response text from the same message-bound response choice; display may not promise a different packet |
| F16 / P2 | CMU reqmenu/req/verify129645/129673/129844 render newest-AOC-message6R prompts; neither native6R nor public hook has their corresponding action | `intentional-fix`: explicitly repair all three dangling prompts with side-aware cursor/viewed/return handlers or disable the prompts; current native handoff does not exist |

F01 is a source-proved Lua runtime-error path, NOT a measured simulator
crash. F02-F05 are source-proved shared-state hazards with falsifiable
interleaving scenarios, NOT claims that a released FO implementation already
exhibits them. No FO implementation exists yet. The bridge overwrite outcome
itself remains unproved outside the Lua contract.
F09-F11 are existing Captain legacy defects, not consequences of adding FO.
Their preservation as known bugs is not a valid complete-FO target; fixes
must be deliberate and independently reviewed, not silent copies or hidden
incidental edits in a second-CDU patch.
F13 is also a source-proved error path, not a measured simulator crash.
F14-F16 are source-observable missing/mismatched side effects. These findings
do not establish the external bridge's acknowledgment or delivery behavior.

## Shared Send Writer Inventory

All below publish the same `to/type/packet` datarefs. There is no independent
second-CDU transport. A lock solely around public SEND or `atc_resp_state`
is incomplete. The full caller set is included so the implementation must
choose a coherent admission and release contract after bridge evidence.

| Writer / Z35 | Callers and state that must be preserved | Required invariant |
|---|---|---|
| send_cpdlc125423 | Native request SEND77222/77564/79454, public553; sequence and new downlink row | Accepted immutable row/target/type/packet snapshot; no side effects on refusal |
| send_cpdlc_direct125456 | FANS/CMU/DLK response paths67400/67487/77251/77291/77349/77377/77411; session logon/logoff/manual switch; timeout125167 | Response identity and exactly-once final status, plus automatic session traffic covered by same owner |
| send_cpdlc_to125492 | Explicit-target helper, no current Lua callsite found | Preserve API/target contract; it must not bypass the common mailbox if called |
| send_telex125525 | Native free text79352, PREDEP77503/79516, public AOC/direct station | Explicit target independent of active logon; retain draft and no false SENT on rejected admission |
| send_ivao_atis125537 | atc_atis_req124667, acars_atis_req124733, poll-derived retry125055 | Snapshot inforeq/SERVER/ICAO option; not gated solely on CPDLC response lock |
| send_vatsim_atis125568 | atc_atis_req124664, acars_atis_req124726, poll-derived retry125053 | Same single mailbox, keep arrival/departure choice and shared receive_msg routing |
| send_metar125596 | acars_metar_req124683/124694/124705, server queue | Multi-ICAO progression/readiness/timeout tied to accepted publication, not just page state |
| Ordered facility change79151..79161 and77316..77326/79185..79195 | First LOGOFF old facility, then session target changes and REQUEST LOGON new facility within one native key handler | One accepted operation may contain TWO ordered packets; capture each target/callsign at its own operation boundary, never delay-resolve old target through new global session |
| Automatic callback traffic124958/125053/125055/125167 | Poll parsing can trigger ATIS follow-up; session timeout emits LOGOFF | Automatic traffic must neither overwrite a crew packet nor be silently discarded by a busy UI lock; exact queue/ack release remains external-evidence-dependent |

Backend-only consistency is not seat-specific: old target/callsign, station,
type, packet, row identity, response and timeout ownership must stay coherent
even when both CDUs are idle and a native server request is running.

## Recommended Implementation Boundary

Use the existing page/render/helper logic with a small explicit per-CDU UI
adapter. Keep the session, message arrays, shared response transaction,
sequence, Hoppie polling and ACT/MOD route owners single. Do not fork the
transport, copy a second message store or invoke the complete Captain LSK
commands under a fake entry/lag context.

The adapter must enumerate what it temporarily exposes to a shared renderer
and what is intentionally committed afterward. Saving/restoring all globals
is wrong: it would undo viewed/status transitions and backend updates. Saving
too little is also wrong: it leaks action eligibility, cursor and page flags.
Prefer calling shared leaf functions with an explicit seat over replaying a
Captain command. Existing font/publisher infrastructure is reusable unchanged.

Two draft policies are feasible but must not be mixed implicitly:
independent per-CDU drafts with immutable verify snapshots; or one shared
draft with a visible edit owner and read-only access from the other seat.
Recommendation for the full independent-FO target: independent local drafts,
one serialized shared send/response owner. Exact Boeing/airline behavior for
simultaneous editing has not been established by OEM evidence; this is a
documented simulator-design decision, not a realism claim. An exclusive-only
FO access mode is smaller but must be described as restricted dual access,
not independent simultaneous support.

## Atomic Patch Series (Proposal Only)

All steps require a separate implementation GO after this analysis; none is
performed here. Each step needs independent actual-diff review. No step by
itself closes FO support.
Each behavior patch must close its own input/producer/state/mutation/render/
reset chain immediately. Later integration review is not permission to leave
store deletions, reset invalidation or transport release knowingly unfinished.

| Order | Files / planned delta | Target and dependency |
|---|---|---|
| A1: existing leaf defects | Narrow additive owned replacements; generator/manifest/ownership declarations; old unrelated blocks byte-identical | F01 WEATHER; F09 DLK STANDBY; F10 row5 deletion; F11 direct type; F12 AOC DELETE; F13 PREDEP effective fields; F15 response verify text; F16 footer handler/disable decision; separate reviews for independent owners |
| A2: send ownership | Additive common admission/transaction adapter, all seven send helpers and manual/automatic caller state handoffs in the writer inventory | F02/F14; accepted operation may contain ordered LOGOFF+LOGON packets; include ATIS/METAR, AOC and timeout/poll callbacks; no sequence/log/request/response mutation on refusal, complete release/failure/reset paths; bridge acceptance evidence required before exact choice |
| A3: store/action ownership | Additive stable-identity bindings or equivalent total remapping, every insert/delete/erase/reset hook and key-time action resolver | F03/F04; both cursors, verification, pending response and LOAD bindings preserved or invalidated safely; preserve viewed transitions and existing public fixes |
| B: FO native UI | New `src/cpdlc_fo_module.lua`; new marked FO 12-LSK hooks, ATC-key entry, renderer and FO/page/init lifecycle hooks; matching new JSON payloads | All 13 native FANS page families, both LOGON pages, FO entry/error queues/async notifications/pagination/returns; preserve classic CRZ and all unrelated keys |
| B2: CMU/DLK native UI | Additive FO mode/page/handler adapters, independent draft/snapshot/return/cursor and lifecycle hooks | Every live row and key in the legacy inventory; consume A1 fixes; shared ATIS/PREDEP owner safe handoff; stock inert paths remain explicit; required for full all-mode FO closure |
| C: public pages | New additive seat adapters for existing FANS-page and AOC modules, not silent edits to old installed module content | All 6 custom compose/report/emergency/voice pages, own draft/verify/return state; CMU request page2, common LOAD and AOC FREE TEXT, with complete native chains from B/B2 |
| D: cross-module integration closure | Review the actual combined source and hooks after A/B/B2/C, not a deferred first implementation of their lifecycle obligations | Poll insertion, any deletion, status changes, two answers, send failure, EXEC/ERASE and all reset boundaries closed on final source; any new defect is fixed in its owning atomic patch, not papered over by integration-only guards |
| E: packaging and validation definitions | `tools/make_patch_payloads.py`, `package-manifest.json`, `standalone-ownership.json`, tests and runtime/source docs | New marked payloads in both manifest views; unique ownership namespace; additive update from1.1/1.2/1.2.1; Toolkit and standalone uninstall contracts; source/result fingerprints |

Scope stop: do not modify reference Lua, Hoppie plugin, tablet, XPL,
aircraft assets or private C++ files. No broad datalink redesign is needed by
the evidence. CMU/DLK dual-CDU support is a required separately enumerated
part of the full mode matrix, not an incidental consequence of FANS support.
If the delivered feature is FANS-only, NONE/ATN must keep existing behavior
and documentation must state that narrower release scope explicitly.

## Validation Matrix (NOT Executed)

Run all cases on newly patched copies derived from untouched Z35 and LU
baselines plus additive-upgrade fixtures, and preserve both CDU snapshots
plus shared store/packet traces. Never modify the reference Lua files.
Unit stubs alone cannot prove renderer scheduling or bridge acceptance.

| ID | Scenario / interleaving | Required observation |
|---|---|---|
| V01 | Both hardware layouts; FO DLNK->ATC and physical ATC-key variant; empty, text, DELETE entry | Correct logon/uplink/log/index; classic CRZ unchanged; input preserved; correct FO key phase/lag/release |
| V02 | Both CDUs open different pages, change NEXT/PREV independently, RETURN to each origin; long log/detail->single-page | All text layers/headers/page counts/prompts match Captain reference with explicit valid cardinality; no wrong publisher, phantom pages or page leakage |
| V03 | For every field/key in the page matrix: empty/valid/invalid/too-long/DELETE; copy only where the reference supports it; logged out; no comm | Local entry consumption and error/CLR state; inert STEP AT/ADS/MONITOR stays explicit; no hidden dispatch to unrelated stock handler; no unauthorized send |
| V04 | FO logon, timeout/fail/accepted/established, facility modification, select-off/terminate and re-logon while Captain navigates | One session state machine; expected packet set exactly once in order, notably LOGOFF(old)+LOGON(new) for facility switch; both views consistent, no duplicate poll/sequence |
| V05 | Different message details on both seats; alternate render order and delayed screen refresh | Local cursor/eligibility/direct token, shared viewed status; response goes to correct origin/MRN |
| V06 | NEW/OPEN/OLD/standby/final/unsupported uplinks; all response classes; WEATHER reject | Correct final text/status; no string-call error; one final response, STANDBY intermediate preserved |
| V07 | New poll/downlink insert while FO detail/reject/verify/LOAD is open; repeat several times before key press | Same message stays selected/bound; no index alias, stale answer or loaded marker |
| V08 | Delete row before/at/after the other cursor; erase eligible rows; empty store; delete during pending response | Repair or safe cancellation of all references; pagination clamped; open/pending rules preserved; no out-of-bounds read |
| V09 | FO-only ATC LOG, ERASE then next frame CONFIRM; Captain log simultaneously; insertion between presses | Confirmation is local and invalidated by relevant store changes; never inherited by other seat |
| V10 | Two verify snapshots; Captain changes request, FO SEND; both press SEND between screen updates | Sent text equals accepted snapshot; one shared send owner; no overwritten transaction or phantom log success |
| V11 | FO report/AOC free text while Captain response is in progress; missing/disabled Hoppie, failed submission/retry | Admission before mutation; draft retained; shared pending response unchanged; known transport acceptance explicitly observed |
| V12 | FO LOAD to ACT Route1/2 on ground/in flight; other CDU uses alternate LEGS selection; EXEC/ERASE from either permitted seat | Correct shared MOD/EXEC/route generation; no double LOAD or wrong-row LOADED; no automatic WILCO |
| V13 | Every public custom page: input, compose, send, return; emergency cancel; route missing; long verify | Seat-local drafts/return/pagination; preserved public packet text/response attributes and intentional fixes |
| V14 | FO/Captain AOC weather/messages/flightlog/sensors/FMC COMM with opposite CDU ATC; MCDU IN USE admission | Stock AOC unaffected, no overlay leakage or cross-seat field/error consumption |
| V15 | CPDLC NONE/ATN B1/FANS, all CMU layouts, Hoppie readiness on/off during session/verify | Supported-mode matrix explicit; no fake FO CMU page2 without native chain; safe exit/reset on mode changes |
| V16 | Aircraft startup/reload, cold-and-dark, FMC reset, long MENU reset, end-of-flight reset | Both new UI contexts invalidated at actual owner; native session/store retention semantics preserved deliberately |
| V17 | Change flight number/origin/destination/ACT route with FO verify open; reconnect/re-logon; sequence2000->1; two TELEX rows with zero wire IDs and repeated text/time/from | Route/session-bound drafts require reverify; no stale destination/session send or message-identity collision across reused/zero wire IDs |
| V18 | Fresh/install/verify/repeat/uninstall; upgrade1.1/1.2/1.2.1; both ownership methods; unrelated modifications | Exact old marker retention, new marker declarations, no unknown/duplicate blocks; CRLF and backups preserved; no real aircraft touched by automated fixtures |
| V19 | FO-only logon fails/times out/establishes; new ATC uplink while Captain is on unrelated page; independent CLR with unread AOC | Correct shared-event visibility and independent FMC error acknowledgement; no duplicate ingestion, no loss of AOC unread annunciation |
| V20 | Every legacy page/key in the mode inventory on both CMU layouts and both baselines | Correct layers/fields/formatter, empty/valid/invalid/DELETE and local errors; no accidental native fallback; inert labels stay inactive and explicit |
| V21 | DLK STANDBY, fifth-row log DELETE on pages1/2, waypoint/navaid/airport direct with clean and stale competing drafts | F09/F10/F11 closed on both seats; no unreachable action, wrong-row mutation or stale-type verify gate |
| V22 | Captain DEPART open with FO no-page, ordinary page or own request; FO ATIS/PREDEP with explicit/AUTO effective fields; all three dangling CMU AOC footers with concurrent Captain AOC | No global DEPART leakage or nil builder; correct initiating-seat draft/return/ACARS cursor; footer repair/disable is deliberate, not claimed stock behavior; single backend request and matching accepted fields/packet |
| V23 | AOC station empty/valid/invalid/too-long/DELETE/empty-copy on each seat; DELETE after verify and re-enter | Draft target clears only on invoking CDU; VERIFY/SEND disabled when empty; no empty-target packet; no Captain/FO scratchpad/error mix |
| V24 | Manual FO response while server queue sends ATIS/METAR, poll callback issues ATIS retry, or session timeout emits LOGOFF; both seats idle/active variants | Every writer admitted, ordered and delivered without mailbox overwrite; native request/receive/timeout states match the accepted packet, no deadlock/drop/phantom SENT |
| V25 | Every FANS response class in reject/verify, including AN and WEATHER, with alternating Captain/FO renders | Verified text, packet and committed log response agree; NEGATIVE vs UNABLE correct; no stale class or string-call path |

## Open Questions and Evidence Limits

- Transport readiness is not a proven per-submission acknowledgment; actual
  Hoppie Bridge acceptance/queue timing must be established before choosing a
  precise send-admission release condition. No plugin modification is implied.
- Dual-CDU independent-draft behavior is the recommended simulator contract,
  not verified airline/OEM configuration. A restricted edit-owner variant is
  possible but must be approved and labeled accordingly.
- A FANS-only FO release does not provide complete FO ATN/CMU/DLK or ADS/
  MONITOR support. The matrix lists those prerequisites and preservation cases
  rather than silently making a full-mode support claim.
- No tests, syntax run, simulator reproduction or flight acceptance occurred.
  This is source-backed analysis with completed independent final review.

## Independent Review

Reviewer: Erdos, agent `01a231bf-d903-78d1-ba19-303767f0e002`, read-only,
same supported baseline sources, date 2026-12-01. No reviewer writes/tests.

| Round | Review result | Resolution |
|---|---|---|
| Initial owner-chain challenge | Confirmed global renderer mutation, store index aliasing, send-state overwrite, busy/confirm ownership, AOC seat inference and WEATHER concatenation | Explicit local UI vs shared session/store/transaction boundary, F01..F08 and V01..V19 |
| Full matrix review | Requested changes: include all ATIS/METAR/automatic mailbox writers; preserve ordered facility LOGOFF+LOGON; add broken PREDEP locals; correct TERMINATE/helper claim; mark dangling CMU AOC footers, UNABLE/NEGATIVE mismatch and inert SELECT ON/NEXT; cover wire wrap/TELEX zero IDs | All incorporated in writer inventory, F13..F16, corrected page rows, A2, V04/V17/V22/V24/V25. Reviewer also confirmed all23 mode rows, 12 legacy-key indices, DEPART leak/LINK-STATUS exception, and AOC DELETE F12 |
| Final re-review | No material analysis blockers. Full-scope analysis recommendation accepted. F14 caller vs notification-helper distinction confirmed on both baselines; all9 source-freeze hashes independently matched | Analysis reviewed; no implementation approval, no source changes or tests |

The reviewer accepted an explicit per-CDU draft/render/input adapter with one
shared backend, not Captain-command spoofing. Actual-diff review is required
again for every later behavioral patch and for the final combined snapshot.
External bridge acceptance remains a disclosed prerequisite before choosing
the exact A2 algorithm; review acceptance does not resolve it by assumption.

## Closure Status

| Surface | Analysis status | Implementation / validation status |
|---|---|---|
| FANS native pages, all12 LSK boundaries and physical/navigation keys | Inventoried, source-backed, independently reviewed | FO implementation absent; no tests |
| CMU/DLK pages, all12 legacy-key indices and dormant paths | Inventoried across both baselines, independently reviewed | FO implementation absent; existing defects explicitly listed |
| Public custom pages, CMU page2, LOAD and AOC FREE TEXT | Complete public feature surface included and reviewed | Captain-only source unchanged; FO adapters absent |
| Session/store/response/route ownership and reset/config transitions | Owner chains and falsifiable interleavings documented/reviewed | Required atomic patches not implemented |
| Hoppie send surface | All7 helper writers plus automatic callbacks and multi-packet operations inventoried/reviewed | Exact external acceptance/queue release contract still unclear; must resolve before A2 implementation |
| Packaging/upgrades/uninstall | Additive module boundaries and existing candidate freeze recorded | New FO payloads not generated; installation validation not run |
| Validation | V01..V25 specified, including both baselines/layouts/CDUs | All NOT EXECUTED; no syntax, dry or simulator proof |

Verdict: full requested public FO-support surface has a reviewed source
analysis and implementation plan. FO support itself remains OPEN and is not
implemented or runtime-verified. There is no claim of complete functional
parity, OEM dual-edit behavior, delivery correctness or feature completion.

## Source Freeze and Actions

Only this evidence document was created/edited in the analysis turn.
The existing dirty Captain-routing candidate and tests were not modified.
The following before/after SHA-256 values match (paths relative to public
repository root); reference Lua hashes in the reference table also match.

| File | Unchanged SHA-256 |
|---|---|
| src/cpdlc_atc_entry_module.lua | 61ea1dac62ea15e022c4ac4fd82ab75daf2b16c52e0e9df79638e03108906f51 |
| src/cpdlc_patch_module.lua | 1e57835261ba118805339f7cba834e2012efd52a7c10eebc38c9e4d143f43b54 |
| src/cpdlc_aoc_free_text_module.lua | e3758fe35bc269e5cc373022c7255e9743f0648ca75026fd95fb64d76451cb15 |
| package-manifest.json | 042c6acc3b12ec7217b962fb90dc785fafe4819f5f81be8be55eb2a7eda47e77 |
| standalone-ownership.json | 7191b750afc6e32baeaf41736301fca736a0a9daeaf17c562155e58f82f8bf5e |
| tools/make_patch_payloads.py | 3bae35d5c6ba3db76fe14f82f292126f62ceed83a86fa88375a9a9516c6a1cc9 |
| tests/test_atc_entry.py | 3497b9f7ff152e722eb837391e1751cbc2fa45ea81d2a2f725c17189d16da166 |
| tests/test_package.py | 6369197e5104b3db6aabd9b5363032fff7f078a9786376cd71ba948315c1dd5a |
| tests/test_installer.py | 39b270a44f3638b07a56e731098b9537b55a16758fd3af45942b78ee52044f03 |

Read-only source inspection/comparison, hashing and Git status/diff checks
only. `git diff --check` passes for the existing tracked candidate; it is not
a Lua syntax check or behavioral test and does not check this untracked file.
No Lua execution, unit/dry/runtime test, build, deploy, publication, commit,
reference modification or Git-topology action occurred. Private C++ source
was not changed. All validation rows remain NOT EXECUTED.
