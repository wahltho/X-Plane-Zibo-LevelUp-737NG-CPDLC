# CPDLC 1.3.5 — Experimental Beta

Fixes the missing LevelUp notification sound reported after the ACARS visual
indicator was added in 1.3.4. The native FMS already raises its datalink chime
signal, but the LevelUp sound definitions only listen to the normal FMS sound
output. A bounded LevelUp-only Lua change combines those inputs at that output.

- ACARS/weather arrivals reach the existing LevelUp FMS notification event in
  all five variants. The existing FMC beep setting must be enabled.
- Normal FMC alerts remain supported. Simultaneous inputs use one sound output;
  the native timers clear it independently of unread message indications.
- All 62 existing payloads, the ATC/ACARS visual cues, companion patches and
  Zibo sound routing are retained. No FMOD banks, SND files, images or complete
  aircraft files are redistributed or replaced.
- Requires MTK 0.33.0 or newer and catalog 2.0.13 or newer. Refresh the catalog,
  update CPDLC and restart X-Plane. LevelUp S1.50 remains blocked in MTK.

This is an Experimental Beta. Offline Lua and actual MTK lifecycle qualification
are documented in `docs/levelup-sound-1.3.5.md`; they do not establish audible
simulator acceptance. Please verify notification sound and its volume in the
simulator on a separate aircraft copy. Simulator, physical CDU and live
Hoppie/SayIntentions acceptance remain open. No aircraft deployment is included.
