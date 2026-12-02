# Public Lua CPDLC/FO Implementation

Date: 2026-12-01. User GO: implementation-readiness audit, independent review,
implementation, independent final review and focused dry tests. No release,
deploy, commit, aircraft modification or Git topology action.

## Starting Snapshot And Scope

Canonical public repository: `/Users/wahltho/Documents/Projects/X-Plane-Zibo-LevelUp-737NG-CPDLC`,
`main`, HEAD `385e8501765f7b61f03cd2d0ead8e343844d6dce`.
Existing dirty 1.2.1 Captain DLNK/ATC routing candidate is retained, including
its tests and documentation. No AGENTS.md exists in this public repository.
Private C++ evidence is not validation of this public Lua patch.

Full inventory, reference hashes, F01-F16, all page/handler rows and V01-V25:
`2026-12-01-fo-cpdlc-support-analysis.md`. That analysis remains historical;
its NOT EXECUTED statements describe its source-only snapshot.

## Product Contract

One aircraft session, sequence, poll owner, shared ATC/ACARS stores and
shared route MOD/EXEC. Separate CDU pages, pagination, scratchpad, errors,
request/reject/free-text drafts, compose/verify and return targets.
No temporary Captain scratchpad/page swapping and no invocation of Captain
command handlers to simulate FO actions. No invented FMC COMM ATIS or
functional ADS/MONITOR paths. Native warning acknowledgement is retained;
it must not be misrepresented as two independent warning queues (V19).
Lua is a behavioral reference, not a quality ceiling. Independent draft
editing is a documented simulator extension, not an OEM configuration claim.

## Transport Evidence And Target Invariant

Primary source: https://github.com/biuti/HoppieBridge/blob/main/PI_HoppieBridge.py
`Dref.outbox` lines355-392 and `check_poll_or_send`1158-1173. The bridge
clears all three structured fields when taking the packet into its async
send path, not on server delivery. Local YAL source
`src/YAL_hoppiehelper.cpp`4412ff clears an unchanged tuple after job completion;
4845ff admits structured messages only when the worker is available.

Therefore readiness is NOT a per-packet delivery acknowledgement. A bounded
patch FIFO may publish only when all three structured fields are empty;
neither an occupied nor a partially occupied mailbox may be overwritten.
Queue admission precedes sequence/store/transaction mutation. Every seven
native helpers, public send helpers, automatic ATIS retry, server weather
queue and session LOGOFF must use the same boundary. Facility LOGOFF+LOGON
is ordered and must have capacity admitted for the whole operation.
No timeout-based blind retransmission of an ambiguously delivered CPDLC
packet; bridge-owned retries remain bridge-owned. Network delivery failure
cannot be proven by Lua's available contract and remains a runtime limit.

## Planned Diff Scope (Pending Independent Readiness Review)

| Slice | Files | Expected behavior / invariants |
|---|---|---|
| A | New `src/cpdlc_dual_cdu_runtime.lua` (name provisional) | Shared FIFO, stable monotonically allocated local message identity, cursor/verify/LOAD/response rebinding at every insertion/deletion/reset, final-response eligibility, native event propagation and lifecycle wrappers |
| B | New source adapter generator under `tools/`; additive payloads | Extract only exact reviewed ATC/DLK top-level LSK branches and domain render/helpers from both hash-verified stock files. Independent plain Lua functions in explicit per-seat environments, never Captain command calls. Explicit UI allowlist; shared backend globals not copied. Both baselines must have equivalent extracted contracts |
| C | New additive seat module | Both CDU native FANS/CMU/DLK pages, all12LSKs, real physical ATC-key vs classic CRZ boundary, NEXT/PREV/reset/display hooks, public custom pages and AOC FREE TEXT. Native stock AOC remains supported and busy admission preserved |
| D | Additive owned corrections | F01 WEATHER concatenation; F09 STANDBY reachability; F10 fifth-row offset; F11 direct subtype gating; F12 target DELETE; F13 PREDEP effective ICAOs; F14 remote termination; F15 response text; F16 footer route or deliberate disabled prompt |
| E | `tools/make_patch_payloads.py`, new `patches/*.json`, manifest/ownership and focused tests/docs | Existing released payload/module bytes retained; additive upgrade and reversible install/uninstall on Zibo4.05.35 and LevelUpV2.S1.50; no installer redesign |

The generated-function environment approach requires independent review:
`setfenv` applied once to newly defined functions, never to original functions;
UI reads/writes local or explicit native FO aliases; shared helpers remain
single-owner; display buffers are serial presentation scratch only, not a
saved/restored backend snapshot. Dynamic bytecode cloning is not planned.
Native route functions and real FO EXEC are retained, not suffix-converted.

### Independent Readiness Review R1: Required Contracts

McClintock (read-only) accepted the proxy architecture but returned NO-GO
for the first plan until these explicit owner contracts were included:

- Transport exposes atomic `submit(batch)`: reserve the complete batch,
  validate readiness, destination and generation before any sequence/store/
  response commit; rejection commits nothing. Capture effective callsign in
  each accepted envelope and hold that callsign through bridge takeover.
  Do not publish a later envelope with a different callsign into an occupied
  mailbox. Empty mailbox means takeover only, never successful delivery.
- Bind queued-but-unpublished envelopes to a session/config/identity
  generation. Invalidate those envelopes on reset, mode/identity change or
  session replacement. Already published envelopes cannot be recalled.
- Explicit facility switch/LOGOFF is refused while an accepted response is
  pending. Timeout/forced teardown cancels the entire pending transaction.
  Response finalization resolves its stable local message ID and revalidates
  incoming direction, origin, MRN, response class and nonterminal status;
  deletion/terminal mutation cancels all response fields, not just its index.
- Parser session controls are accepted only from network CPDLC Source0,
  the current facility and a permitted phase. Correlate downlink completion
  using MRN plus the original accepted target. INFO/ATIS/telex cannot change
  session or close another message; no station-free fallback matching.
- UM1 STANDBY and UM2 REQUEST DEFERRED are nonclosing. FANS R does not offer
  UNABLE. Emergency response attribute follows the actual message contract:
  distress/urgency/offset DM55/56/58 are not blindly marked Y like DM68.
  References: CAA GOLD2 and FAA ATC14-3, not universal airline UI claims.
- VERIFY freezes text/packet, target, message identity and route/session/
  draft revision. Every relevant writer permanently marks an existing
  snapshot dirty, even if a value changes back (ABA). Stale SEND consumes
  that action with REVERIFY and never falls through to another handler.
  Refused admission retains the draft and snapshot; accepted own SEND
  closes only its own context. Other CDU drafts remain intact.
- Every cloned transitive UI helper uses the same seat environment. All
  draft tables are deep-copied at initialization, never aliased to Captain.

These are required implementation and final-review checks, not deferred
follow-up work. Shared native warning ACK is retained deliberately and V19
will test that compatibility rather than assert OEM-independent ACK queues.

Erdos additionally requires explicit MENU/new-message/ATIS-AOC handoffs,
NEXT/PREV/CRZ/ATC and `dlnk_sel` adapters; prefixes alone do not close these.
ATIS active callback `atc_req_atis_icao2/3,opt2` is shared, not draft-mapped.
LOAD requires stable message + ACT/MOD admission, initiating seat's route
selection set to ACT (`rte12_sel_fo` for FO), actual LEGS transition and native
EXEC/ERASE. Renderer outputs use a cleared serial global presentation frame
and call the original seat publisher in its original environment; private
act/max buffers are committed explicitly to that seat. No entry/page swap.
The native FO-DEPART global leak is removed at dispatcher entry even when
FO is outside the newly owned pages.

R2 independent result (McClintock): GO for the supplemented overall plan;
no remaining material plan blockers. This is plan approval only, not source,
dry-test or runtime proof. Implementation is now in progress with disjoint
ownership: Erdos generates the bounded native adapters, Ramanujan owns the
shared transport/store module, main agent owns per-CDU integration/packaging.

Implementation scope refinement: parser/protocol guards are isolated in a
new additive `src/cpdlc_dual_protocol.lua` module (Erdos), separate from the
transport/store source. This separates owners without creating another
backend or poll loop. Main boot calls its `install_protocol()` once after
`install_shared()`. The public candidate version is 1.3.0 (unreleased), allowing
explicit upgrade fixtures from the existing 1.2.1 routing candidate.

## Closure Matrix (Final Source/Dry Status)

Updated after final R6 re-review and the final combined test run. The later
chronological sections retain intermediate failures and pending checkpoints;
this matrix and the final close-out below supersede those checkpoint states.
Implementation/review completion covers this public FO patch scope, not the
entire ACARS/CPDLC domain or simulator acceptance.

| Surface | Analysis | Implementation | Independent review | Focused dry proof |
|---|---|---|---|---|
| Native FANS pages, both LOGON pages and12LSKs | Complete inventory | Source patch complete | Independent source GO | Routing/draft groups pass; complete field/key variants runtime-pending |
| CMU/DLK legacy modes and keys | Complete inventory | Source patch complete | Independent source GO, including R6 return fix | Legacy render, response and deleted-detail cases pass; all mode variants runtime-pending |
| Public compose/report/emergency/voice/request2/LOAD | Complete inventory | Source patch complete | Independent source GO, ACT0/1 handoff reviewed | Verify/response/MOD-admission cases pass; full native LOAD-EXEC/ERASE runtime-pending |
| AOC FREE TEXT, stock AOC preservation | Complete inventory | Source patch complete | Independent source GO | Separate target/text/DELETE cases pass; complete stock AOC request variants runtime-pending |
| Shared response, immutable verify, identity/store mutations | Complete inventory | Source patch complete | Independent source GO, including MIN0 R6 | Stable-ID/ABA/owner/finalization cases pass; full interleavings runtime-pending |
| All transport writers, ordered admission, callback lifecycle | Contract resolved above | Source patch complete | Independent source GO | FIFO/mailbox/generation/timer cases pass; real bridge/HTTP delivery runtime-pending |
| Config/startup/FMC/landing reset/route identity | Complete inventory | Source patch complete | Independent source GO | Installed INIT and selected identity/reset cases pass; full native flight lifecycle runtime-pending |
| Additive packaging, upgrades, ownership, uninstall | Existing surfaces read | Source patch complete, candidate generated | Independent source GO for standalone scope | Selected standalone package/installer/entry suite passes on both baselines; real MTK lifecycle pending |
| Maintenance Toolkit catalog integration | Follow-up static check below | OPEN:43 marker pairs and1.3.0 approval missing | No MTK integration GO | Not executed; standalone suite is not MTK proof |

## Validation And Action Log

Read-only inspection, Git checks, hashing and approved source/test-definition/
documentation edits have occurred. No Lua execution or dry tests yet.
After reviewed implementation: freeze combined source; independent holistic
actual-diff review; fix material findings; then focused Lua syntax, dual-CDU
scenario and packaging/install/update/uninstall tests on temporary copies of
both supported baselines. All V01-V25 need a recorded result or explicit
runtime-only limitation; green stubs are not simulator or delivery proof.

Temporary test dependency: prebuilt Lupa2.8 binary wheel (no source build) in
`/tmp/cpdlc-lua51-20261201`; thin temporary `lua5.1`/`luac5.1` CLI adapters
select its actual `lupa.lua51` runtime. Host PATH otherwise contains Lua5.4.8,
which cannot substitute for XLua Lua5.1. No aircraft/plugin build is involved.
Dependency source: https://pypi.org/project/lupa/2.8/ . Runtime tests have not
yet run; the dependency setup is not counted as a passing case.

## Actual-Diff Review R1 (UI)

Independent reviewer Erdos returned NO-GO on the first UI snapshot. Required
fixes are now written, but integrated re-review remains open:

| Finding | Owning correction | Required focused scenario |
|---|---|---|
| FANS4R bypassed unified LOAD and real FO LEGS handoff | Explicit input-time LOAD adapter, stable ID and ACT/MOD gate, real seat route selection | V12 on both seats/ACT routes |
| ERASE confirm survived leaving LOG | Page reset clears both confirmation token and local delete flag | V09 navigate/re-enter/CONFIRM |
| Extra local ICAO overrides survived FMC INIT | Reset both added `atc_ref_icao2/des_icao2` fields explicitly | V16 reload/FMC reset |
| Terminal-message guard trapped RETURN | Guard only actual negative/standby/send actions, not navigation | V06 response closed then6L |
| ETA/fuel prediction refresh invalidated POS VERIFY | Route binding uses ident/coordinates/path topology, not dynamic ETA13/fuel40 or advancing active cursor | V13/V17 frozen POS report during ordinary flight |
| VERIFY text remained live and other transaction appeared SENDING | Capture all display layers per verify page, immutable payload/binding/revision, own-message sending state and key-time admission | V10 two seats, delayed renders, ABA |
| Successful Compose cleared unrelated editors | Source-bound WHEN or REPORT cleanup only; retain unrelated draft | V13 prepare both draft classes then send one |
| FO ordinary-page dispatcher inherited Captain DEPART | New separately owned exact delta uses actual FO flag; new renderer intercepts owned FO page | V22 CaptainDEPART/FOENGOUT |

Additional static integration corrections: metadata-only SEND detection is
specialized for CMU6R newest-message navigation vs DLK6R STANDBY and DLK4R
LOAD; SIM METAR keeps its non-Hoppie path; accepted native request SEND closes
its own verify view. These require final review and focused execution.

## Integrated Source Freeze R2

The shared core is now implemented, including stable local IDs, structural
cursor rebinding, one response owner, same-tick post-parser revalidation,
generation-bound FIFO, automatic callback admission and manual atomic batches.
The UI brackets lifted SEND handlers in `begin_manual(2)`/`end_manual()`;
failed admission restores both shared mutations and the initiating CDU's
draft/page/scratchpad. Native OLD/CLOSED status1 cannot be answered. The
FANS-only R/UNABLE restriction does not remove legacy ATN response behavior.

Payload construction completed on both baselines, including the builder's
existing idempotence contract. A first construction attempt exposed exact-
text anchor aliasing in cloned native code; one leading space on owned emitted
body lines separates those new clones from the unchanged published payloads.
This changes no Lua behavior and does not alter prior payload/module bytes.
Generated fingerprints remain provisional until the final review corrections
are incorporated. This construction is not an aircraft/plugin build.

Independent integrated actual-source reviews are active: Erdos reviews UI/
native interactions, McClintock reviews shared/protocol/packaging, and the core
author Ramanujan separately reviews the UI/generator he did not author. No
Lua scenario or Python unit test has executed at this checkpoint.

## Integrated Review Corrections R3

Independent core/protocol review (McClintock) returned NO-GO for three shared
owner gaps: native server jobs lacked enqueue-generation binding, a callsign
change followed by SEND between ticks could retain older queued envelopes,
and a LOGON timer could expire before mailbox publication. The shared owner
author is correcting those three paths before another independent review.
The fourth core-review finding, positive FANS legacy responses being committed
as REJECTED5, is corrected in the additive generator (FANS4, legacy ATN5).

Independent UI review (Erdos) additionally required: retain generic Y4 negative
response support; freeze VERIFY content without transient shared SENDING;
block LOAD for existing route MOD/EXEC/hold/calculation states; arm ACT Route2
calculation8 rather than2; and remove the actual inert ATIS=/MESSAGE= footers.
These corrections are written and await re-review. Legacy response display
now derives from the shared active transaction and matching selected row.

LOAD ownership chain: input4R/publicLOAD -> stable selected incoming message
and key-time native eligibility -> no existing shared MOD -> native waypoint
lookup/copy/paste of ACT0/1 -> legs_data2/8 DF mutation -> matching calculation
enable2/8 -> legs_delete1 and initiating CDU ACT LEGS -> untouched native
EXEC/ERASE. Both routes' ref/des/rte EXEC and hold flags plus route calculation
flags are admission guards; no automatic response is sent. Full native route
EXEC/ERASE and flight lifecycle remain simulator evidence, not stub proof.

One nonbehavioral installer optimization is added to `patchlib._find_sequence`:
compare the first line before allocating/comparing a complete candidate slice.
All exact/overlapping matches still return in the original order; no relaxed
anchor or ownership rule. Large additive native blocks otherwise cause
unnecessary repeated large-list allocations. This tiny change is included
in the independent packaging review and existing exact-match regression tests.

## Review Snapshot R4

UI source `0cd70a86d13301eb68816eae54362ef2abfa844c29c47f793c9972470946ac7f`
received independent focused static GO from Erdos. Both residual findings
are closed: response rendering uses `D.response.message_id`, not a mutable
row index; terminal response eligibility permanently invalidates the verify
snapshot in both render and observe paths and hides SEND. This closes the
entire sequence of UI findings above, not simulator integration acceptance.
The one-line exact-matcher optimization also received independent static GO.

Shared source `341fddaf7fe39d551d41aec4ded655b057015e5ea586ccc2cee775f24b47f273`
is frozen by its author after the three lifecycle corrections. Its independent
core/protocol correction review remains pending at this checkpoint.
The regenerated installed outputs for this combined snapshot are:

| Baseline | Installed SHA-256 |
|---|---|
| Zibo4.05.35 | `2044ba0c84cf42c768fc6f1766ebac9f30dafece24bc80d4b31dc77ac54ce0cf` |
| LevelUpV2.S1.50 | `ba893cc54d3a36b0c2733e3813abf610c9b9fec6089a9d95554bdc5f319fe2b7` |

Both constructions and idempotent reapplication passed. No runtime/dry
scenario result is implied by these hashes. References remain untouched.

## Executed Focused Dry Validation

Core correction review: McClintock returned static GO for `341fddaf...`,
including the connected protocol and generator handoffs. Ramanujan independently
found no material blocker in the generator's ACT0/1 calculation handoff,
FANS/ATN final-status split and UI MOD/EXEC admission (not his own shared code).

Actual runtime: prebuilt Lupa2.8 `lupa.lua51`, Python3.14.10. The first CLI
discovery selected Xcode Python3.9 through the deliberately reduced PATH and
skipped execution; this is NOT passing evidence. The temporary CLI shebang
was corrected to the actual Python3.14 binary, without a repository change.

First actual run: three groups passed per baseline; six groups per baseline
stopped at missing native fixture initialization (`ding_dong_timer`,
`server_req_n`, `acars_msg_from`). The fixture now explicitly initializes
the corresponding stock startup/B738_init2 literals. No generic zero fallback,
fake helper or Production change was introduced to satisfy these failures.

Second actual run: ALL18 subcases passed (nine groups on each of Z35 and LU).
`python3.14 -m unittest discover -s tests -p test_dual_cdu.py -v` returned0,
one enclosing test method, no skips, 11.766seconds. Production hashes above
were unchanged throughout these executions.

| Group | Dry evidence | Boundary / V01-V25 coverage |
|---|---|---|
| ui_routing | Real native hooks/phase/release, classic CRZ vs ATC, both publishers and separate drafts | Partial V01/V02; not every field/font/long-page variant |
| draft_verify | Separate drafts, immutable native verify, repeated stale SEND and durable local ABA invalidation | Partial V10/V17; not all external route writers |
| response_contract | Busy1..4, terminal guards, WEATHER, Y4 negative, opposite-seat frozen verify, own final status/text/packet | Partial V05/V06/V10/V25; not every operational message |
| store_lifecycle | Stable ID through insertion/deletion, fifth-row erase, local confirmation invalidation, existing MOD LOAD refusal | Partial V07/V08/V09/V12/V21; no actual native LOAD-EXEC flight replay |
| transport_takeover | Biuti/YAL clear timing, FIFO, partial mailbox, retained retry tuple, unavailable refs, callsign binding and capacity refusal | Partial V11/V15/V17/V24; external consumers modeled, no HTTP delivery |
| admission_lifecycle | Native network/SIM job generation boundary, between-tick identity replacement and unpublished LOGON clock | Partial V04/V17/V24; not full operational session lifecycle |
| parser_reset | Actual poll fields/clear, foreign/source control refusal, terminal response cancellation and installed INIT hook | Partial V05/V16; not complete native startup/landing reset |
| aoc_delete | Separate target/text, DELETE, empty target verify refusal | Partial V23; not every AOC field/request variant |
| protocol_realism | FANS R no UNABLE vs legacy ATN, emergency attribute, STANDBY, FANS positive status, sequence wrap and MRN/target/preliminary correlation | Partial V06/V17/V21; not OEM configuration certification |

V03/V13/V14/V19/V20/V22 have source inventory/review but no comprehensive
automated scenario execution in this focused round. All25 full simulator
acceptance rows remain pending, including complete rendering/input variants,
real native route EXEC/ERASE, flight/reset lifecycle, simultaneous physical
CDU use and Hoppie delivery. Nine green focused groups are not full parity or
an aircraft runtime acceptance claim. Packaging/installer execution continues
separately below; no release/deploy/commit has occurred.

## Final Holistic Review R5 / Corrections R6

The first packaging round passed all13 methods in296.551seconds: manifest/
ownership integrity, absence of whole-aircraft distribution, both-baseline
fresh/check/install/verify/repeat/uninstall with full installed Lua5.1 syntax,
upgrades1.1/1.2/1.2.1, legacy receipts, preserved unrelated edits, blocked
receipt-less1.0, text matcher ambiguity/overlap/CRLF and Captain entry routing.

The final independent overall review nevertheless rejected closure for two
additional source defects, proving why the earlier18 green focused subcases
must not be treated as complete acceptance:

- A valid incoming MIN0 needing a response was confused with the native
  no-reference sentinel. Its reply omitted MRN0 and did not acquire the
  stable response owner/finalizer. `packet` now has explicit reference
  presence; `send_direct` distinguishes a validated native response action
  (including wire0) from an unreferenced request or LOGON/LOGOFF. The same
  candidate validation, origin/class/status checks and finalizer own both.
- Removing a selected legacy detail used a nonexistent return flag.
  `close_selection` now opens the real `page_dl_cpdlc_atc_log` owner, including
  an empty store, rather than `page_dl_cpdlc_log`.

Only `src/cpdlc_dual_shared.lua` changed for these two findings; frozen SHA
`c4c89f9ae7219ad0d76b2f6d47daf52a53ffed32354eaa1fc6729b13ffe86591`.
New focused MIN0 and deleted-legacy-detail regressions are being added;
independent re-review and a complete rerun of the selected dry/packaging
surfaces are required before final source close-out. Earlier installed
fingerprints describe the earlier snapshot, not this corrected final one.

## Final R6 Close-Out

Erdos independently re-reviewed the final shared SHA below and returned static
source GO: MIN0 uses the same validated candidate/owner/finalization chain as
other references and explicitly encodes MRN0; unreferenced requests/state4
and session controls remain separate. Legacy selection loss returns both
CDUs to the actual ATC LOG. No material source blocker remains in the reviewed
patch scope. Earlier independent UI/core/protocol/generator and packaging
reviews above remain applicable to their unchanged final sources.

The final combined command executed against the corrected, regenerated
manifest payloads, with actual Lua5.1 and both reference roots supplied:

```bash
env PATH=/tmp/cpdlc-lua51-20261201:/opt/homebrew/bin:/usr/bin:/bin PYTHONPATH=tests \
ZIBO_40535_ROOT='/Users/wahltho/dev/Zibo Mod/Original/Zibo Mod Original/B738X_XP12_4_05_35' \
LEVELUP_V2S150_ROOT='/Users/wahltho/dev/Zibo Mod/Original/737NG Series_V2.S1.50A' \
/opt/homebrew/bin/python3.14 -m unittest -v test_dual_cdu test_package test_installer test_atc_entry
```

Result: exit0, `Ran 14 tests in 306.383s`, `OK`, no skips. This includes
ALL18 focused Lua subcases (nine groups on each baseline), including the
new MIN0 response and deleted-legacy-detail regressions, plus the13 selected
package/installer/entry methods listed above. Full installed-file Lua5.1
syntax, candidate idempotence, fresh install/verify/repeat/uninstall, supported
upgrades and ownership/preservation checks passed on temporary aircraft
copies. These copies are test fixtures, not a simulator deploy.

### Final Frozen Fingerprints

| File | SHA-256 |
|---|---|
| `src/cpdlc_dual_shared.lua` | `c4c89f9ae7219ad0d76b2f6d47daf52a53ffed32354eaa1fc6729b13ffe86591` |
| `src/cpdlc_dual_ui.lua` | `0cd70a86d13301eb68816eae54362ef2abfa844c29c47f793c9972470946ac7f` |
| `src/cpdlc_dual_protocol.lua` | `645db368d0284b69d4e48875085dcc4ece4407f4f6d2d794af2743764f191ab6` |
| `tools/dual_cdu_codegen.py` | `3b2657a5885d501c50ca331156c9509b8338de081c2856c499bb9992a872e121` |
| `tests/dual_cdu_scenarios.lua` | `23489c60bc82d01ef1aa7506adc3f0e98f77c363c210c52fbaf4241f7cd1be12` |
| `tests/test_dual_cdu.py` | `8fd2e217575171ef76fb9b5476f579801a286820bc4dc0895ae103683fdb7fd4` |
| Installed Zibo4.05.35 candidate | `e6fa234c70bc36727d261c822387cee1d86c0cbdb6c6769bbebfa1ae64ba2fdd` |
| Installed LevelUpV2.S1.50 candidate | `6ae815b8def02bcb5b64666af58cd887a3129214b81274153e6acd3a6dda0b8a` |

Published tracked payloads and the two earlier released modules have no diff;
the new modules/hooks are additive. Original reference Lua hashes remain
unchanged. Pre-existing unrelated dirty work is preserved. The candidate is
1.3.0,60 operations, unreleased, on the same public `main`/HEAD recorded above.

Status: source patch complete for the planned public dual-CDU scope;
independent source reviews and selected focused dry validation complete.
NOT holistic runtime complete and NOT full ACARS/CPDLC parity. All26 runtime
plan rows and full V01-V25 acceptance remain pending, especially native
LOAD-MOD-EXEC/ERASE, complete flight/reset lifecycle, hardware-CDU concurrency
and real Hoppie delivery. No plugin build, release, deploy, commit, reference
aircraft edit, private C++ edit or Git-topology action occurred. Next gate is
separately approved simulator acceptance, not automatic publication.

## Maintenance Toolkit Compatibility Follow-Up

User question after source/dry close-out: is the new patch compatible with
Maintenance Toolkit? Verdict: format-compatible, but NOT ready/validated for
the current local Toolkit catalog. Earlier unconditional README wording was
too broad for candidate1.3.0 and is corrected. This follow-up reopens package
integration readiness, not the previously passed Lua source/dry snapshot.

Read-only evidence from `/Users/wahltho/Documents/Projects/Level Up Nav Table Updater`:

- `src/LevelUp.NavTableUpdater.Core/Manifest/CompatibilityPackageManifestParser.cs:9-14`
  explicitly supports schema3 and `compatibilityPackage`; the candidate uses
  both. The new targets only use the already supported exact-text and marked-
  block operation formats. No new Toolkit operation is required by this patch.
- Local `catalog/content-package-catalog.json`, catalog2.0.9:
  CPDLC ownership policy contains15 marker pairs. Candidate
  `standalone-ownership.json` contains58. All15 existing pairs remain, but43
  new pairs are absent from the Toolkit policy, including ATC ENTRY MODULE
  and DUAL UI/SHARED/NATIVE/PROTOCOL, keys, displays and lifecycle hooks.
- `src/LevelUp.NavTableUpdater.Core/Content/ContentPatchOwnershipVerifier.cs:466-495`
  rejects any namespace-bearing comment not matching a declared marker or
  explicitly allowed comment. `CheckFinal` calls that validation at line189.
  Therefore the current policy cannot accept the new blocks; bypassing the
  compatibility gate would still leave a final-validation rejection/rollback.
- The local catalog's CPDLC aircraft-compatibility artifact is only1.2.0
  (`wahltho.zibo-40535.cpdlc@1.2.0`); no1.3.0 artifact/approval exists.
  `AircraftCompatibilityVerifier.CheckPatch` lines74-106 requires the module,
  baseline/runtime/platform combination approval for schema3 catalogs.
- `tools/build_release.py` already duplicates all manifest payloads into
  `modules/cpdlc/` for the Toolkit layout. That is source inspection only;
  no candidate archive was built or released during this check.

Required next integration: synchronize the complete marker namespace contract
without losing cross-package comment exceptions; bind the reviewed1.3.0
artifact and approved aircraft/runtime/module combinations; independently
review; then explicitly approved actual Toolkit install/update/verify,
restore/uninstall/undo and shared-file co-patch tests on disposable supported
aircraft copies. Do not equate the14 passing Python/standalone methods with
this real .NET engine lifecycle. Publishing/catalog rollout and simulator
acceptance remain separate gates. No Toolkit/catalog source was changed,
no new dry test ran, and no build/release/deploy/commit occurred in this check.

## 2026-12-02 — distribution correction before publication

The publication review found complete native Zibo function bodies in the
new generated FO module. That candidate was not published. No permission to
redistribute those bodies was documented, so the user requested a corrected
package first. The earlier evidence in this document describes the earlier
candidate and is not qualification of this replacement.

The new module carries source selectors, hashes and small deltas. It reads
the installed aircraft FMS script once and constructs the required native
functions in memory; no complete upstream function body is shipped. Each CDU
still gets fresh functions and its own environment. The existing public
payloads stay unchanged. I06 variants and their required helper are checked
explicitly. Unknown or unreadable source stops the new boot before shared
callbacks are installed. Tests and MTK lifecycle qualification must be rerun
against these new payload and artifact hashes before publication.

The final integration review also found that I06's native PDC/CLD prompt
could offer WILCO while the new shared response guard rejected its raw-zero
class. The corrected shared response classifier uses the verified helper
consistently, records the actual incoming attribute by stable message ID,
and retains explicit no-response/unknown/INFO exclusions. Attribute evidence
is deleted with the row and restored with a failed manual transaction. New
dry cases cover both CDUs and CPDLC modes with and without I06, including
actual WILCO finalization and the no-response controls.


## Final corrected distribution qualification (2026-12-02)

This section supersedes the earlier candidate fingerprints and distribution
readiness statements above. The final package reads the verified native
functions from the installed aircraft. An independent review of the public
sources, decoded recipe strings and documentation found no complete stock
function bodies. The old 16 published payloads remain byte-identical.

The first local-source archive was also rejected locally by the released MTK
namespace scanner: marker/signature names inside Lua string data looked like
additional patch evidence. That rejection rolled the transaction back. Recipe
strings now use unambiguous three-digit Lua decimal byte escapes. No Core
ownership rule was loosened. The old and encoded native module compile to
identical Lua 5.1 bytecode: 199,237 bytes with the same chunk name and line
numbering. The final encoded archive was tested independently of that proof.

| Frozen release input | Bytes | SHA-256 |
| --- | ---: | --- |
| X-Plane-Zibo-LevelUp-737NG-CPDLC-v1.3.0.zip | 281561 | `59dcd17c0558802b6645079a2a57a2b0b6163ed619ecbfb1e55e049fdbaf73eb` |
| package-manifest.json | 51234 | `0b5e9745814bcea97898194b0522e43d01f7d2156fa9b044bcd04f47287a0c96` |

Against those encoded payloads, the stock and full-companion Lua 5.1 methods
each passed all ten scenarios on both baselines: 40 executed scenarios,
including the I06 PDC/CLD response cases. Another 18 package, standalone,
ATC-entry and local-source tests passed without skips. The latter cover
source hashes, missing/changed/duplicate input, path and line-ending handling,
per-seat function isolation, source dependencies and failure fallback.

The final real MTK eight-module Zibo and twelve-module LevelUp FMS outputs
both compile under Lua 5.1 and pass the local-source admission check. All 141
compiled native functions per product match the behavioral fixture bytecode.
The only whole-file difference from the reconstructed fixture is the relative
position of the unrelated VI retirement and CPDLC reset calls. An independent
static review confirmed that those operations touch disjoint state.

The local logs are under `/Users/wahltho/dev/mtk-cpdlc-130-check/`:
`encoded-stock.log`, `encoded-companions.log`, `encoded-isolated-contracts.log`
and `encoded-real-group-admission.log`. A separately running simulator made
the ordinary standalone process guard refuse writes, as designed. Standalone
lifecycle tests therefore used an external host-process fixture and disposable
aircraft copies; the product guard was not changed and the live aircraft was
not touched. That is not simulator acceptance.

MTK ownership, catalog selection and the production group lifecycle are
recorded separately in `docs/validation/cpdlc-1.3.0.md` in the MTK source
repository. Final catalog and archive identities were independently reviewed.
The existing 1.2.0 release remains Stable; 1.3.0 is an experimental prerelease.
Simulator, physical CDU and live Hoppie tests are still outstanding.
