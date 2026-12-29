# CPDLC 1.3.10 Experimental Beta

The matched PREDEP clearance stays actionable after the uplink counter
expires. The original request deadline still applies to initial matching.
Withdrawal and reset retire the clearance. ATN requires COM3 before
handoff. A response already handed to the bridge cannot be sent twice.

* ZIP: `6f9443b7c6882b3815dccc042ad8d2856ea3eda5d0e8cf7618849045f1e57ca6`.
* Root manifest: `7f02e9b97742d64e4b3588f2c21c51e61cdf59ffe5253df7c4b9995d511b88ca`.
* Published predecessor 1.3.9: `335f3f5541f1978c2fa1c5450922af211a7e49f90455a39c22d99c0b021e40eb`.
* MTK catalog 2.0.25: `2e771b6eda36ceabb5209a5076cc32e7ab88b429a2a72ecb29b13eaa50496f23`.

The 156 unique archive entries passed CRC and byte comparisons with the
release source. The root, LevelUp and Zibo manifests verified 60, 69 and
60 payloads respectively. Independent review checked the state transitions,
the exact predecessor hashes, the archive, and MTK version ordering.

The LuaJIT replay applied the archived operations to Zibo 4.05.35 and
LevelUp 2.S1.51C. Both seats passed the EDDK wire sequence without logon,
the 90-case PREDEP corpus, response contract and intentional response
scenarios. This includes late replies, STANDBY, cancellation, reset and
COM3 loss before and after bridge handoff. The FMS-only result matches
[SOURCE.md](../../SOURCE.md) on both aircraft.

The isolated standalone migration from 1.3.9 checked repeat installation,
verification, backup retention, exact uninstall and rejection of altered
owned modules. Older 1.3.2, 1.3.3 and 1.3.4 migration checks compare the
four updated Lua modules with a fresh install and preserve unrelated data.
The 41 package, migration, ownership and lifecycle tests passed across
the initial run and targeted reruns. The historical tests initially lacked
the newer LevelUp FMOD inputs and expected older Lua changes. The reruns
verified all four module identities, exact owned paths and original backups
without changing the frozen archive or relaxing the installer checks.
The [release notes](../../RELEASE_NOTES.md) describe the remaining limits.
No installed aircraft, simulator, physical CDU or live provider was used.
