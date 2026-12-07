# CPDLC 1.3.4 — Experimental Beta candidate (unreleased)

Completes the LevelUp Upper DU message indications. Version 1.3.3 added ATC MSG
but omitted the separate ACARS indication shown by native Zibo weather/AOC
messages. Version 1.3.4 adds that native ACARS consumer to all five LevelUp ACFs.

- ATC follows `laminar/B738/atc_message`; ACARS independently follows
  `laminar/B738/acars_message`. Reading an ACARS message does not acknowledge ATC.
- Reuse the stock ACARS PNG pair, native position, bus and lighting definition.
  The existing ATC payload and all 60 Lua payloads remain unchanged from 1.3.3.
- Add one bounded reversible ACF delta, preserving original backups, foreign
  configuration and companion patches through update and removal.
- Require MTK 0.33.0 and catalog 2.0.12. LevelUp S1.50 remains blocked in MTK.
  Zibo already has both native indicators and receives no ACF modification.

This candidate and catalog are local and unpublished. Use a separate aircraft
copy. Dry-test evidence and hashes are recorded in
[the ACARS qualification report](docs/upper-du-messages-1.3.4.md).
Simulator visuals, all-five-variant electrical/dimming and acknowledgement,
physical CDU and live Hoppie/SayIntentions acceptance remain open. No Stable
or live-flight acceptance is claimed.
