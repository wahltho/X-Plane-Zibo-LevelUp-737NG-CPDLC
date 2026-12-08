# LevelUp datalink notification sound — 1.3.5

The native `B738_read_atis` weather-arrival path sets
`laminar/B738/fmod/ding_dong` for 1.5 seconds. Zibo .35 has a sound attachment
for this dataref. All five LevelUp S1.51C SND files instead expose the native
FMS notification event `/b737ng/equipment/alerts/fms_ding`, triggered by
`laminar/B738/fmod/fms_message`; none consumes `ding_dong`.

One exact five-line replacement in the LevelUp FMS output combines the native
FMC and datalink flags with `math.max`. It retains the existing FMC beep gate
and timers, so held or overlapping flags feed a single existing sound attachment.
The tone uses the native LevelUp FMS event; it does not claim Zibo's sound sample.
All 62 published 1.3.4 payloads remain byte-identical. Zibo's 60 operations are
unchanged; LevelUp uses 71 operations on the same six files with 63 payloads.
No sound-bank, SND, image, ACF or complete upstream Lua file is distributed.

Catalog 2.0.13 extends only the CPDLC allowed-comment ownership list, leaving
baseline identity, historical approvals, artifacts and other modules intact.
Actual MTK saved source proofs, original backups and group replay govern
migration; `predecessorBlockSha256` is not used as migration proof.

Qualification and exact final package/catalog hashes are recorded in Maintenance
Toolkit's `docs/validation/cpdlc-1.3.5-sound.md` and `.json`. Tests use preserved
original managed-file closures, all five actual ACF/SND variants and disposable
aircraft copies; SDK, HTTP and original-archive boundaries are stated there.
Audible simulator, physical CDU and live Hoppie/SayIntentions acceptance remain
open. No deployment or simulator operation is included in this release.
