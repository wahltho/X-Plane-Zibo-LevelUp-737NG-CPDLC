# Public FO/Dual-CDU Extension: Regression Audit

Date: 2026-12-06. Status: static regression audit, independent source review
and focused dry tests complete. Five additional confirmed regressions fixed.
Simulator/live-provider and fresh current-package MTK validation remain open.

## Scope And Gates

Entire public FO/Dual-CDU extension, including source extraction, page contexts,
rendering, handlers, shared store/session, transport ownership, startup, reset,
reload and reconnect. Compare to the pre-extension 1.2.0 predecessor, current
original Zibo .35 and LevelUp 2.S1.50; .51C shares the .35 FMS fingerprint.
Lua is a regression reference, not a reason to preserve unsafe behavior.
Independent review and focused dry tests are authorized. Bug fixes have standing
source approval. No release, deploy, plugin build, commit or Git-topology action.
C++ cross-check findings go to existing port-review chat
`01a24a1f-c00c-7112-8180-d04127553409`; no competing C++ writes here.

Canonical public checkout: `/Users/wahltho/Documents/Projects/X-Plane-Zibo-LevelUp-737NG-CPDLC`,
`main`, initial HEAD `866ed808d37f62e622d0745ac04c239b4d1fdd5c`.
The initial dirty 1.3.2 candidate is our preceding callsign fix, retained intact.
Its evidence is `2026-12-06-no-comm-callsign.md`. No candidate archive is released.

## Reference Manifest

| Input | SHA-256 / commit | Purpose |
| --- | --- | --- |
| Zibo .35 FMS | `ff313b0e88c62845ad1c4a2b1f4bd599f57d8799e8d6707bfc10a3369fd63a8e` | Current stock behavior |
| LevelUp 2.S1.50 FMS | `757057120c2953a9cdefbfebcd593bdb4fd9636721328fb1ce6d6550f8f49384` | Other supported native contract |
| LevelUp 2.S1.51C FMS | Same as Zibo .35 | Additional startup/install variant |
| Public 1.2.0 | `385e8501765f7b61f03cd2d0ead8e343844d6dce` (`a3b208c^`) | Last pre-Dual-CDU behavior |
| Public 1.3.0 | `a3b208c` | FO extension introduction |
| Public 1.3.1 | `866ed80` | XLua namespace registration correction |
| Initial 1.3.2 shared source | `1a143e5a7419993c751197760e88f7460fa4d70c03363aee062f4e0179a8d4e1` | Callsign candidate before this audit |

## Surface And Closure Matrix

Each row covers inputs, owning state/producer, mutations, consumers and lifecycle.
Detailed page/handler inventory and native reference locations follow below.
An OPEN row is not a parity or closure assertion.

| ID / Surface | Native Lua / predecessor contract | Extension owner / inputs / state / effects | Captain/FO | Classification / risk | Concrete acceptance scenario / status |
| --- | --- | --- | --- | --- | --- |
| L01 XLua registration/load | SDK namespace must finish loading before flight_start | shared raw_table; native recipe configuration; UI boot | One aircraft owner, two contexts | OPEN / high | Original and optimized init; real stock load; first callback; deferred boot |
| L02 Local native extraction | Local installed FMS and dependency hashes; no OEM bodies shipped | dual_native.lua + codegen selectors/deltas; prepare_native | Same extracted methods, different environments | OPEN / high | Supported stock, local drift, missing file/dependency, reload |
| P01 Pages/render | All Captain ACARS/ATC/FANS/ATN pages, each field and display layer | dual_ui.make_context/draw/render; D.pages/native_pages | Independent flags, scratchpads, pagination, return paths | OPEN / high | Every page on both CDUs; alternate renders do not contaminate frames |
| P02 Keys/navigation | 12 LSK/RSK + NEXT/PREV + physical ATC + page reset per seat | installed hooks -> D.lsk/navigation/physical_atc/page_reset | Both actual command entry points | OPEN / high | Valid/invalid/empty/DELETE and non-datalink fall-through |
| P03 Draft/verify | Request text must match last verified message | context drafts/revision/verify snapshot; route binding | Separate drafts, shared session invalidates both | OPEN / high | Interleaved edit, route change, stale SEND, no scratchpad loss |
| S01 Logon/session | Native states 0..5 and callbacks; timer starts after publish | shared identity/generation/logon; manual transaction | Shared session, seat-local entry and annunciation | OPEN / high | Cold logon; blocked mailbox; facility replacement; reset |
| S02 Responses | Response class/origin/MRN/session match; one final response | response owner + stable message ID; packet builder | Both may view; only admitted response owns timer | OPEN / high | Concurrent response, STANDBY/final, incoming shift, logoff |
| S03 Store/cursors | Native parallel arrays; shift/delete/status side effects | install_store, stable IDs/indexes, changed_store | Shared store, independent selection/load/delete confirm | OPEN / high | Shift on other CDU; delete selected/earlier row; replacement |
| A01 ACARS/AOC | Native server queue and SIM/network distinction | callbacks/weather/server_jobs; AOC private draft | Shared backend, independent UI | OPEN / high | Overlap, timeout, SIM offline, reconnect, request cancellation |
| T01 Outbox/admission | Single HBDR mailbox; takeover is not delivery ACK | submit/manual/FIFO/published; callsign-bound envelope | Shared publisher, rollback per initiating seat | OPEN / high | Queue full; rollback; partial clear; unknown tuple; reconnect |
| T02 Callsign/bootstrap | Bridge needs identity before comm_ready | sync_callsign before/after tick; ready gates only actual SEND | Shared aircraft identity | intentional-fix / prior P1 fixed candidate | Prior cold/partial/takeover/identity scenarios retained; lifecycle expansion OPEN |
| T03 Inbound/protocol | Native parser controls/status and routing | dual_protocol wrappers + native parse_cpdlc | Stable IDs, shared session, both warnings | OPEN / high | Duplicate/unknown controls, queue drain, old facility response |
| R01 Native FMC INIT | B738_init2 replaces store, drafts, route/session inputs | INIT hook reset_all currently at function entry | Must not preserve old draft/ID/verify on either side | OPEN / high | Execute actual native init twice, then both displays/keys |
| R02 Reload/flight lifecycle | New Lua namespace versus same-environment FMC reset | booted/installed caches; flight_start and after_physics dispatch | No stale per-seat context or callbacks | OPEN / high | Cold first start, fresh namespace reload, repeated init, landing reset |
| R03 Reconnect/config | Bridge ready/comm transitions, unchanged callsign, CPDLC/CMU changes | identity, generations, queue/retry/session and sync_callsign | Shared session, independent pages | OPEN / high | ready/comm 0->1; same/different callsign; disable/enable; stale requests |
| I01 Packaging/migration | 1.3.0/1.3.1 marked predecessors; unrelated bytes preserved | generator/payloads/manifest/patchlib | Same public installer for both aircraft families | OPEN / high | Install/update/reapply/restore/uninstall, exact predecessors and drift rejection |

## Independent Review

Read-only reviewer Chandrasekhar (`01a24a39-d98a-71e3-b425-be811aad56b7`)
owns page/handler/native/protocol audit while parent audits shared lifecycle.
No reviewer writes or test executions. Final holistic source review completed;
its findings and remaining validation gates are recorded below.

## Test Fidelity

Existing dual scenarios load installed functions and hooks, but seed initial
weather/store literals and usually an established session. Existing whole-FMS
SDK-boundary startup tests load the real FMS through original/optimized XLua init,
but do not call flight_start or flight callbacks. Neither is simulator proof.
This audit must exercise actual native reset and startup transitions where the
available SDK fixture supports them; any remaining boundary is explicit.

## Findings, Patch Scope, Results

### R01: Stale LOGOFF Retry Across Same-Facility Re-Logon

Severity P1, `confirmed-parity-gap`, introduced by the extension's deferred
control retry. Reviewer Turing (`01a24a3f-0b21-70d2-9ce2-88d8279d5404`).
Stock .35 `B738_atc_comm` 125160..125180 expires logon without such a deferred
retry. Public shared source initial lines 288/295/650/739 admit a new attempt
without an identity-string change, leaving the old automatic `logoff_retry`.

Reproducer executes the actual installed tick and Captain/FO command hook:
publish REQUEST LOGON, enter state2, disconnect until timeout, reach state0,
reconnect and press LOGON to the same facility before the next automatic tick.
The old LOGOFF retry survives and would follow the new REQUEST LOGON.
Both stock baselines failed at the first incorrect state, assertion
`old LOGOFF retry must not survive new attempt` (10.133 s, 2 failures).
Pre-patch shared hash is the initial 1.3.2 hash in the reference manifest.

Target invariant: successful admission of a new logon attempt retires all old
unpublished control work, even with unchanged callsign/facility. Failed commit
retains the preceding owner and retry. Published mailbox tuples are never
overwritten or re-labelled. All newly accepted switch packets remain ordered.
Implemented scope: `src/cpdlc_dual_shared.lua:266` targeted attempt retirement
on direct admission and successful manual commit; generated shared payload and
manifest; direct/UI/rollback and independent AOC/weather preservation tests.
Pre-patch review rejected a full `reset_shared`/generation reset: that would
discard unrelated admitted AOC and weather work. The accepted implementation
removes only old unpublished CPDLC envelopes, aborts their log rows, clears old
LOGOFF retry, cancels only a CPDLC response owner, and invalidates both VERIFY
contexts. It preserves generation, AOC response ownership and weather jobs.
Manual transaction failure returns before retirement. The current new logon
and an entire successful switch batch remain publishable in their original order.

### R02: LOGON ACCEPTED Before Current Attempt Publication

P1, `confirmed-parity-gap`. `src/cpdlc_dual_protocol.lua:108` previously
accepted the selected facility's control in native phase1 or phase2 without
requiring the shared publisher's attempt owner. Stock .35 `parse_cpdlc`125729,
control125917, is the regression reference, but native permissiveness is not a reason
to accept a response to an unsent new attempt. The extension adds a FIFO that
makes this a reachable new lifecycle boundary.

Actual UI scenario: hold an unknown external mailbox tuple; submit LOGON on
either CDU; inject a delayed same-facility ACCEPTED before the new LOGON can
publish. Both baselines wrongly returned true before the fix. First assertion:
`unpublished attempt cannot accept delayed previous-session control`.
The protocol control now requires `D.logon`, its actual `published` flag,
current generation and normalized target matching the selected sender.
It does not infer a delivery ACK. Positive cases use actual publication and
native states1 and2; missing owner, old generation, wrong owner target and wrong
sender remain rejected. Published accepted attempts still establish normally.
The wire protocol has no per-attempt nonce: an old same-facility response after
actual new publication cannot be distinguished conclusively; no stronger claim.

### R03: Own VERIFY Free-Text Edit/DELETE Invalidates Itself

P2, `confirmed-parity-gap`. Stock .35 67402..67410 allows 4L free text and
`>DELETE` while on FANS REQUEST VERIFY. Public UI draft mutation tracking
marked that same snapshot dirty but refreshed only when the VERIFY kind changed.
Thus a valid own edit left stale visible content and a permanently blocked SEND.
Both stocks failed `successful own VERIFY edit must refresh snapshot`.

`src/cpdlc_dual_ui.lua:550` captures whether the current snapshot was valid
AFTER drawing/reconciling shared identity, then refreshes only if this actual
4L handler changes `req_ver_due_txt`. Empty/identical inputs do not grant a new
snapshot. A destination change, reference-ICAO reconciliation during draw, or
draft ABA mutation cannot be laundered by the edit. Positive tests assert the
actual packet, facility, CPDLC type and exactly one consumed sequence for both
edit and DELETE; checking only absence of old text would be insufficient.

### R04: Returning To A VERIFY Page Without A Snapshot

P2, `confirmed-parity-gap`. `page_reset` deliberately clears a snapshot;
native `dlnk_sel` restores `dl_last`22/33, including legacy VERIFY pages.
The restored page then has no snapshot, so every SEND is correctly refused,
but there was no usable editor handoff. Both stocks failed the actual delayed
selection scenario: `unverified restored page redirects to editor` (expected0,
actual1 for the VERIFY flag).

`src/cpdlc_dual_ui.lua:439` now redirects an actual completed restoration
without a snapshot to its correct request editor, first page, with local
REVERIFY. It preserves the draft instead of invoking destructive native RETURN
handlers, and does not silently re-approve cached text. Tests use actual CMU
altitude and DLK speed input/VERIFY, leave through the installed page reset,
return via installed delayed DLNK selection, and complete VERIFY then SEND
again on both CDUs. The other CDU's page stays unchanged.

### R05: NEXT/PREV Does Not Wrap

P2, `confirmed-parity-gap`. Native .35 PREV80236 and NEXT80352 wrap the first
page to last and last to first. The dual navigation adapter instead clamped
the proposed page. Both stocks failed `PREV from first wraps to last` (2 vs1).
`src/cpdlc_dual_ui.lua:591` draws/clamps current pagination first, then uses
seat-local modulo wrapping. Both command hooks are exercised for two-page
LOGON, one-page DLNK and a log shrunk while on its previous last page.

### Pre-Patch Evidence And Atomic Changes

R01 had two failing stock scenarios (10.133 s); R02..R05 had eight failing
stock scenarios (12.563 s). No product changes were made between those red
probes and their independent source/owner-chain reviews. Expanded controls
then passed on both stocks (`regression-controls.log`, 28.058 s). Tests were
strengthened further after the final review; final run results are below.

Atomic source groups, implemented in the existing dirty candidate without a
commit: (1) shared attempt retirement; (2) protocol publication admission;
(3) valid own VERIFY refresh; (4) safe VERIFY restoration; (5) native page wrap.
Derived changes: shared/UI/protocol payloads, manifest fingerprints and exact
published UI/protocol predecessor hashes in the existing generator. Existing
native extraction recipes, ownership marker namespaces and OEM references are
unchanged. No interim unreleased dirty candidate is advertised as a published
upgrade predecessor. The previous callsign fix and intentional response/PDC,
departure clearance and direct-load safeguards are preserved.

### Completed Probes Before Product Changes

- Actual installed native `B738_init2()` before boot and after both CDUs were
  used: four configurations (NONE/ATN/FANS-CMU1/FANS-CMU2), both baselines.
- Biuti/YAL takeover-model disconnect/reconnect, occupied mailbox, retained
  FIFO, unchanged and changed callsign: both baselines.
- Full stock FMS loaded with real original and optimized XLua initializers;
  actual cold native INIT, repeated reset and comm bootstrap: all three stocks.
- Full-namespace page smoke: 48 pages x four ATN/FANS CMU configurations x two
  seats per fixed startup, all three stocks x two XLua initializers; exact
  Captain/FO buffer equality after viewed side effects and independent page
  clamp. This is not exhaustive input/value coverage or visual simulator proof.
- Fixture-only first failures (native FIX lexical arrays, Hoppie string-ref
  paths and gear array type) were corrected from concrete stock declarations.
  No product source was changed to accommodate those fixture failures.

Native field/data/formatter/handler inventory is the detailed inventory in
`2026-12-01-fo-cpdlc-support-analysis.md`, sections Page and Field Inventory,
CMU/DLK Mode Inventory, Legacy Key Dispatch Index and Handler Coverage. Current
review re-enumerated 48 native pages, 252 LSK/RSK branches and public overlays,
instead of assuming the historic page count is current. Those source-backed
rows remain part of this closure matrix; new findings/results below override
historic classification or test status, never silently inherit a green result.

## Current Source And Handler Inventory

The source-backed field/formatter/LSK rows in the historical inventory above
remain the detailed reference, not historical test evidence. Current source
review covers all public modules and owners, both native dispatchers, both
scratchpad aliases, 24 LSK/RSK entry hooks, six physical/navigation hooks,
two display hooks, two page resets, INIT, selection and before/after ATC tick.
The generated selector surface contains 252 native LSK/RSK branches. No new
OEM function bodies are shipped. Every renderer and transitive helper executes
in its seat environment; one shared transport/session/store remains aircraft-wide.

| Family | Actual page flags / native renderer suffix | Native/UI input and state boundary | Current checks |
| --- | --- | --- | --- |
| FANS (13) | `page_atc`, `_logon`, `_request`, `_req_alt`, `_req_spd`, `_req_off`, `_req_rte`, `_req_ver`, `_log`, `_uplink`, `_reject`, `_verify_rsp`, `_free_txt` | Original `fmc_atc*` fields/formatters; local drafts, pages and error seat; shared session/messages | All frame layers both seats; actual logon/edit/response/DELETE/VERIFY/SEND/RETURN/navigation scenarios |
| Entry (2) | `page_fmc_comm`, `page_dl_menu` | `fmc_fmc_comm` / `dl_menu`; physical layout, delayed DLNK selection | Routing, non-datalink fall-through, scratchpad isolation and native page smoke |
| Legacy ATC/DLK (14) | `page_dl_atc`, `_atc_notify`, `_atc_terminate`, `_atc_request`, `_atc_req_alt`, `_atc_req_alt_opt`, `_atc_req_spd`, `_atc_req_rte`, `_atc_req_rte_dir`, `_atc_req_rte_dir_opt`, `_atc_req_verify`, `_atc_req_off`, `_atc_req_atis`, `_atc_req_dep` | Native `dl_*` renderer and same 12 lifted keys; request kind/options and local draft | Full native frame smoke; request/verify/send/restore and response/return regressions |
| CMU CPDLC (5) | `page_dl_cpdlc`, `_cpdlc_logon`, `_cpdlc_atc_log`, `_cpdlc_message`, `_cpdlc_unable` | Shared source message identity, local list/detail cursor and selection | Frames, shift/delete/off-by-one controls, same-message concurrent response admission |
| AOC/ACARS (9) | `page_dl_acars`, `_misc`, `_rcvd_msgs`, `_rcvd_msg`, `_requests`, `_wxr_req`, `_wxr_info`, `_fltlog`, `_sensors` | Original ACARS arrays, local AOC/editor aliases; shared native request backend | Frames; received-message preservation, AOC DELETE, SIM offline/network queue lifecycle |
| CMU request (5) | `page_dl_atis_rq`, `_req_dep_clx`, `_cpdlc_req_menu`, `_cpdlc_req`, `_cpdlc_req_ver` | Native weather/PDC and request builders, options, effective route/gate | Frames; weather retry/timeout, legacy VERIFY restore and re-send |
| Public overlays | WHEN CAN WE, REPORT, POSITION REPORT, EMERGENCY, VOICE, COMPOSE VERIFY, CMU request page2, AOC FREE TEXT, DIRECT LOAD | Existing patch functions cloned per seat; shared publication and original route MOD/EXEC owner | Existing scenarios retained; stale VERIFY, AOC text, guarded LOAD with pending MOD/Route1/Route2 |

48 native page flags total. This is a static surface audit plus a native frame
smoke for four ATN/FANS-CMU configurations, not exhaustive values/keys for all
252 branches and not an independent OEM or visual-parity proof. Rendering both
seats equally is not by itself evidence that a common renderer is correct.

## Lifecycle And Ownership Conclusions

- Cold/init: actual native `B738_init2` is executed before first boot and after
  both contexts were used. Its session, page, draft and queue invalidations
  work; native historical log retention remains intact. First callsign publish
  works while communication is still unavailable. Boot is one aircraft owner.
- Reload: each whole-FMS case creates a fresh actual XLua namespace; repeated
  same-namespace native reset is also exercised. Real `flight_start` is
  statically traced through its INIT call and final readiness reset, not fully
  executed in the reduced SDK fixture. No aircraft reload in X-Plane is claimed.
- Reconnect: unchanged identity retains ordered pending work and does not
  replay a taken-over envelope. Changed identity discards unpublished stale
  work, bootstraps the new callsign before comm readiness, and cannot overwrite
  an unknown/partial mailbox. Biuti and YAL takeover models are both exercised.
- Session retry: R01 retirement is an attempt boundary, not a new whole-aircraft
  transport generation. R02 requires the actual published attempt owner.
- Dual operation: per-seat scratchpads, page/return/pagination, drafts, VERIFY,
  selected stable message ID and delete confirmation remain separate. Session,
  stores, timers, sequence and publisher remain shared. Other-seat structural
  store changes invalidate or remap selection instead of clamping to another row.
- EOF/power/config: static paths include `B738_fmc_on`, `landing_reset`, native
  mode/CMU reconciliation and route mutation invalidation. `B738_init3/init4`,
  full power/physics, route executor, actual landing and live provider reconnect
  are not reproduced as complete simulator workflows here.
- Realism: independence is a documented `custom-extension`, not a claim that
  every airline's CMU/FANS/FMC COMM configuration is modeled. No ATIS-via-FMC
  COMM or unsupported ADS/monitor function is invented by these fixes.

## Independent Review Rounds

Turing reviewed shared lifecycle/attempt boundaries. Chandrasekhar reviewed
all native pages/handlers, public UI and protocol. Their pre-patch reviews
approved the targeted scopes with the AOC-preserving and post-draw VERIFY
constraints above. Final holistic reviewer Erdos
(`01a24a4d-26f3-7800-9016-c9a53c9b9886`) reviewed the actual combined source,
generated manifest/payloads, preserved callsign fix and tests. Source-GO: no
new material source blockers. Two P2 test gaps were identified and closed:
DELETE needs a positive published request oracle; restore needs actual
re-VERIFY and SEND. The page comparison is explicitly a seat smoke only.
Final fixture-only correction, strengthened tests and corrected predecessor
metadata were re-reviewed by the same independent reviewer. Final GO for
source, tests and metadata; no concrete blockers. Manifest/payload hashes and
unchanged installed result hashes were independently confirmed. Reviewer closed
after that verdict; no reviewer executed tests or wrote files.

## Test Boundary Correction

The first expanded final run had 36 companion scenario failures before any
product execution: newly included native INIT was cut at the first unindented
inner `end` added by companion I40. Baseline scenarios, whole XLua startup and
other units were green (20 methods overall, 138.679 s, red companion group).
The exact run is retained as `runtime-fixture-pre-fix.log`.
The fixture now uses the concrete next `B738_init3` declaration as INIT's bound,
asserts its trailing outer `end`, and loads I40's actual marked lexical owner
in the same chunk. No stub/no-op or weakened assertion was added; no product
source was changed for the fixture failure. Cold native INIT and callsign
controls then passed with both companion captures (20.505 s,
`companion-init-controls.log`). Existing MTK captured files remain unchanged.

## C++ Cross-Check And Handoff

Read-only snapshot of private `zibomod/fms.inc`, concurrently owned by the
authorized review chat. No C++ source writes or tests in this task.

| Public finding | C++ evidence at inspection | Classification / action |
| --- | --- | --- |
| R01 stale LOGOFF retry | No `logoff_retry` path; timeout has session retirement and token/epoch owner | Exact public regression not established; different architecture is not a gap |
| R02 premature ACCEPTED | `begin_session_logon` binds admitted token, state1 clock parks while token pending; `store_parse_result_if_owned` action3 around11586 accepts state1/2 by facility/source without a visible publication-owner guard | `likely-parity-gap`; handed to existing owner to trace full inbound/outbound epoch contract and test queued LOGON before ACK |
| R03..R05 UI adapters | C++ uses separate VERIFY contexts, source snapshots, page enums and navigation owners | Exact Lua adapter defects not established in C++; no blind transfer or competing edit |

User-authorized handoff sent to chat `01a24a1f-c00c-7112-8180-d04127553409`.
Private source is moving under that owner's audit; these are inspection refs,
not an assertion that its final candidate is still affected.

## Candidate Source Freeze

| File | SHA-256 |
| --- | --- |
| `src/cpdlc_dual_shared.lua` | `5fc9bb6769a518e82c217bf8f5c8ebf8d07b426fadb00fe34423c7ce65497227` |
| `src/cpdlc_dual_protocol.lua` | `ce8db3681278ad50451b1b02a37697c242ea8a5d8f128212a1e5b54032994e16` |
| `src/cpdlc_dual_ui.lua` | `ce74a9a584fa932c2351952b706890fbd5a70022a12a258d984fe86f4125f750` |
| `src/cpdlc_dual_native.lua` (unchanged) | `5b346ca6b712e95c35fd4936d69e12e33e343608f9a69c6877248cf2efe5fc94` |
| `tools/make_patch_payloads.py` | `f3ed86137632ed9cf71b4e914f1e9dc647e3673c223b0a1f276cdc88ad656a75` |
| `package-manifest.json` | `82b216f14124d51ae662c891da0ea756b466ff543401c3a5d6d6ab84414032b4` |
| Shared payload | `6c8808a295463cb79ceda8b0b741293a522e6282a8cfcd3f9a4db5c0b35f68db` |
| Protocol payload | `f4c815b0c73be2394f46795eddec370d71180bf3cfb4c618e139a5fa55c9888d` |
| UI payload | `ff810e08f5cfefcd45f2e20b2648a416f877c34361fd1cfb2b3321c4801e8aca` |
| Installed Zibo .35 result | `dc047748dee5e65175fd88955f5998dd4fbbb2aa0073b2098312161e3085c3db` |
| Installed LevelUp .50 result | `93acd69d06cd6ba55a912a7315143ce9f4dd4bd1210b2ac1d451823bccd5214e` |

## Migration Metadata Correction

The first final upgrade run correctly rejected the candidate's new PROTOCOL/UI
predecessor metadata. This was an error introduced while preparing this task's
candidate, not a released FO regression. Its log is retained as
`upgrades-metadata-pre-fix.log` (11 methods, six failures and one integration
error, 129.136 s). Frozen 1.3.0 and 1.3.1 updates stopped before mutation;
fresh-install/uninstall and drift rejection were green.

Root cause: the two newly supplied predecessor hashes were not hashes of the
complete normalized marker+content+marker+LF block consumed by `_predecessor_span`.
Recomputed from both actual published Git inputs (`a3b208c`, `866ed80`):

| Exact old block | Correct SHA-256, identical for 1.3.0 / 1.3.1 |
| --- | --- |
| UI | `3f27c2a6a69dab83634e747779c894617193b217d0cd8c5f6c7a4c0217090168` |
| PROTOCOL | `74e23c93590d014442e63c1a08fc2eba0ff7521a70156e2ef4759f26b215dd15` |

Only the generator's two metadata constants and derived payload/manifest hashes
were corrected. Shared hashes and all installed result bytes remained unchanged.
Actual predecessor drift tests now alter each of SHARED, UI and PROTOCOL for
both predecessor installers; rejection must preserve every aircraft/receipt byte.
No hash guard or assertion was relaxed. Independent recomputation requested.

## Focused Validation Matrix

All logs are under `fo-dual-cdu-regression-2026-12-06/`. Lua runtime is actual
Lua5.1-compatible LuaJIT2.1; the whole-FMS test executes both original XLua
and the exact published Optimized XLua1.3.7r5 initializer. Temporary copies only.

| Test surface | Concrete exercised contract | Result / evidence |
| --- | --- | --- |
| R01..R05 controls | Both stock baselines, both CDUs; rollback/AOC weather preservation; phase1/2 logon; stale own edit guards; real re-VERIFY/SEND; wrap/shrink | PASS, `regression-controls.log`, 28.058 s; final strengthened assertions included below |
| Entire focused dual scenario set | 18 groups x two stocks plus same groups x two MTK companion-source combinations =72 invocations | PASS as part of20-method `runtime-frozen.log`, 233.077 s, zero skips |
| Whole stock FMS / fresh namespaces | Three stocks x two XLua initializers x stock/fixed/missing-registration =18 cases; six expected negative controls; cold native INIT and repeat reset on each fixed case | PASS in same run |
| Native page frames | 48 pages x four ATN/FANS-CMU settings x two seats for each successful fixed whole-FMS case; all ten text/font/color/inverse buffer suffixes | PASS in same run; equality/smoke only, not native/OEM correctness oracle |
| Local source extraction | Exact source/dependency hashes, paths/EOL/unicode, lexical seat isolation, single read, altered/missing/duplicate source fail closed before installation | PASS, five methods in same run |
| Payload/marked ownership | Manifest/targets/hash closure; known predecessor replacement, repeat, unknown/partial/mixed marker rejection, removal neighbor preservation | PASS, 11 methods in same run; repeated after metadata correction |
| Routing | Actual classic/ATC physical layout and local scratchpad behavior | PASS, one method in same run |
| Actual combined whole FMS | Hash-verified existing MTK source captures + current candidate migration; two products x two initializers, native INIT/reset/bootstrap and48 pages | PASS in final upgrade run; not a new MTK transaction |
| Published predecessor update | Frozen1.3.0 ZIP and frozen1.3.1 Git installer x three stocks: check/install/verify/repeat/uninstall, original backup and unrelated bytes retained | PASS, six complete predecessor lifecycles in `upgrades-frozen.log` |
| Fresh install/remove | Three stock variants, exact owned bytes/EOL and original+unrelated restoration | PASS in same log |
| Drift denial | Modified actual SHARED/UI/PROTOCOL blocks for both predecessor installers; zero writes on refusal | PASS, six real altered-predecessor controls in same log |

Final installer/integration/package/migration run:22 methods, 370.507 s,
zero failures/errors/skips. Combined with the20-method runtime/unit run:
42 successful method executions (31 distinct methods;11 repeated after the
metadata correction),72 dual scenario-group invocations,18 whole-stock XLua
load cases and four full companion-source XLua cases. The installed Product
hashes are identical across the runtime run and final metadata freeze.

The pre-fix logs remain red evidence, not silently overwritten successes.
`git diff --check` passes after the source and metadata fixes.

## Source Closure And Remaining Gates

This updates the initial OPEN matrix, rather than inheriting historic green
claims. `parity` below means the bounded reference/owner contract inspected;
it is never an assertion of complete airline/OEM parity.

| Initial rows | Current source classification / result | Dry evidence / unresolved gate |
| --- | --- | --- |
| L01/L02 | `parity`: namespace/raw registration, exact local extraction and fail-closed ownership reviewed | Fresh XLua loads, INIT, changed/missing source controls green; actual simulator reload remains open |
| P01/P02 | `custom-extension` independent FO interface; R05 `confirmed-parity-gap` fixed | 48-page frame smoke, 252-branch static inventory, real command hooks and selected negative/DELETE/navigation tests; not exhaustive values for every branch |
| P03 | R03/R04 `confirmed-parity-gap` fixed; stale snapshot protections preserved | Own edit/delete and external-binding/ABA tests, actual legacy restore->editor->VERIFY->SEND green |
| S01 | R01/R02 `confirmed-parity-gap` fixed | Native clock, blocked publisher, phase1/2 response ownership and rollback tests green |
| S02/S03 | Existing response/store hardening retained as `intentional-fix` / independent seat selection as `custom-extension` | Concurrent answers, terminal mutation, stable IDs, delete/shift remapping and retained history green |
| A01 | `parity` preservation boundary plus existing AOC `custom-extension` | SIM/network queue, overlap/reset and active AOC response preservation green; no live weather/provider proof |
| T01/T02/T03 | Callsign bootstrap `intentional-fix` preserved; R02 parser admission fixed; shared transport owner reviewed | Takeover/FIFO/partial/foreign tuple, cold bootstrap, reconnect and parser-source controls green; takeover is not delivery ACK |
| R01/R02/R03 | Same-namespace INIT, fresh namespace and shared identity/config invalidation reviewed; R01 attempt retry fixed | Cold/reset/reconnect dry scenarios green; complete flight_start/physics/power/landing actual workflows still unexecuted |
| I01 | Exact standalone predecessor migration/ownership preserved, candidate metadata correction complete | Final standalone update/remove/drift tests PASS; current MTK catalog transaction/restore/Undo remains a separate gate |

Remaining `unclear`/unproven points: actual physical CDU and X-Plane cold/reload,
real HoppieBridge/SayIntentions reconnect/HTTP behavior, and wire-identical old
same-facility responses after a new publication. A transient missing aircraft
root at first callback has no confirmed stock trigger; it is not a reason to
weaken the deliberately cached source-failure guard. Existing native inert
labels/services and unrelated legacy ACARS-limit behavior are not classified
as new FO regressions or silently rewritten here (`out-of-scope`).

Current MTK compatibility must not be inferred from standalone tests or from
loading a migrated combination. Its C# marked-insertion handler does not itself
consume `predecessorBlockSha256`; any supported clean ownership reconstruction
and catalog migration must be validated by the MTK owner in a fresh transaction.
No MTK source, catalog, captured input or aircraft installation was changed here.

Independent final source/test/metadata review is GO; final focused tests PASS.
Static review of the entire named public extension is complete, with five
confirmed additional regressions source-fixed and dry-validated. There are no
remaining confirmed public FO-regression source findings from this audit.
This is not holistic aircraft completion, exhaustive branch/value parity,
OEM airline-configuration validation or a current MTK lifecycle approval.
Those unexecuted gates remain explicit above. No release, deploy, plugin build,
commit, branch/worktree action or reference edit occurred. Canonical public
`main` remains at the initial HEAD; candidate changes are intentionally dirty.

## Evidence Receipts

| File | SHA-256 |
| --- | --- |
| `regression-controls.log` | `455bbd983c76595cc28e20d03fe8afcae43592995d49af54629d172f5f6e1842` |
| `companion-init-controls.log` | `528ec712d0075261cc7a5386631e12dac69dabf1cfca96949f58065487b8e07a` |
| `runtime-frozen.log` | `6b33e767382ada3e28d3b5694ba1ffd6b31f640366809d249cd92d5d41e19d1c` |
| `upgrades-frozen.log` | `cb1bc88475ca2f961d1cafb38a1f99283482f7993a6eec8516d1027da8b808c4` |
| `runtime-fixture-pre-fix.log` | `ede0834c988f8c36b4b03507fb93bbed42e8ae7f24d027f9d3558d4d3e9f0628` |
| `upgrades-metadata-pre-fix.log` | `a2f0d086e0aaa5e3995f918df5a5a00bc6512a73eb2f154446b101aa5bcdb2ed` |
| `tests/test_dual_cdu.py` | `11f877d60df7f9d0d7a7bc00b4bc282b309a9a571b9dc951f6e57f62e173abae` |
| `tests/dual_cdu_scenarios.lua` | `0b4fcadaab1f6d70260ed583033d9adcb9613185db04117fc2692f4d59f296eb` |
| `tests/test_xlua_startup.py` | `92a12c0f109b3e7aa311d8598fa2113911f91025e15c4674cde8221ef6234043` |
| `tests/xlua_sdk_boundary.lua` | `b5d3767ade7b993f980073ce3574a31b0bb60d8ac12d3f06ae3d98044e063cfd` |
| `tests/dual_cdu_page_surface.lua` | `246874b0ce6a8c51a82db1594311e28975567426169dd1740444b78646445ed9` |
| `tests/test_v130_update.py` | `b7375d527f6ad0b33407e7efa3460813aee6e74bf669862436b06eb0e680877a` |
| `tests/test_v131_update.py` | `a9606cb4b52fb99620296a4b7e8c1ee18ac030b1d32c6702f8b712502c9dbfdc` |

Reproduction uses the explicit stock roots above, `CPDLC_LUA51` pointing to
the LuaJIT2.1/Lua5.1 interpreter, `CPDLC_STARTUP_REQUIRED=1`, frozen predecessor
archive and receipt-verified startup captures/resources. Runtime command selects
`tests.test_dual_cdu`, `XLuaStartupTests.test_baselines_and_published_failure_control`,
`tests.test_native_source`, `tests.test_marked_migration`, `tests.test_package`
and `tests.test_atc_entry`. Final installer command selects
`XLuaStartupTests.test_candidate_reapplied_to_mtk_companion_sources`,
`tests.test_v130_update`, `tests.test_v131_update`,
`tests.test_installer.TextPatchUnitTests`,
`InstallerIntegrationTests.test_check_install_verify_and_uninstall`,
`tests.test_package` and `tests.test_marked_migration`.
`test_complete_mtk_companion_groups` is deliberately not selected: its unchanged
oracle requires a capture from a fresh current-package MTK transaction. This is
not a full-repository test-suite result and is not reported as one.
