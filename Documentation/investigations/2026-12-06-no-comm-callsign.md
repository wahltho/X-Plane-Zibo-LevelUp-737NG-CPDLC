# NO COMM / Callsign Bootstrap

## Scope And Snapshot

User GO: analyze/fix the public Lua patch with HoppieBridge and SayIntentions,
independent review, focused dry tests; no release/deploy. No commit/push or
Git-topology action. Public canonical repository on main, clean starting HEAD
`866ed808d37f62e622d0745ac04c239b4d1fdd5c`, experimental version1.3.1.
The latest user instruction adds a companion C++ owner-chain analysis/fix in
the private canonical main checkout. Maintenance Toolkit catalog/Core remain
outside this fix. Private unrelated copy-protection changes are left untouched.

Discord report, ChangeinC, December5 2026 23:21 Europe/Berlin: initialization
Error0 no longer occurs; SEND gives NO COMM; HoppieBridge displays waiting for
callsign; uses SayIntentions. The user's bridge version/configuration/logs
have not been supplied. A general patch defect can be confirmed without
pretending to have reproduced that user's HTTP traffic.

## Sources

| Source | Fingerprint / reference |
|---|---|
| Current shared Lua | SHA256 `9435e322f3b7e9d4aeafe7cac7f5effe5d16d3370ebf30ec20b9bb3686fd41dc` |
| Zibo4.05.35 reference | SHA256 `ff313b0e88c62845ad1c4a2b1f4bd599f57d8799e8d6707bfc10a3369fd63a8e` |
| LU V2.S1.50 reference | SHA256 `757057120c2953a9cdefbfebcd593bdb4fd9636721328fb1ce6d6550f8f49384` |
| Biuti HoppieBridge v2.2 | Commit `4a605e5e001ac518dc04889e39c387e95626d7d8`; Python SHA256 `4b16d76e0986c893acd0ec54cd9eb28e0996864ebaa448c2049b2d0c36286f10` |

Primary bridge source:
https://github.com/biuti/HoppieBridge/blob/4a605e5e001ac518dc04889e39c387e95626d7d8/PI_HoppieBridge.py
(reference downloaded unmodified to `/tmp/cpdlc-HoppieBridge-4a605e5.py`).
Reference aircraft remain read-only. No DLL/RE path is needed for this owner.

## First Wrong State / Target Invariant

Native .35 `B738_atc_comm`, lines125339-125355: derive effective flight ID
from explicit `atc_flt_num`, otherwise `flt_num_x`. A nonempty identity is
written to `HBDR_send_callsign` when `HBDR_ready` is nonzero, independently of
`HBDR_comm_ready`. Only then update `hbdr_callsign_old`.

Patch `D.before_tick` sets `hbdr_callsign_old=callsign()` before that native
publisher. This was intended to protect an occupied envelope's identity, but
suppresses the initial identity write as well. `D.flush` writes callsign only
after `ready()` requires `HBDR_comm_ready`. Thus the first divergence is a
suppressed identity publication, before packet construction or SayIntentions.

Bridge `loopCallback`1226-1235 consumes `send_callsign`, publishes current
`callsign`, clears the request, then refuses processing if identity is empty.
Only a successful initial poll sets `comm_ready` in1133-1138. Therefore waiting
for communication readiness before publishing callsign creates a cycle.
Bridge power/logon blockers1205-1223 and real communication readiness remain
authoritative: the Lua patch must not force them true.

Correct invariant: valid identity bootstrap/recovery does not require network
readiness. Actual messages still do. An occupied own mailbox keeps its accepted
envelope callsign through external takeover; an unknown/partial occupied
mailbox is not adopted or overwritten. Empty mailbox permits the latest valid
FMC identity. Request/acknowledged values determine retry without blind packet
retransmission. Captain/FO use the same backend identity.

## Closure / Pre-Patch Matrix

| Owner surface | Failure/risk | Required target / evidence | Status |
|---|---|---|---|
| Effective identity inputs | Explicit override vs flight-number fallback, invalid/empty input | Preserve native precedence; no placeholder identity | Source traced; test pending |
| Bootstrap publisher | Marker suppresses first write | Publish with bridge ready and comm not ready | Confirmed parity gap; patch pending |
| Readiness consumer | Removing gate could send while bridge unavailable | NO COMM until actual readiness; no sequence/store/timer commit | Retain gate; regression pending |
| Bridge consumption | Input cleared on takeover; bridge reload resets identity | Recover without requiring flight-ID edit; avoid acknowledged duplicate requests | Test pending |
| FIFO/occupied mailbox | Identity edit could re-label accepted message | Own envelope identity held; unknown partial tuple unchanged | Existing hardening retained; regression pending |
| Generation/reset | Unpublished old envelopes survive identity switch | Existing invalidation, weather and response owners preserved | Existing focused cases; rerun pending |
| Captain/FO | Shared publication but private UI drafts | Both native LOGON and AOC sends work after readiness | Test pending |
| SayIntentions | Confusing transport/server configuration with Lua defect | No provider guessing, API-key/callsign substitution or SI-specific routing | Primary review pending; user's live setup unproven |
| Standalone update | Both released1.3.0/1.3.1 shared bodies differ from new source | Exact normalized predecessor hashes, in-place order, no drift/duplicate adoption | Plan pending review |
| MTK boundary | New marker or operation would need catalog changes | Same58 markers/60 ops; existing MTK predecessor reconstruction retained | Source contract check pending; no fresh MTK runtime claim |

## Planned Diff Scope

- `src/cpdlc_dual_shared.lua`: small shared callsign synchronization owner;
  bootstrap before native suppression and after tick/flush, independent of
  comm readiness; retain envelope binding, queue and real send gates.
- `tools/make_patch_payloads.py`, `patchlib.py`, shared payload and manifest:
  unreleased1.3.2 candidate. Declare exact normalized hashes for published
  1.3.0/1.3.1 predecessor blocks instead of reconstructing old source from
  the now-changing new module. In-place replacement/removal only; unknown,
  partial or duplicate blocks still fail. No new Toolkit operation/marker.
- Existing focused Lua scenarios and migration/update/package tests: cold
  bridge, delayed readiness, callsign writers/reload, occupied tuples,
  negative controls, both seats/baselines and exact predecessor upgrades.
- README/changelog/runtime/evidence: state unreleased candidate and limits.
  No startup native extractor redesign, HTTP client, transport retry redesign,
  tablet/reference-aircraft/MTK catalog edits or release archive build.

Independent readiness review is requested before behavioral edits. A final
independent actual-diff review and focused dry results are mandatory for closure.

Readiness review (Euclid): GO for the scoped helper and exact hash migration.
Required refinements incorporated: independently verify occupied tuple
ownership (a published pointer alone is insufficient); conflicting pending
identity must be corrected even if the active identity is already correct;
validate migration metadata before no-op; retain all real message send gates.

Primary SayIntentions contract: biuti bridge direct integration uses
`https://acars.sayintentions.ai/acars/system/connect.html` with the SI ACARS/API
key, not a Hoppie key. The Lua patch neither selects a server nor substitutes
credentials. Independent research also checked v2.3-beta.2 commit
`0f4fc1e3302c8312893ef7e35fdbdaaa828f0154`: same identity bootstrap dependency.
Sources: https://kb.sayintentions.ai/article/integrate-with-sayintentions-ai-acars-cpdlc
and https://kb.sayintentions.ai/article/cpdlc-troubleshooting . The actual user's
bridge version, provider configuration and live session remain unverified.

## Companion C++ Check And Ownership Handoff

Private canonical main snapshot `69843be92f08bf8be3369e03b4d122b32c1db8d5`.
No C++ source/test writes or plugin build were made by this chat. User explicitly
assigned implementation-review ownership to chat
`01a24a1f-c00c-7112-8180-d04127553409`; two messages delivered the findings and
the independent Hume review. No competing FMS writer was started here.

| Surface | Concrete source | Finding / classification | Next owner |
|---|---|---|---|
| Cold identity publication | `zibomod/fms.inc:2675,11420`; `zibomod/zibomod.cpp:3680` | Already independent of communication readiness; embedded provider consumes identity before prerequisites/poll. `parity`, exact public bootstrap bug absent. | Preserve |
| Pending versus active identity | `fms.inc:2692`; `zibomod.cpp:2873` | Active A + desired A + pending B incorrectly returns; provider consumes B. Confirmed P1 behavior defect; required correction is `intentional-fix`, not a proven gap against native Lua. | Named port review chat |
| Published envelope identity | `fms.inc:2675`; `zibomod.cpp:3733` | Changed FMC identity is published while accepted tuple remains occupied; HTTP admission takes current callsign, potentially relabeling old packet. Confirmed P1 behavior defect; correct envelope binding is `intentional-fix` over native upstream. | Named port review chat |
| FIFO and result lifecycle | `fms.inc:2749,6893`; `zibomod.cpp:3425` | FIFO entries contain only target/type/packet; reset clears FIFO, but results check transport generation, not session identity. Same owning identity chain remains open, not fixed by just adjusting the early return. | Named port review chat |
| Reset test oracle | `tools/tests/fms_datalink_aoc_free_text_fixture.cpp:1684` | T14 clears mailbox via fixture helper before final assertion; does not prove retirement of an already published packet. `unclear` validation coverage, not simulator evidence. | Named port review chat |

The independent recommendation is an atomic identity/session/admission owner
through queued and published envelopes and HTTP jobs/results, with token-matched
completion and retirement of obsolete own work, never foreign tuple adoption.
Architecture need not match Lua. This is a recommended owner invariant, not a
premature claim that any specific epoch/token implementation is mandatory.
Direct SayIntentions support/configuration is not inferred from the public
bridge report. Provider expansion is outside this confirmed fix.

## Review Corrections And Negative Controls

- Original installed1.3.1 with the new regression: both stock baselines fail
  at the first suppressed identity write (`TEST123` expected, empty actual),
  ordinary Lua5.1; the ten pre-existing scenario groups remain green.
- One exploratory run overlapped payload regeneration and observed an expected
  fingerprint mismatch; it is invalid mixed-snapshot evidence, not a Production
  regression or a PASS. All final runs must use the settled manifest/payloads.
- First candidate's bootstrap/recovery/native LSK cases pass until the new
  absent-provider negative enters stock `HBDR_ready > 1` with nil. This stock
  assumption is not the shared helper's contract. The missing-ref test now
  calls the actual shared `D.flush` owner; full native tick/LSK tests still use
  real declared refs (including ready0 and comm0). No claim that this patch
  repairs all upstream missing-provider startup behavior.
- Independent actual-diff review found P1: after a contradictory tuple, a later
  partial clear could re-adopt ownership. Source now retires `D.published` on
  contradiction until full clear. A regression against the preceding generated
  candidate reproduces `FOREIGN123` expected / `TEST123` actual on both stocks.
  No oracle was weakened. Final regeneration/retest remains pending.
- Follow-up actual-diff review closed the remaining disabled-state transition:
  ownership validation/retirement must occur before availability guards, while
  writes remain gated. A disabled contradiction followed by partial clear and
  re-enable now has an explicit scenario. Independent Source GO on
  `1a143e5a7419993c751197760e88f7460fa4d70c03363aee062f4e0179a8d4e1`;
  final payload generation and tests are separate gates.
- The broad interim installer run was deliberately interrupted (Exit130) after
  four completed green methods to freeze the review correction and focus final
  checks on real1.3.0/1.3.1 updates. It is not a full-suite PASS. The earlier
  guard snapshot also reproduces the disabled-state defect; its green startup/
  package rows are not substituted for final-snapshot results.

## Runtime Gate

Local interpreter tests model the pinned bridge dataref contract, not HTTP
success, provider authentication or a flight. Live acceptance must still check:
both CDUs from a cold bridge; readiness delayed/failed; same-ID bridge reload;
FMC fallback and explicit ID; LOGON then AOC telex; SI endpoint/API key separately;
occupied own and unknown tuples; aircraft reload/reset and provider enable.
No live requests, credentials, deployment or release were performed.

## Final Frozen Result

Unreleased1.3.2 source candidate, canonical public main remains at starting
HEAD `866ed808d37f62e622d0745ac04c239b4d1fdd5c`; all changes are uncommitted.
Only the shared runtime payload changes among patch files. The large JSON
deletion removes the duplicated1.3.0 predecessor body in favor of exact hashes;
it is not removal of an aircraft feature. All other custom modules/operations
and the 58 marker pairs / 60-operation ownership contract are retained.

| Frozen input | SHA256 |
|---|---|
| Shared Lua source | `1a143e5a7419993c751197760e88f7460fa4d70c03363aee062f4e0179a8d4e1` |
| Shared payload JSON | `3cd52d01788bce5fe7ae58f8dc36f08c1878e14ad3941a6943036429c9c54d62` |
| Patch library | `fd3dde5e7aafcc88269aed022f0a30b0336f185539e962d267ce3b2c187142fa` |
| Package manifest | `a1e5e27bf28f907580044377d21d0696775eeb3e8df0abdde85016e62c624dc9` |
| Lua scenarios | `37603cffd9712c10bf59e96425b9dd171055cadf74f83d8498253cc92d7d3b13` |
| Frozen1.3.1 upgrade fixture | `a9606cb4b52fb99620296a4b7e8c1ee18ac030b1d32c6702f8b712502c9dbfdc` |
| Installed Zibo.35 result | `cc759db283d8a797632aa1d5a043f72944b454e5fd7d8b614aa63b509d38400c` |
| Installed LU S1.50 result | `69d5d99078920d6eb50d001e7b40cbd03d683e53362c32a904c375e5e20c3519` |

Hashes above are identical before and after the final tests. Independent source
and payload review GO: reconstructed module equals the reviewed Lua byte for
byte, manifest payload size39,974 and hash match, no remaining material blocker
in the scoped source/migration diff. Independent final result GO confirms all18
methods and unchanged frozen hashes; repository log copies match the originals.

| Final check | Result / exact scope |
|---|---|
| Focused Lua runtime | PASS:11 scenario groups on each of two stock baselines and two companion-source environments =44 group invocations, LuaJIT2.1 / Lua5.1 language. Companion blocks are reapplied to cached MTK sources, not a new MTK transaction. |
| Native LOGON and AOC | Both Captain/FO: cold NO COMM has no session/store/sequence mutation; identity alone cannot send; real readiness allows LOGON and original-target/original-text telex. |
| Identity lifecycle | Explicit/FMC fallback, same-ID bridge reload, enable/disable, invalid identities, no acknowledged duplicate writes, conflicting pending identity and fresh full-clear recovery PASS. |
| Envelope ownership | Own partial tuple retains admitted callsign; unknown tuple is untouched; observed contradiction retires ownership, including while disabled; later partial clear cannot re-adopt it. PASS. |
| Missing refs | Actual shared flush refuses safely without manufacturing refs. The stock native tick's separate missing-ready assumption remains outside this proof. |
| Existing guarantees | The ten unchanged scenario groups pass: UI/drafts, response/store, takeover/admission, parser/reset, AOC DELETE, protocol and Intentional Fixes behavior. |
| Whole-FMS startup | PASS:3 stocks x2 real initializers x3 cases =18 replays:12 successful starts,6 expected registration-failure controls. SDK boundary is adapted, no flight_start/physics. |
| Migration/package units | PASS:9 marker/migration methods +2 package methods, including LF/CRLF, final newline, duplicate/partial/drift rejection, metadata validation before no-op, payload integrity and ownership. |
| Actual1.3.0/1.3.1 updates | PASS:4 methods, two predecessors x3 aircraft inputs for lifecycle, plus changed-block guards.1.3.0 is the hash-pinned published ZIP;1.3.1 is the pinned source commit's real installer, not a synthesized receipt. |
| Upgrade side effects | Original backup unchanged, unrelated edit retained, verified and repeat install idempotent, uninstall returns original+unrelated edit; drift failure leaves files unchanged. |
| Diff hygiene | `git diff --check` PASS. No reference aircraft writes. |

Final invocations use `tests/test_dual_cdu.py`, only the baseline/control method
of `tests/test_xlua_startup.py`, `tests/test_marked_migration.py`,
`tests/test_package.py`, `tests/test_v130_update.py` and
`tests/test_v131_update.py`. All required reference/resource environment inputs
were present. Runtime/units:14 methods,0 skips,175.895s, Exit0. Published/frozen
upgrade checks:4 methods,0 skips,260.290s, Exit0. Total18 focused methods PASS.
The interrupted older1.1/1.2 combination sweep is not claimed complete; neither
is the full repository suite or new1.3.2 MTK lifecycle qualification.

Durable logs in [the evidence directory](no-comm-callsign-2026-12-06/):

| Log | SHA256 |
|---|---|
| `cpdlc132-runtime-frozen.log` | `e811ffabd3f547c79c91a55cae05d1d1ae2342b66b834a27c632f3957c54f5e0` |
| `cpdlc132-upgrades-frozen.log` | `1f2bc698ddf19e5330db1485a416e789ad268d46ef3cfd399a10dc8f9bb6cf2a` |
| `cpdlc132-guard-negative.log` | `29bdd34bd463ba9d8c05e3228d9c528f8482478c1b9a396dbd2f18f9319c4d09` |

The last log is an expected red control against the preceding guard order on
both stocks, not a failing final candidate. All final test logs are green.
Status: scoped public source patch complete, independently source-reviewed and
focused dry-tested; private C++ findings delivered to the assigned review chat
with implementation closure not verified by this chat. Live provider/simulator/physical CDU acceptance remains
open. No claim of whole-domain ACARS/CPDLC parity or holistic runtime closure.
No plugin/release build, release, deploy, commit, push or Git-topology action.

Final independent result review also confirms the exact upgrade cardinality:
6 lifecycle combinations (two predecessors xthree stocks) and2 Zibo-only
drift/no-write controls. No remaining blocker in this scoped source/dry result;
the external acceptance limits above are not waived.
