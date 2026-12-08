# CPDLC 1.3.6 — Experimental Beta

Corrects the LevelUp ACARS/weather notification tone reported after 1.3.5.
The previous fallback played the native FMC beep. This release uses Zibo's
identified `DingDong` sample (mono, 48 kHz, 1.546667 seconds), encoded losslessly
in a dedicated, one-event `CPDLC_Datalink.bank`.

- Adds the bank and bounded SND/GUID bindings for all five LevelUp variants.
- Retires the exact 1.3.5 Lua fallback and preserves ordinary FMC alerts.
- Uses LevelUp's existing FMS mixer bus and the existing FMC beep enable setting.
- Keeps native sound banks, ATC/ACARS visuals, companion modules and Zibo routing.
- Requires MTK 0.33.0 and catalog 2.0.15; S1.50 remains blocked in MTK.

Verification is deliberately limited to the changed sound and its installation:
source rebuild, exact PCM identity, offline FMOD playback with original LevelUp
banks, and the 1.3.5 update/removal path in disposable aircraft copies. See [the qualification report](https://github.com/wahltho/X-Plane-Zibo-LevelUp-737NG-CPDLC/blob/v1.3.6/docs/levelup-chime-1.3.6.md) for results and hashes. Offline playback establishes
sound identity, not simulator or real-aircraft acceptance. Simulator, physical
CDU and live-provider acceptance remain open. No aircraft deployment is included.
