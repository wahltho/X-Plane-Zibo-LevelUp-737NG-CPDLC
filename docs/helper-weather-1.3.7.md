# 1.3.7 Helper/weather qualification

## Scope and compatibility

Two runtime modules change: `cpdlc_dual_shared.lua` and
`cpdlc_dual_protocol.lua`. The existing public bridge contract is unchanged.
HTTP, provider selection, credentials and weather translation belong to the
optional Helper. Neither YAL nor the private C++ port is required.
Outbox clearing is takeover, not server delivery. Visibly mismatched report
kind/ICAO cannot close the active request. Invisible changes cannot be
correlated reliably without a request identity; no new API is required here.

## Verification

Native-source interpreter tests use Zibo .35 and LevelUp S1.50A. MTK lifecycle
checks use Zibo .35 and LevelUp S1.51C managed-file closures, including all five
LevelUp variants. Only isolated copies are written; installed settings and
aircraft remain untouched. Existing strict ownership and foreign-edit guards
are preserved. The final interpreter run passes 20 unittest methods, including
30 Lua scenario groups on each of two baselines, with zero skips. The exact
published 1.3.6 standalone update/repeat/verify/uninstall and changed-owned-body
refusals pass on isolated Zibo/LevelUp copies.

MTK release gates cover both products with minimum and all companion selections:
published 1.3.6 installation, historical pinned Repair, rollback, Update,
reload/repeat, current Repair, Restore, fresh Install and Uninstall. LevelUp
also checks CPDLC deselection/reselection and all five variant repairs. The
release must not publish until those gates and final archive provisioning pass.
Exact receipts are recorded in the source investigation and Toolkit validation
document. A docs-only final repack must retain every tested runtime and
manifest byte and bind the final archive through Production provisioning.

Detailed source audit: `Documentation/investigations/2026-12-14-helper-si-qualification.md`.
Release receipt: `Documentation/investigations/2026-12-14-release-1.3.7.md`.
Simulator, physical CDU and live-provider acceptance remain open.
