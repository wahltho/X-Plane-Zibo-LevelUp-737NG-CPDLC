# DLNK to ATC routing investigation

## Scope and evidence

Discord report by ChangeinC, 2026-11-29 00:39:
<https://discord.com/channels/1552943221884321862/1552953430354690118/1576382008811200553>.
The author retracts the FMC COMM ATIS assumption, reports a blank page after
DLNK -> ATC, and separately requests ATC on the FO CDU.

This is the public Lua patch, not the private No-Lua C++ port. Its working
repository is `/Users/wahltho/Documents/Projects/X-Plane-Zibo-LevelUp-737NG-CPDLC`,
branch `main`, starting commit `385e8501765f7b61f03cd2d0ead8e343844d6dce`.
The starting worktree was clean. No Git topology change is authorized.

Untouched references, SHA-256 checked during this investigation:

| Baseline | Absolute FMS path | SHA-256 |
|---|---|---|
| Zibo 4.05.35 | `/Users/wahltho/dev/Zibo Mod/Original/Zibo Mod Original/B738X_XP12_4_05_35/plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua` | `ff313b0e88c62845ad1c4a2b1f4bd599f57d8799e8d6707bfc10a3369fd63a8e` |
| LevelUp V2.S1.50 | `/Users/wahltho/dev/Zibo Mod/Original/737NG Series_V2.S1.50A/plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua` | `757057120c2953a9cdefbfebcd593bdb4fd9636721328fb1ce6d6550f8f49384` |

## Root cause and target invariant

The Captain LSK 2L handler clears `page_dl_menu` and assigns
`page_fmc_atc = 1` for FANS. This identifier occurs only at that assignment;
no renderer, reset or navigation handler consumes it. Thus the active menu
disappears without any renderable page replacing it. The public patch exposes
the ATC menu prompt but leaves this upstream handler defect intact.

The existing Captain ATC key provides the reference routing invariant:
no established session -> LOGON/STATUS; one new-message cue -> UPLINK; a
multiple-message cue -> ATC LOG; otherwise -> ATC INDEX. Entry must not send,
log off, consume the scratchpad, modify FO page state or clear the message
store. It must clear old Captain page flags through the stock reset, which
also runs the existing public compose-page resets.

Do not invoke `B738_fmc1_crz_CMDhandler` to reuse this routing: on a classic
CDU (`B738DR_fmc_type == 0`) that key opens CRZ, not ATC. The DLNK menu entry
must work on both physical CDU layouts without changing tablet configuration.

## Owner-chain and closure matrix

Line numbers in this matrix refer to untouched Zibo 4.05.35; the LevelUp
handler and ATC key are the same code at lines 64405 and 80813 respectively.

| Surface | Reference / input | State and side effects | Finding / classification | Candidate scope / scenario |
|---|---|---|---|---|
| Prompt | `dl_menu`, 127282; CPDLC mode | Existing public exact replacement exposes `<ATC` for FANS | `custom-extension`, retained | No prompt/formatter change; classic and ATC-key CDU |
| Admission | `B738_fmc1_2L_CMDhandler`, 64401; `dlnk_in_use` | Busy -> `MCDU_IN_USE`, stay on menu | `parity`, retain guard | Busy FO AOC page must block Captain entry without resetting pages |
| Broken producer | Same handler, 64408 | Clears menu, writes unconsumed `page_fmc_atc` | `confirmed-parity-gap` against working ATC-key route | Intercept only Captain 2L on FANS DLNK menu |
| Session routing | `B738_fmc1_crz_CMDhandler`, 80816-80869; target/state/new-message cue | Selects logon, uplink, log or index; initializes page and selection state | `parity` target for valid state | Disconnected, logon pending, established, single/multiple new messages |
| Invalid message cue | Same ATC-key branch | Empty store can select invalid message; multiple cue with <=1 messages can select no page | `intentional-fix` for menu entry | Route stale/empty cues to index; clamp invalid single-message index |
| Reset | `reset_fmc_pages`, 50929-51032; existing public wrapper | Clears Captain pages, reject reason and navigation caches; public drafts reset | `parity`, use existing owner | No stale compose overlay after entry; no session/log mutation |
| Rendering | `B738_fmc_disp_capt`, 130906-131114; `fmc_atc`, 126310 | Renders existing native ATC pages and public overlay | `parity`, no new display implementation | Visible nonblank logon/index/log/uplink; native NEXT/PREV unchanged |
| Input and scratchpad | Existing marked 2L hook inside phase-0/input-lag gate | Hook caller handles key/lag; routing does not read or clear entry | `parity` | Empty, valid text and DELETE sentinel all survive entry |
| Return / mode keys | Native 6L handlers, 69495-69564; MENU/ATC page reset | Logon/log/requests return to ATC index; mode keys clear pages | `parity`, no invented DLNK return state | RETURN then MENU/DLK/re-entry; ATC key unchanged |
| Transport / log | `send_cpdlc`, HBDR, `atc_msg_*` | No transport call or log/store mutation on entry | `parity`, excluded from diff | Snapshot callsign/session/count/status before and after navigation |
| FO | `page_atc2` commented at 1050; FO reset 51033; FO CRZ key 103304; FO renderer 131115 | No active native FO ATC page family or matching handler path | `custom-extension`, not an existing public regression | Remains open: independent pages/entries/cursors/returns with shared session and store |
| Packaging | Existing 16-operation pipeline, marked module wrappers | Old marked content must remain byte-identical for structural upgrades | `parity` contract | Add one last module; retain all old payload bytes; fresh/1.1/1.2 upgrade and uninstall pending tests |

## Planned diff scope

- Add `src/cpdlc_atc_entry_module.lua`: native page-selection helper and a
  narrow outer LSK wrapper. The previous AOC/CPDLC wrapper receives all other
  keys and pages unchanged. No FO hooks, display wrappers or transport changes.
- Extend `tools/make_patch_payloads.py` with the corresponding additive marked
  block; add its JSON payload, manifest entries and standalone ownership-marker
  declaration. Candidate package version 1.2.1 is unreleased, so installed
  1.2.0 can later update normally.
- Refresh generated candidate fingerprints without creating an aircraft file,
  building a ZIP or running installer checks. Baseline result hashes are
  metadata, not runtime or test evidence.
- Update source/installation/runtime docs and package/upgrade test definitions;
  add a Lua 5.1 routing test with a stubbed navigation boundary. Do not execute
  tests without separate permission.
- Leave all original reference Lua and the private Zibo repository untouched.

## Validation gates

Source analysis and the confirmed fix are covered by the user's GO.
No tests/dry scenarios, Lua syntax execution, build, deploy,
release, commit, Discord posting or Git-topology operation is authorized.

Pending automatic checks: package contract; Lua 5.1 syntax and routing
scenarios; fresh installation on both baselines; update from 1.1.0 and 1.2.0;
idempotent verify/install; uninstall preserving unrelated bytes and CRLF.
Runtime matrix belongs in `RUNTIME_TEST_PLAN.md`. No simulator result is
claimed. This narrowly scoped fix does not close the FO feature request or a
domain-wide CPDLC parity audit.

## Status

`source patch complete` for the Captain DLNK -> FANS ATC entry owner chain:

- `src/cpdlc_atc_entry_module.lua` implements the native session/message page
  routing and the narrow LSK wrapper, inserted after the two existing modules.
- The new payload is registered in both manifest views and in
  `standalone-ownership.json`. The old 16 payloads and both old Lua modules
  are outside the diff. No installer or transport implementation changed.
- One-pass in-memory source transformations generated candidate fingerprints
  only: Zibo `99f8bb54772b7c7b0483293ddfa537d24598b9e1b8686076461a10ac7dd1ab8e`,
  LevelUp `64648d7324d5ed188c03d2ea4d64d2867d523135db3f30f45f7cf6570c152081`.
  No patched aircraft file was written. No idempotence run was performed.
- Routing test definitions cover both CDU hardware layouts, session states,
  scratchpad variants, single/multiple/stale cues, cursor clamping, busy
  admission, delegation and FO/shared-state preservation. These are stubbed
  unit scenarios, not full-renderer or simulator evidence, and have NOT run.
- Integration definitions now include both 1.1.0 and 1.2.0 update fixtures;
  package contract definitions include ownership-marker closure. NOT run.
- Static source/diff review found no additional issue within this entry path.
  `git diff --check` passed for tracked changes. Branch/HEAD remain unchanged;
  the dirty files are this task's edits, with no staging or commit.

FO extension remains open. Tests/build/deploy/release/commit not performed.
Next gate: explicit test authorization for Lua 5.1 syntax/routing and the
package/installer tests on both supported baselines. Runtime validation is
separate. No domain-wide CPDLC completion is claimed.
