# LevelUp datalink chime correction — 1.3.6 candidate

2026-12-08. Local, unreleased Experimental Beta. No simulator deployment.

## Identified sound and correction

Zibo .35 `event:/ding_dong` uses `Z_1.bank` subsound 14, `DingDong`:
mono, 48 kHz, 74,240 samples / 1.546667 s. The previous LevelUp native FMC
beep is a different sound. The new one-event bank contains the decoded source
as **bit-identical PCM16** and renders successfully with LevelUp S1.51C's
unchanged Master/Cabin/CFM56 banks using X-Plane's FMOD 2.02.29 runtime.
It is a 3D one-shot (1–20 m), routed to the existing LevelUp FMS bus. Every
variant uses its own native FMC attachment position. No native bank is replaced.
The exact 1.3.5 Lua fallback is retired; ordinary FMC output is retained.

- Source WAV SHA-256: `b3aeaf21016edfbe30e6c22322a2cec0328dedda4d5fb43fa0ce238c3d276f87`
- Final bank SHA-256: `5869d4ff5ce6d83956a31fb5f897eb89bea5c6d41c24ddcabd7590d37071b9e1`
- FMOD Studio 2.02.35 source rebuild is byte-identical to the bank payload.
- Zibo's 60 operations and both existing ACF payloads retain their hashes.

## Deliberately bounded checks

Evidence directory: `/Users/wahltho/dev/cpdlc-136-chime-p8z2zgvo`.
The released MTK 0.33.0 Core is used unchanged, SHA-256
`a527ddba232a526f6ffac8a3a7b8657d74ce762a67a3891018c2de65aebc97fc`.

- One standalone published-1.3.5 update/removal control: original backups and
  bank absence retained; edited binding refuses installation/removal without
  file changes; removal preserves unrelated sound-file comments.
- One actual MTK 1.3.5 update with all 12 LevelUp modules: update succeeds,
  native banks and existing original backup paths are retained; tampered bank
  blocks Update and Restore without Aircraft/state writes.
- MTK Restore deliberately refuses foreign edits inside an owned SND file.
  This preserves those edits by refusing the operation. It does not merge them.
  After removing only the test comments, Restore returns the complete original
  fixture, removes the additional bank/owner and retains foreign configuration.
- Final SND/GUID payload contexts exclude the entire installed block from the
  original anchor. Actual released MTK handlers verify fresh/repeat/reverse
  behavior and reject edited or duplicated blocks for all five variants/GUIDS.
- One focused native Lua datalink-sound scenario and four package integrity
  tests pass. No broad lifecycle or simulator matrix was repeated.

The lifecycle control precedes the final strict anchor framing and native
variant-position adjustment. Final payloads receive the additional actual-Core
read-only Install plan; those later changes are not represented as a second
full lifecycle run. Detailed receipts and command logs retain that distinction.
Catalog 2.0.15 contains the additional ownership paths. Catalog 2.0.14's XLua r6
artifacts/approvals and all companion entries are retained; S1.50 has no approval.

Simulator audibility/volume, physical CDU and live-provider acceptance remain
open. Upstream audio is excluded from the repository's MIT grant. Nothing in
this evidence establishes real-aircraft audio certification or publication.
