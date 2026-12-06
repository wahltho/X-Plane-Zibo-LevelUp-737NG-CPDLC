# CPDLC 1.3.2 — Experimental Beta

This unofficial source patch is an experimental test version for Zibo and
LevelUp 737NG. Test on a separate aircraft copy. Simulator, physical CDU and
live Hoppie/SayIntentions acceptance remain open; this is not a Stable release.

## Changes

- Recover a valid FMC callsign during cold start and after a HoppieBridge
  reset, without waiting for communication readiness or changing the flight
  number. Actual SEND readiness still controls transmission.
- Retire stale, unpublished controls when a new CPDLC logon is admitted.
  Accept LOGON ACCEPTED only after the current attempt was published;
  independent AOC/weather work and unknown occupied mailboxes are preserved.
- Refresh a request's VERIFY page after its own free-text edit or DELETE,
  preserve checks against stale external changes, restore abandoned requests
  through their editor and retain native NEXT/PREV page wraparound on both CDUs.
- Include the 1.3.1 XLua startup correction for the FMS load failure in 1.3.0.
  Captain/FO navigation and drafts remain separate over one shared session.
  No transport provider or credentials are substituted. FMC COMM ATIS is not added.

## Installation and updates

Use the same installer that owns the existing installation. Standalone users
run `check` and `install` from the complete extracted package; direct updates
include the published 1.3.0 and 1.3.1 versions. Keep the ownership receipts and
original backups. Changed, duplicate or incomplete owned blocks must be resolved
through the current owner before retrying; do not delete the state to bypass a guard.

MTK offers CPDLC as the optional, initially unselected
`CPDLC FANS PAGES (Experimental Beta)` module. Catalog 2.0.10 already supports
its release resolution; no new MTK app or catalog release is required for 1.3.2.
Once the package is available through that release feed, use normal patch Update
for an already selected module. There is no separate channel switch for this patch.

MTK qualification covers **Zibo 4.05.35** and **LevelUp S1.51C with Zibomod
4.05.35**. **LevelUp S1.50 remains blocked in MTK**; its standalone source
baseline is separate. See [INSTALLATION.md](INSTALLATION.md) and
[README.md](README.md) for supported baselines and ownership rules.

## Validation and remaining gates

Source review and focused Lua 5.1/LuaJIT tests cover startup, bridge recovery,
logon attempts, request verification and the native Captain/FO datalink pages.
These are local interpreter tests.

The actual MTK resolver, provisioner, group installer and state store passed
22 accepted MTK scenarios with 6,663 checks. These include fresh install,
updates from the unchanged public 1.3.0 and 1.3.1 ZIPs, repeat, Repair, Restore,
Uninstall, rollback and archive Reset/Undo on temporary aircraft copies with
relevant companion modules. Complete Zibo .35 and LevelUp S1.51C trees were
also exercised. Original backups, retained foreign changes and no-mutation
guards for manipulated/ambiguous blocks were checked. S1.50 stayed unchanged
as a blocking control. Standalone results are separate from this MTK evidence.

Simulator, physical CDU and live Hoppie/SayIntentions acceptance are still
required. Follow [RUNTIME_TEST_PLAN.md](RUNTIME_TEST_PLAN.md) before relying
on this Beta in a flight.
