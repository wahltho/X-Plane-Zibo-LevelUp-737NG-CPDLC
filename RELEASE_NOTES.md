# CPDLC 1.3.3 — Experimental Beta

This unofficial source patch is an experimental test version for Zibo and
LevelUp 737NG. Test on a separate aircraft copy. Simulator, physical CDU and
live Hoppie/SayIntentions acceptance remain open; this is not a Stable release.

## Changes

- Add the native Upper DU ATC MSG instrument to all five LevelUp ACF variants.
  It uses the aircraft's existing stock textures and native ATC-message signal;
  no textures, ACARS instrument or complete aircraft files are included.
- Keep CPDLC preview and VERIFY work frames isolated between Captain and First
  Officer, preventing partial ATC page fragments on the opposite CDU.
- Select integrity-checked Zibo or LevelUp manifests from the same package.
  Zibo retains its 60 FMS targets; LevelUp also receives five bounded ACF edits.
- Retain the other 59 Lua payloads, including the 1.3.2 callsign recovery and
  transport fixes and the 1.3.1 XLua startup correction. No transport provider
  or credentials are substituted. FMC COMM ATIS is not added.

## Installation and updates

Use **MTK 0.33.0 or newer with catalog 2.0.11 or newer**. CPDLC remains the
optional, initially unselected `CPDLC FANS PAGES (Experimental Beta)` module.
Already selected installations use normal patch Update; no separate channel
switch is needed. Older Toolkit clients cannot interpret the routed source.

Standalone users run `check` and `install` from the complete extracted package,
using the same owner that created their existing installation. Updates from
published 1.3.0, 1.3.1 and 1.3.2 were tested. Keep receipts and original backups;
do not delete state to bypass a changed, incomplete or ambiguous block.

MTK qualification covers **Zibo 4.05.35** and **LevelUp S1.51C with Zibomod
4.05.35**. **LevelUp S1.50 remains blocked in MTK.** Its historical Standalone
baseline is separate. See [INSTALLATION.md](INSTALLATION.md) and
[README.md](README.md) for ownership and supported-baseline details.

## Validation and remaining gates

The combined candidate passed 32 Standalone lifecycle tests, 19 focused Lua
checks and two tests of exact MTK-installed FMS captures. Actual MTK cases
covered migration from the three published predecessors, companions, repeat,
Repair, Restore, Uninstall and rollback. The subsequent repaired-Core gate
passed 161 tests, eight copied Reset/Undo cases and eight managed lifecycle
cases across 1.3.2/1.3.3 and both products; all four S1.50 controls stayed
blocked without changes. These are dry tests on disposable aircraft copies.
The final release packaging check binds these results to unchanged runtime
files, manifests and all 61 payloads.

Runtime still needs ATC cue visibility/clearing, electrical/dimming behavior
on all five LevelUp variants, simulator loading/reloading, physical CDU and
live-provider tests. Follow [RUNTIME_TEST_PLAN.md](RUNTIME_TEST_PLAN.md).
