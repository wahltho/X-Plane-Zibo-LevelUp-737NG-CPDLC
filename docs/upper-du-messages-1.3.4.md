# LevelUp Upper DU messages: 1.3.4 candidate

2026-12-07. Local source correction; no commit, publish, deploy or simulator
operation. Completes the missing ACARS part of the 1.3.3 ATC-only integration.

## Native and migration contract

The Zibo .35 ACARS instrument is retained line-for-line except its bounded
owned name. It uses POS 1357/-60, EICAS/acars_message, SHOW_EQUAL 1 on
laminar/B738/acars_message, GLASS_AUTO, rheostat 4, bus 3 and NO_CLICK.
The 21-line instrument is the final top-level sibling before PANEL_3D_END,
after all existing instruments. A unique END_GROUP/PANEL_3D_END boundary bounds
the delta. This preserves drawing order: the last hierarchy item draws on top
([Plane Maker manual](https://developer.x-plane.com/manuals/planemaker/)).
This preserves the complete published ATC replacement so both operations remain
idempotent and independently reversible. Reverse order removes ACARS, then ATC.

All 60 Lua payloads and the published ATC delta are unchanged from 1.3.3.
LevelUp's sidecar has 70 operations on the same six owned files; Zibo retains
60 operations on FMS only. One new payload is included with its module alias.
Catalog 2.0.12 adds ten ACARS ownership signatures without changing historical
approvals, baseline identity or original archive proofs. MTK remains 0.33.0.
Migration uses actual MTK saved ownership, original backups and group replay;
predecessorBlockSha256 is not an MTK migration contract.

## Qualification

Final local dry qualification passed: 32 actual MTK-Core lifecycle, ownership,
archive-routing and copied Reset/Undo cases, plus the real 2.0.11-to-2.0.12
saved-ownership transition. The latter preserves old ownership until Update,
then records the new twenty-signature contract and original backup paths.
All four predecessor package versions, minimal/full companions and every
LevelUp variant are covered. S1.50 remains an unchanged blocking control.

23 standalone/package tests and 221 focused Core/catalog/ownership/recovery
tests pass. Actual MTK full-group FMS captures pass 40 focused Lua executions
and eight complete FMS startup cases. The native Captain/FO acknowledgement
test distinguishes ATC and weather/ACARS unread state. SDK and network boundaries
remain fixture boundaries, not simulator or live-provider acceptance.

The four native ATC/ACARS PNGs are already in LevelUp's original S1.50 base
archive and are unchanged by S1.51C. Direct archive extraction matches Zibo .35
and the qualification fixture byte for byte; the CPDLC ZIP need not supply them.

MTK conservatively blocks post-install changes to a managed ACF without writing
Aircraft, state or backup files. Unrelated customer files remain preserved.
The standalone installer's exact-block reversal can retain an unrelated suffix;
its success does not relax MTK's whole-file generation/backup contract.

See Maintenance Toolkit's `docs/validation/cpdlc-1.3.4-acars.md` and `.json`
for the final ZIP, manifest, payload, catalog, native archive and log hashes.
The evidence root is `/Users/wahltho/dev/cpdlc-134-acars-1hzj4kic`.
Simulator display/lighting/bus, physical CDU, live Hoppie/SayIntentions and flight
acceptance remain open independently. No commit, release or deployment.
