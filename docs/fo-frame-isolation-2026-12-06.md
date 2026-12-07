# Dual-CDU preview frame isolation

Date: 2026-12-06. Additional user-approved fix and focused dry tests; no release,
application/plugin build, deployment, commit or simulator operation.

## Report And Invariant

ChangeinC confirmed the 1.3.2 connection fix works, then reported a fragment
of the ATC page briefly appearing on the left CDU while using the right CDU:
https://discord.com/channels/1552943221884321862/1552953430354690118/1579172389604827327
The confirmation is user runtime evidence for callsign recovery, not proof
that the new Upper DU instrument has been tested.

Native Zibo .35 Lua shares one `line*` scratch frame. Renderers may write only
their relevant fields. `B738_fmc_display`/`B738_fmc_display2` publish to their
own datarefs and clear the scratch frame only inside `display_update == 1`.
Unpublished CPDLC eligibility/navigation/VERIFY renders must preserve every
scratch-frame field. A published render may affect only its intended CDU;
its work buffer must also be restored when publication is skipped or fails.

## Owner-Chain Matrix Before Source Patch

| Surface | Concrete owner / input | First wrong state / effect | Classification / intended correction | Scenario |
|---|---|---|---|---|
| Native scratch frame | .35 Lua `null_fmc_disp:130483`; shared line0..6 L/S/M/C/G/X/I/SI/LX/GX | Assumed empty before partial native render | Correct native lifecycle, retained | Original IDENT rendering with empty work frame |
| Native publication | .35 Lua `B738_fmc_display:130543`, `B738_fmc_display2:130727` | Publishes any leftover field, then clears only when update enabled | Retain same publishers and side-specific datarefs | Compare complete opposite-CDU output before/after preview |
| Alternating consumer | .35 Lua callbacks at 171965/171975 | Next Captain/FO partial page consumes shared work buffer | Reference behavior, not a simulator scheduler hypothesis | Native dispatcher/publisher after opposite-side LSK |
| Key eligibility render | `src/cpdlc_dual_ui.lua:D.lsk` -> `draw` | Native/overlay fields remain after a key without publication | Confirmed custom-regression gap; transaction-owned scratch frame | Both seats, free-text key and unchanged other native IDENT |
| Pagination render | `D.navigation` -> `draw` | Same leak on NEXT/PREV | Same root correction | Both seats, both directions, all layers |
| VERIFY snapshot | `snapshot` -> repeated `draw`/`capture_frame` | Last preview page remains in host scratch frame | Return captured frame while restoring caller scratch | Request VERIFY and subsequent native opposite-side render |
| Visible render | `D.render` -> draw -> original publisher | `display_update=0` leaves a frame behind | Preserve caller work frame even if no publication occurs | Update suppressed; both dataref banks unchanged |
| Error boundary | Native/overlay render raises | Partial frame remains on the host | Restore work frame and rendering flag; propagate original error | Injected renderer exception, no dataref publication |
| State and transport | Per-seat page/entry plus shared session/message/transport owner | No transport change is required | Preserve 1.3.2 callsign/bootstrap and manual-send guards | Existing focused lifecycle suite unchanged |
| C++ equivalent | Separate read-only owner-chain review, canonical main `c7672740` | No analogous shared-buffer defect found statically | No C++ patch justified | Seat-qualified key, page/cache and publisher trace below |

Independent review and actual pre-patch/final dry results are appended after
execution. Earlier Upper-DU-only evidence remains snapshot-specific: once the
UI payload changes, its old candidate ZIP is not final combined-source proof.

## Independent Review And Port Boundary

Carson independently reviewed the actual UI/test diff: no P0/P1 source
finding. The nested frame transactions restore host fields and context
render/snapshot guards on success and exception, then rethrow the original
error. VERIFY snapshots retain returned content rather than recapturing a
restored host frame. The original same-seat publisher remains authoritative.

Boole independently traced the C++ port read-only, without source changes
or tests. `zibomod/fms.inc:116035 -> 117521 -> 116178 -> 9416` preserves the FO
index in key dispatch. Per-seat page/navigation/message state is at 5835-5852.
Fresh `B738FmsDatalinkCduPage` construction (7869) feeds seat-indexed caches
(5497, 5543, 9369); publication (13661 -> 934 -> 1191) binds the seat's product
slots (1027, 1111), and the XPLM getter (963) is read-only. Complete string
replacement at 27931 and offset-zero truncation at 27710 prevent stale tails;
unspecified layers are blanked at 6587. Classic handoff writes/clears at 91976
are seat-qualified; eligibility helpers at 2586/2599 do not render or publish
the Captain page. This is a static exclusion of this Lua-specific root cause,
not simulator proof of complete C++ FO support.

## Pre-Patch Counterexample

`/Users/wahltho/dev/mtk-cpdlc-133-atc-check/fo-isolation-before-lua51.log`
executed the actual installed 1.3.2 UI with the new regression scenario on
both Zibo .35 and LevelUp S1.50 using a verified Lua 5.1 runtime. Only the new
isolation scenario failed, on both references: native opposite-CDU IDENT
retained ATC fragments in small-font/footer fields. The other 18 scenarios
passed for each reference. This log's first direction is Captain-to-FO; the
owner-chain defect is bilateral. Final test order explicitly begins with
FO-to-Captain to match the customer report.

The final regression covers four CMU/CPDLC combinations and both seats;
complete native opposite-page outputs, NEXT/PREV and keys; nonblank caller
work frames; real multipage request VERIFY content; enabled/disabled CDU;
`display_update` 0/1; and injected renderer, snapshot and publisher errors.
Whole-simulator scheduling, physical CDU and live provider tests remain open.

## Migration Integration And Final Source

The first combined-package audit found a P1 integration omission: the UI
payload's exact predecessor list still named only the identical published
1.3.0/1.3.1 blocks. The actual unmodified 1.3.2 UI was therefore rejected as
modified. `ui132-migration-before.log` records that counterexample. The only
generator correction appends the exact normalized 1.3.2 UI block SHA-256
`ce74a9a584fa932c2351952b706890fbd5a70022a12a258d984fe86f4125f750`, verified
from the pinned published archive. No parser or ownership guard is relaxed.
Carson independently reviewed the actual integration diff: no P0/P1 remains.

The focused migration suite passes 10/10 tests (`ui132-migration-after.log`),
including actual published 1.3.2, LF/CRLF, repeat, removal, edited content,
duplicate and partial block denial. Lifecycle oracles now require the upgrade
to equal a fresh candidate, the UI-only transformation to be exact, and every
byte outside the unique UI block to remain unchanged; old whole-Lua equality
was no longer a valid oracle once this separate UI fix was approved.

Final source and generated identities:

| Item | SHA-256 |
|---|---|
| `src/cpdlc_dual_ui.lua` | `ca35cee5501b4cf578810e3cbee5bf0978cad82b2c5d5c5a8f48c16316db2e1b` |
| `patches/B738.a_fms.lua.dual-ui.json` | `5327d62b01b2e3857f2699c4bdde01c83f23931ce64d90a753a322e5164467ba` |
| `package-manifest.json` | `0b3f9ffa8c0ff1038d3f4234b553876b28035472b2902c0b001957fbe6387d69` |
| `package-manifest.zibo.json` | `56868e47ac9107de2d3c2358853eec4eaf324ab63f9d100c9cd5165e9fa61ffc` |
| `package-manifest.levelup.json` | `89cb7ac750bdce04e75394cbdb734aaf5ad8d619ec9bca6770dd62fb3d3a04b1` |

## Dry Evidence And Remaining Gates

All named logs are under `/Users/wahltho/dev/mtk-cpdlc-133-atc-check`.
`fo-isolation-after-lua51.log`: PASS, 19 scenarios on both original references,
38 scenario/reference executions (1 unittest, 108.468s), zero skips.
`lua-combined-final.log`: PASS, 19 tests, 268.447s, zero skips. This includes
the 19 focused scenarios on both originals and both MTK companion-source
compositions (76 scenario/source executions), whole installed FMS startup
with both real initializer variants, native extraction/source failure
boundaries, migration and ATC entry. Companion source was reapplied for this
run. The separate exact-transaction-capture gate subsequently passed 2/2 tests,
zero skips, 125.064s: actual 1.3.3 MTK FMS files, receipts and six runtime
helpers, with focused CDU scenarios and full startup under both initializers.
Evidence: `/Users/wahltho/dev/cpdlc-133-final-tests-fj_cofyl/exact-mtk-runtime.log`,
SHA-256 `07e2c35448e5c29e8d09d5b4389b1db31f611b14aa1f13e0bacf430052246801`.
The additional actual-1.3.2 migration test was executed separately above.

Historical Standalone CLI batches `public-combined-final` and
`public-combined-qualified` were stopped after real X-Plane process protection
correctly denied writes while another simulator task was running/restarting.
Those interrupted batches are not green qualification. The user initially
deferred Standalone work, then explicitly resumed it and transferred completion
of the tests to this chat. The final combined Standalone suite now passes
**32/32**, zero skips, 1234.678s, with process protection unchanged. No simulator
was stopped. This supersedes the deferred 30-test gate and the older
Upper-DU-only 30/30 result. Evidence:
`/Users/wahltho/dev/cpdlc-133-final-tests-fj_cofyl/standalone-final.log`, SHA-256
`53ac11c0aff98cc3c1a81cbe9e21927f9d3238d0674406cc0fac4d17966fc3eb`.

`payload-combined-qualified.log`: PASS, 19 tests, 1.933s, zero skips, covering
the final package/sidecar integrity, original ACF contract and all ten native
ACF roundtrips plus actual published-1.3.2 UI migration and rejection cases.
These pure fixture checks do not bypass or exercise operational process
protection; the resumed final CLI qualification is recorded above.

The frozen final fixture candidate is
`inputs-combined-qualified/inputs/X-Plane-Zibo-LevelUp-737NG-CPDLC-v1.3.3.zip`,
306534 bytes, SHA-256
`dc15096b6b3ea36c06d766f099528a4e76ff771009f396b8b724416cbeeaa650`.
It is a private test input, not a release. The initial Core qualification
completed **17/18 PASS**; its LevelUp copied Reset/Undo failure and catalog A/B
proof remain preserved. The subsequent native-identity recovery repair is
independently reviewed and now passes **161/161 Core tests, 8/8 copied
Reset/Undo cases and 8/8 managed closure cases** for genuine 1.3.2 and the
same frozen 1.3.3 ZIP, with minimal/full modules. All five LevelUp ACF views
recognize correctly. S1.50 remains blocked without file mutations.
The [recovery repair qualification](</Users/wahltho/Documents/Projects/Maintenance Toolkit/docs/validation/cpdlc-1.3.2-1.3.3-recovery-fix.md>)
binds the final Core, source, input, payload and scenario hashes. Simulator and
live Hoppie acceptance remain open.
Final evidence and full hash ledger are in the MTK repository's
`docs/validation/cpdlc-1.3.3-final-qualification.md` and adjacent JSON.
Seven verified completed cases from `matrix-combined-qualified` were retained;
the other eleven completed under `cpdlc-133-final-tests-fj_cofyl`.
Earlier interrupted matrices are not complete qualification evidence.
No application/plugin build, release, deploy, commit or operational-aircraft
write was performed. Simulator and live-provider acceptance remain open.
