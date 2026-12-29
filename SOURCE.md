# Source and owner evidence

## Target baselines

The deltas were derived from locally preserved, untouched stock aircraft
files. Complete upstream aircraft scripts, ACFs and native sound banks are
not distributed by this repository.

| Baseline | File | Source SHA-256 | 1.3.10 installed SHA-256 |
|---|---|---|---|
| Zibo B737-800X 4.05.35 | `B738.a_fms.lua` | `ff313b0e88c62845ad1c4a2b1f4bd599f57d8799e8d6707bfc10a3369fd63a8e` | `eaf57cf90a1319c8926990f17c5b9267a8b34f89726f9de0e5e0f4e8738bf916` |
| LevelUp 737NG Series V2.S1.50 | `B738.a_fms.lua` | `757057120c2953a9cdefbfebcd593bdb4fd9636721328fb1ce6d6550f8f49384` | `3fb9470172ce050bbcd6e348de0267e34b683d5bb940b75fa7363cea2599973f` |
| LevelUp 737NG Series V2.S1.51C | `B738.a_fms.lua` | `ff313b0e88c62845ad1c4a2b1f4bd599f57d8799e8d6707bfc10a3369fd63a8e` | `eaf57cf90a1319c8926990f17c5b9267a8b34f89726f9de0e5e0f4e8738bf916` |

These are 1.3.10 FMS-only product-pipeline hashes, before companion modules.
S1.50 is a preserved source/standalone comparison baseline; MTK admits only
LevelUp S1.51C with Zibomod .35 and keeps S1.50 blocked. No aircraft file was
written while calculating these hashes; they are not simulator evidence.

All three baselines use CRLF in `B738.a_fms.lua`; the installer preserves the
target's existing convention. LevelUp V2.S1 contains no CPDLC code and is not
a baseline.

## Owner chain

```text
Hoppie transport plugin -> hoppiebridge/poll_message_*
  -> parse_cpdlc()            (response attribute, block 1)
  -> atc_msg_* arrays         (message store)
  -> B738_atc_comm()          (response commit, block 2; message timers, block 4)
  -> dl_cpdlc_message()       (CMU message page prompts, block 3)
  -> dl_menu()                (DLNK-APPLICATION MENU, block 5)
```

The earlier 1.2.1 pipeline on `B738.a_fms.lua` had 17 operations: one
`exact-text-replacements-v1` payload with eight real replacements (five
behavior fixes, two `PROCEED DIRECT TO` parser fixes, the display overlay
hook) and 16 `insert-marked-block-v1` payloads (12 one-line LSK hooks,
PREV/NEXT need none because the pages set `max_page_buf`; the `dlnk_in_use`
hook; the page module `src/cpdlc_patch_module.lua`; and the additive AOC
free-text module `src/cpdlc_aoc_free_text_module.lua`; and the ATC-entry module
`src/cpdlc_atc_entry_module.lua`, inserted last before `B738_fmc_disp_capt()`).
The original 16 published payloads remain unchanged. The generator in
`tools/make_patch_payloads.py` checks anchor uniqueness and result idempotency
when run. The 1.3.0 construction, review and test evidence is recorded in
`Documentation/investigations/2026-12-01-fo-cpdlc-implementation.md`.
The modules only call stock functions and globals
that exist in both baselines (`atc_msg_shift`, `send_cpdlc`,
`find_act_route_wpt2`, `create_legs_abeam_list`, `rte_copy`, `rte_paste`,
`lat_lon_legs2/8`, `add_fmc_msg`, `null_fmc_disp`, `reset_fmc_pages`,
`send_telex`).

The ATC-entry module intercepts Captain LSK 2L only on the FANS DLNK menu,
retains `MCDU_IN_USE` admission and delegates every other key to the existing
AOC/CPDLC wrapper. It mirrors the native ATC-key session/message routing,
except that stale/empty message cues safely open the ATC index. It does not
call the CRZ/ATC command (which is CRZ on a classic CDU), send data or change
FO state. See `Documentation/investigations/2026-12-01-dlnk-atc-routing.md`
for the owner-chain evidence and open FO extension.

## Dual-CDU experimental release

The 1.3.0 release adds a bounded local-source loader in
`src/cpdlc_dual_native.lua`, independent function environments per CDU and
shared transport/store/protocol modules. `tools/dual_cdu_codegen.py` generates
hash-bound selectors and small correction deltas. At aircraft startup the
loader reads only the installed FMS script, verifies the selected source and
compiles the required functions in memory. Complete upstream function bodies
are not shipped. The local generator's `reference_only` mode is a development
oracle and is never an archive input. Native branch contracts are compared
between both supported baselines before payload generation. New hooks own
both sets of LSKs, navigation, physical ATC entry, selection, rendering and
reset/tick boundaries. The native FO DEPART cross-seat dispatcher leak is an
explicit additional exact-text correction, not an edit to a published block.
No complete upstream aircraft file is shipped. Reference Lua stays untouched.
The independent draft behavior is a simulator extension, not a verified
airline/OEM UI configuration. Available bridge datarefs prove mailbox takeover,
not network delivery. Runtime acceptance remains separate from static/dry proof.

Local-source 1.3.0 candidate fingerprints (not simulator evidence):

| Baseline | Installed SHA-256 |
|---|---|
| Zibo4.05.35 | `0b38929abfc5dd0f3dd80a0df04fc8dc7d43f4dda7e825aec92ad5c079d09bd1` |
| LevelUpV2.S1.50 | `d45061ca881801883ac9c44bb23388931dbb189950db4fe8bc9a6c211656ac0a` |

The 60-operation package keeps all previously published payload bytes and
adds explicit reference-presence handling for valid MIN0 responses. See the
implementation evidence for review corrections, executed tests and limits.

MTK integration was tested separately through its production group installer
on Zibo 4.05.35 and LevelUp S1.51C. Catalog 2.0.10 retains historical 1.2.0
bindings and adds 1.3.0 as an experimental Beta. The local-source distribution correction changes four new payloads and their
manifest hashes; the original 16 published payloads remain unchanged. Lifecycle
evidence is in the MTK source repository at `docs/validation/cpdlc-1.3.0.md`.
No simulator, physical CDU or live Hoppie acceptance is claimed.

## 1.3.1 startup correction

Version 1.3.1 registers `cpdlc_dual` through XLua's `raw_table` API before
creating it. Without that registration, the 1.3.0 shared table is wrapped by
XLua and the FMS load fails. Only the shared-module payload changes; all
other payloads stay byte-identical to public 1.3.0. Its exact old shared block
is retained as a supported standalone migration, with original backups kept.

1.3.1 standalone installed FMS fingerprints (historical, not 1.3.2):

| Baseline | Installed SHA-256 |
|---|---|
| Zibo4.05.35 | `6b2989415b8210497c5025140a4d3d6d41acf7bcc8e980eb44e1a26e1dbfa693` |
| LevelUpV2.S1.50 | `4e4aa94b8774d2c887d4f2458c1cd6df7a9b215520edd86758e0d79fe9d4f451` |

Full-FMS load, standalone upgrade and MTK group lifecycle results are in
`Documentation/investigations/2026-12-02-cpdlc-xlua-startup.md`. These remain
local interpreter and installer tests, not simulator or live Hoppie evidence.

## 1.3.2 Experimental Beta

Version 1.3.2 retains the 1.3.1 XLua startup correction and changes the shared,
protocol and dual-CDU UI payloads for callsign recovery, logon-attempt isolation
and request verification/navigation. The manifest declares 60 payloads and
58 marker pairs; its hashes identify the current payload bytes. The older
installed fingerprints above are not fingerprints of 1.3.2.

Standalone migration recognizes the exact published 1.3.0 and 1.3.1 shared
blocks. MTK uses its recorded managed file and original backup to recompose
the group transactionally; its insertion handler does not evaluate
`predecessorBlockSha256`. These are separate migration contracts.

The actual MTK lifecycle was qualified with both published predecessors on
Zibo 4.05.35 and LevelUp S1.51C, with companion modules. LevelUp S1.50 remains
an unchanged negative control for MTK. The MTK source repository records the
dry-test evidence in `docs/validation/cpdlc-1.3.2.md`. Simulator, physical CDU
and live Hoppie/SayIntentions acceptance remain open.

## Reference implementation

The behaviors mirror the verified C++ fixes in the WahlthoMod plugin
(`zibomod/fms.inc`, review of 2026-09-09): response attribute default,
STANDBY persistence and prompt gate, uplink abort timer, the datalink menu
ATC prompt and AOC free text.

## Source admission at startup

The loader uses the aircraft path already bound by the FMS and a fixed
`plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua` suffix. Reads are binary and
bounded to 16 MiB. It normalizes line endings, strips only declared CPDLC
blocks, checks function arguments, branch conditions/counts, dispatch and
SHA-256 values, and then applies the small deltas in memory. A source change
outside those selected bodies does not invalidate unrelated patches.

Intentional Fixes I06 is byte-identical in releases 0.1.1 through 0.1.4.
Its reviewed variants have separate source hashes. When a variant needs
`cpdlc_effective_rsp`, that helper is also verified and locally cloned.
Missing, duplicated or changed required source stops boot before installing
shared callbacks. This is separate from the installer's ownership checks;
a matching source hash does not adopt an unowned standalone installation.

The shared response checks use the same verified I06 exception as the
native pages. PDC/CLD with a missing wire response attribute can require
WILCO when I06 is installed. Explicit `N`/`NE`, unknown nonempty attributes,
ordinary free text and INFO remain no-response messages. The original wire
class stays in the message store; attribute evidence follows the stable
message ID through row moves, deletion and transaction rollback.

Recipe strings use Lua 5.1 decimal byte escapes so existing MTK ownership
scanners do not interpret marker names in data as installed patch blocks.
This changes the serialized source, not its decoded strings or behavior.
The pre-encoding and encoded native module compile to identical Lua 5.1
bytecode (199,237 bytes, with the same chunk name and line numbering).

## Datalink sound source (1.3.6 candidate)

Zibo .35 `event:/ding_dong`, GUID `{14f2171e-c813-4d3a-819b-3a77388dacc4}`,
uses subsound 14 `DingDong` in `Z_1.bank` (SHA-256
`67a9e911964e11f5f3f29169246e7569429f36618e36c558a711bb8edc4abd21`).
The decoded mono PCM source is 48 kHz / 74,240 samples, SHA-256
`b3aeaf21016edfbe30e6c22322a2cec0328dedda4d5fb43fa0ce238c3d276f87`.
It is preserved in `src/datalink_sound/Assets/DingDong.wav`; upstream audio is
excluded from this repository's MIT grant. The FMOD project contains one
custom event, distinct bank/event GUIDs and a reference to LevelUp's existing
FMS bus `{a08424c0-8ff7-4da5-81f3-9dbbb0adf999}`. Only the additional bank ships;
no generated Master bank is installed. `tools/build_datalink_bank.py` rebuilds
and verifies it in temporary storage using FMOD Studio 2.02.35.
