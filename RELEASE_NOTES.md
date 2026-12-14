# CPDLC 1.3.7 - Experimental Beta

Corrects inherited METAR completion, repeat requests, multi-ICAO progression
and ATC ATIS completion timers. Visibly unrelated weather reports remain
readable ACARS information without completing a different request or
controlling CPDLC sessions, responses or route clearances.

- Preserves `hoppiebridge/*`, CPDLC/TELEX and `SERVER/inforeq` weather requests.
- Optional Helpers own provider selection, credentials, HTTP and translation.
  Neither YAL nor the private C++ port is a runtime dependency.
- Emptying the outbox means Helper takeover, not confirmed network delivery.
- Late replies after invisible request changes cannot be correlated reliably;
  no new request/ACK interface is required for this integration.
- Retains Captain/FO separation, LevelUp Upper DU cues and DingDong assets.
- Updates exact published predecessor blocks only; modified blocks fail closed.
- Requires MTK 0.33.0 and catalog 2.0.17; S1.50 remains blocked in MTK.

See [the qualification report](docs/helper-weather-1.3.7.md) for independent
review and isolated interpreter/installer/MTK lifecycle evidence.
Simulator, physical CDU and live Hoppie/SayIntentions acceptance remain open.
Restart X-Plane after updating. This publication does not deploy installed
aircraft or settings.
