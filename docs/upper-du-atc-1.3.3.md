# Upper DU ATC integration: 1.3.3 candidate

Date: 2026-12-06. Unreleased; no release, deploy, commit or simulator operation.

## Invariant and scope

The existing Lua `B738_atc_comm` publishes `laminar/B738/atc_message` for
pending ATC uplinks, including read OPEN/STANDBY messages needing a final
response. This work adds the missing declarative LevelUp panel consumer,
not an unread-only signal or another transport/provider implementation.
The initial Upper-DU-only scope retained all 60 Lua payloads. The user then
approved a separate Dual-CDU frame-isolation correction; only the UI payload
now changes, while the other 59 remain byte-identical to public 1.3.2.
See `fo-frame-isolation-2026-12-06.md` for its owner-chain evidence.
The neighboring ACARS annunciator is not part of this change.

Reference: private analysis
`Zibo Mod/Documentation/investigations/levelup_upper_du_atc_2026_12_06.md`.
Public starting commit: `14a60a19fea393deaacbe77c6d2d982f4e81defa`.
Original Zibo 4.05.35 `b738.acf` instrument at lines 49091-49111 specifies
position 1357/-40, EICAS/atc_message, SHOW_EQUAL 1, GLASS_AUTO, rheostat 4,
bus 3 and NO_CLICK. No plugin modification is needed.

## Closure Matrix

| Surface | Owning change | Required evidence | Status |
|---|---|---|---|
| Signal producer and Captain/FO acknowledgement | Existing native Lua; unchanged | Existing producer payload hashes, source trace | Reviewed baseline |
| Dual-CDU preview/publication isolation | UI-only frame transactions | Native opposite-page output, multipage VERIFY, errors and skipped updates | Source independently reviewed; final dry tests tracked separately |
| 737_60NG.acf | One bounded top-level instrument insertion | Original .50A/.51C, unique image/dataref, reverse byte equality | PASS payload dry checks; simulator open |
| 737_70NG.acf | Same | Same | PASS payload dry checks; simulator open |
| 737_80NG.acf | Same | Same | PASS payload dry checks; simulator open |
| 737_90NG.acf | Same | Same | PASS payload dry checks; simulator open |
| 737_9ENG.acf | Same | Same | PASS payload dry checks; simulator open |
| Existing texture pair | Read-only original assets | Complete supported .51C and .50A presence/hash proof | PASS; original files unchanged |
| Product applicability | Schema-6 root routes to hash-bound schema-3 sidecars | Zibo has only FMS; LevelUp has FMS plus five ACFs; corrupt route denied | PASS 51 Core cases and two actual route scenarios |
| Standalone fresh/update/verify/uninstall | Product selection and additive original backups | Real prior installer/state, idempotence, foreign text preserved, rollback | Open |
| MTK archive/provision/proof | Central product-route selector; root receipt hash retained | Historical manifests unaltered; selected module exactly revalidated | Open |
| Shared ACF ownership | Exact paths and consumer signatures | WB/FANS/SFP/GSE compositions preserved, no unowned adoption | Open |
| MTK Update/Repair/restart/Restore/Uninstall | Existing production transaction engine | Real Core replay from 1.3.0/1.3.1/1.3.2 and candidate | Open |
| Independent implementation review | Read-only reviewers | Findings closed against final source | Source reviews complete; test-oracle findings corrected and rereviewed |
| Visual/power/native plugin behavior | X-Plane | Five-variant pending/clear/power/switching scenarios | Not executed; runtime gate |

## Design Review

Independent read-only review by Linnaeus recommended explicit
`productManifests` entries bound by path, size and SHA-256. The actual group
product must be passed through provision and archive proof. An absent map
retains old behavior; a declared invalid route fails closed. Root manifest
hash remains the release receipt identity and binds the sidecar checksum.
New schema prevents an old client from silently applying FMS-only content.

A common conditional target referencing `fans-cdu` is invalid in the Zibo
group. Changing the catalog manifest path would break historical ZIP
reprovision. A required companion package would alter historical required
membership and therefore is not used. No generic planner redesign is needed.

## Gates

Source and focused dry tests are approved by the user's current GO.
No application/plugin build, release, deploy or commit is approved.
Dry evidence is not simulator proof. All final test logs, review findings,
source hashes and lifecycle outcomes are recorded below as they become available.

## Independent Implementation Reviews

- Carson reviewed the MTK selector/parser/import/proof chain independently
  of its author. No actionable P0/P1 findings; full review and source hashes:
  `docs/public-package-acf-1.3.3.md`.
- Linnaeus reviewed the public installer, additive ownership guard, legacy
  uninstall and final receipt closure independently of their author. No
  remaining P1. Three P2 coverage additions were requested and added:
  incomplete candidate receipt, untouched 1.3.2 direct uninstall, and final
  receipt-publication fault rollback. Their execution remains tracked below.

## First Red Runs And Owner Fixes

The initial exploratory run (11 tests, 310.283s) had two fixture/import
errors and two failures. It is not final-snapshot evidence.

1. Generator imported a script-only module name; changing to the repository
   package-qualified import restored both script execution and test import.
2. The direct-function rollback fixture passed macOS `/var` rather than the
   canonical `/private/var` path. The CLI already resolves the aircraft root;
   the direct test now supplies the same resolved production input. The
   symlink-rejection guard was not weakened.
3. During an additive update, the guard rechecked the first newly written
   owned ACF before the old one-file receipt could be expanded. It mistook
   its own transaction write for an unowned instrument. Admission now needs
   an unpatched journal before-image from this exact transaction; initial
   foreign signatures still fail. Finalization separately requires every
   newly written owned ACF to appear in the new receipt. No oracle was relaxed.

The isolated MTK Core-only routing/provenance suite passed 51/51 tests,
zero skips: `/Users/wahltho/dev/mtk-cpdlc-133-atc-check/schema-first/product-routes-first.trx`.
This compiles only the test runner and referenced Core, not the application
or plugin. Real transaction lifecycle and final public-suite results follow.

## Review-Driven Coverage

All four focused ownership/transaction additions passed in
`/Users/wahltho/dev/mtk-cpdlc-133-atc-check/public-review-cases.log` (66.208s):
mid-write rollback, final receipt-publication rollback, incomplete candidate
receipt rejection, and untouched published 1.3.2 uninstall. The resolved
root in the direct API fixture was independently confirmed to match CLI
behavior without weakening symlink protection.

MTK actual route scenarios passed for Zibo and LevelUp (325 assertions;
`routes-reviewed/results.json`, stable source/binary/input snapshot).
The strengthened oracle proves that nine corrupt cases per product reach
their particular parser/archive validation stage, not an earlier release pin.

The first lifecycle batch exposed another test assumption: an unchanged
Zibo 1.3.2 -> 1.3.3 Lua file does not reach a file-write fault checkpoint.
The real engine correctly takes its byte-identical receipt-update path.
The independent reviewer approved deriving the oracle from actual byte,
scope-directory and initial-backup differences. Mutating transactions still
must fault and roll back exactly; no-change transactions must preserve all
aircraft file bytes/metadata and directories while immediately publishing
the exact new source proof, also checked after catalog reload. Production
was not changed for this test-only issue. The `matrix-verified` batch was not
a completed green matrix: LevelUp later hit the fixture's expired catalog
freshness observation. The production 15-minute freshness gate correctly
rejected that operation. The fixture now reobserves the same hash-verified
immutable local catalog bytes immediately before operations, retains
approval/release pins, and excludes freshness errors from unrelated
negative-test oracles. No production TTL was changed.
After the user-approved UI addition, earlier Upper-DU-only batches were
retired as final-source evidence; the combined candidate is tested afresh.

## Combined Candidate Qualification

The additional UI fix and exact published-1.3.2 migration are independently
reviewed; final source/hash ledger and Lua dry evidence are in
`fo-frame-isolation-2026-12-06.md`. The frozen private fixture bundle is
`inputs-combined-qualified`; final actual-Core results belong to
`matrix-combined-qualified/results.json`, not to earlier stopped matrices.
Standalone CLI reruns must wait for a closed-simulator window because their
unchanged process guard correctly rejected writes during another task's
X-Plane restart loop. No real aircraft or simulator process was modified.
