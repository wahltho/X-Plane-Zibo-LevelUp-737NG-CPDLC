# Changelog

## 1.3.11 (Experimental Beta, 2026-12-30)

- Recognize an addressed `CLRD TO` departure clearance without a CLD/PDC
  prefix or logon. Match the sender, flight and destination to one sent request.
- Offer ROGER on either CDU for an R response and suppress duplicate replies.
  Keep incomplete, ambiguous or unmatched clearances read-only.
- Prevent a replay with different spacing or display markers from closing
  a later request. Support exact 1.3.10 predecessor blocks.

## 1.3.10 (Experimental Beta, 2026-12-29)

- Keep a matched PREDEP clearance answerable on either CDU while OPEN,
  even after the 100-second uplink counter expires. The request deadline is unchanged.
- Retire old clearances on reset or store replacement. Hide unavailable
  reply actions and prevent a second response after a COM3 interruption
  following bridge handoff.
- Support exact 1.3.9 predecessor blocks and MTK catalog 2.0.25.

## 1.3.9 (Experimental Beta, 2026-12-27)

- Recognize numbered CLD/PDC clearances with joined or separated callsign and CLRD.
- Check flight and destination against the sent request. Keep FSM, incomplete
  and withdrawn clearances readable without granting reply rights.
- Prevent unrelated MRN matches and incidental PDC references from enabling replies.
- Withdraw an open PREDEP clearance on an explicit, matching FSM cancellation.
- Support exact 1.3.8 predecessor blocks and MTK catalog 2.0.24.

## 1.3.8 (Experimental Beta, 2026-12-26)

- Match standalone PREDEP clearances to a unique published request without
  relying on a local log number as a wire reference.
- Close the matching SENT request and allow the other CDU to respond to the
  actual sender. Keep status reports readable without granting response rights.
- Preserve the optional I06 response inference only for eligible messages.
- Support exact 1.3.7 predecessor blocks and MTK catalog 2.0.23.

## 1.3.7 (Experimental Beta, 2026-12-14)

- Complete each METAR reply, advance multiple ICAOs and reset send flags at
  actual job activation so identical follow-up requests can publish again.
- Complete ATC ATIS timers without waiting for a spurious timeout.
- Keep visibly unrelated METAR/ATIS information readable without closing the
  active request or mutating CPDLC sessions, responses or route clearances.
- Qualify immediate Helper outbox takeover as acceptance, not server delivery.
  Preserve SERVER/inforeq, CPDLC/TELEX and optional upstream-compatible helpers.
- Add exact published predecessor hashes for safe standalone updates; retain
  existing ownership, LevelUp indications and DingDong assets.
- Prepare catalog 2.0.17; isolated lifecycle and interpreter tests are not
  simulator, physical CDU or live-provider acceptance.

## 1.3.6 (Experimental Beta, 2026-12-08)

- Replace LevelUp 1.3.5's FMC-beep fallback with the verified Zibo DingDong
  sample in a dedicated one-event FMOD bank; retain native banks and FMC alerts.
- Add bounded SND/GUID ownership and original-absence handling for the new bank.
- Prepare catalog 2.0.15 for the additional sound targets.

## 1.3.5 (Experimental Beta, 2026-12-08)

- Route LevelUp's native datalink chime through its existing FMS sound output,
  respecting the FMC beep setting and retaining normal FMC alerts and timers.
- Preserve all 62 existing payloads and native Zibo routing; add one bounded,
  reversible LevelUp-only Lua delta. No sound-bank or SND replacement.
- Require catalog 2.0.13 and MTK 0.33.0; S1.50 remains blocked in MTK.

## 1.3.4 (Experimental Beta, 2026-12-07)

- Complete the LevelUp Upper DU indications with a native ACARS consumer in all
  five variants, separate from ATC MSG and driven by `laminar/B738/acars_message`.
- Preserve the 1.3.3 ATC payload and all 60 Lua payloads unchanged. Use existing
  aircraft textures; ship no complete aircraft files or artwork.
- Extend bounded ownership and catalog 2.0.12 detection to ACARS. Keep MTK 0.33.0
  as the minimum; S1.50 remains blocked.
- Keep simulator, electrical/dimming, physical CDU and live-provider acceptance
  open. No publication or deployment is part of this source correction.

## 1.3.3 (Experimental Beta — 2026-12-07)

- Add the native Zibo .35 Upper DU ATC MSG instrument to all five LevelUp ACFs;
  use existing stock textures, with no Lua or ACARS consumer changes.
- Route schema-6 packages to integrity-bound, single-product schema-3 manifests.
  Zibo retains 60 FMS targets; LevelUp adds five bounded ACF targets.
- Preserve the shared native work frame across CPDLC key/navigation previews,
  VERIFY snapshots and same-seat publication, including skipped updates and
  errors. This prevents partial ATC frames leaking onto the opposite CDU.
- Retain the other 59 Lua payloads, including the 1.3.2 callsign and transport
  fixes; restrict ACF ownership to native names/signatures.
- Require MTK 0.33.0 and catalog 2.0.11 for product routing and the repaired
  LevelUp copied-install Reset/Undo path. Qualify Standalone and actual MTK
  lifecycle/migration cases separately; keep S1.50 blocked in MTK.
- Simulator, physical CDU and live Hoppie/SayIntentions acceptance remain open.

## 1.3.2 (Experimental Beta)

- Publish a valid FMC callsign before waiting for HoppieBridge communication
  readiness, resolving the cold-start NO COMM / waiting-for-callsign cycle.
  Recover identity after bridge reset without changing the flight number.
- Preserve real SEND readiness, FIFO envelope identities, Captain/FO drafts,
  and unknown occupied bridge mailboxes. No SayIntentions-specific transport
  or credentials are substituted.
- Recognize the exact released 1.3.0/1.3.1 shared blocks by normalized hash
  for standalone in-place update/removal. Drift and ambiguous markers fail closed.
- Retire stale unpublished CPDLC controls when a new logon is admitted, without
  discarding independent AOC or weather work. Ignore LOGON ACCEPTED until the
  current attempt has actually been published.
- Refresh a valid request verification after its own free-text edit or DELETE,
  without approving stale external changes. Restore abandoned verification
  pages through their request editor and preserve native NEXT/PREV wraparound.
- Extend dual-CDU regression checks through native FMC initialization, fresh
  XLua namespaces, bridge reconnects and all 48 native datalink page renderers.
  These are interpreter dry tests, not simulator or live-provider acceptance.
- Qualify the actual MTK lifecycle on Zibo 4.05.35 and LevelUp S1.51C,
  including updates from both published 1.3.0 and 1.3.1, repeat, Repair,
  Restore, Uninstall, rollback and Undo with companion modules. Keep the
  existing catalog and ownership contract; LevelUp S1.50 remains blocked in MTK.
- Include the 1.3.1 XLua startup correction. This is an Experimental Beta;
  simulator, physical CDU and live Hoppie/SayIntentions acceptance remain open.

## 1.3.1 (Experimental test release)

- Register the shared CPDLC table with XLua before creating it. Without this,
  1.3.0 stops the FMS script while loading and leaves the CDUs black.
- Migrate the exact standalone 1.3.0 shared block in place, preserving module
  order, the original backup and unrelated edits. Changed or duplicated blocks
  remain blocked.
- Add full-FMS startup tests using original and Optimized XLua initializers, with a
  negative control without the registration and the MTK companion groups.
  These are local interpreter tests; simulator and live Hoppie tests remain open.

## 1.3.0 (Experimental test release)

- Build the Captain/FO native UI functions from verified local aircraft
  source at startup. The release contains source selectors, hashes and
  small patch deltas, rather than complete upstream function bodies.
  Unknown source or a missing required helper disables the new extension
  before its shared callbacks are installed.

- Add explicit Captain/FO datalink UI contexts over the existing shared
  session, message store and route MOD/EXEC owner, including native FANS,
  CMU/DLK pages, public custom pages and AOC FREE TEXT.
- Keep the Intentional Fixes PDC/CLD exception consistent between the
  displayed prompt, response admission, timer and finalization. Explicit
  no-response attributes and INFO remain protected.
- Add shared transport admission and message-identity/VERIFY protections.
  Independently source-reviewed, with focused Lua 5.1 dry validation.
- MTK catalog 2.0.10 adds the 58 marker pairs and Beta release selection.
  Real MTK group install, 1.2.0 update, repair, restore, uninstall, rollback
  and copied-install Undo were tested on Zibo 4.05.35 and LevelUp S1.51C.
  Simulator, physical CDU and live Hoppie acceptance remain pending.
- Keep published payloads unchanged; use additive owned blocks and an
  explicit FO DEPART ownership correction. Upgrade fixtures include 1.2.1.

## 1.2.1 (Unreleased Routing Candidate)

- Fix Captain DLNK -> ATC blank page in FANS mode: enter LOGON/STATUS,
  UPLINK, ATC LOG or ATC INDEX using the native ATC-key routing contract.
- Preserve the MCDU-in-use guard, scratchpad, shared session and message store.
  Stale/empty message cues fall back to the index instead of a blank page.
- Add one marked module without changing the existing payload blocks.
- This earlier routing slice alone did not include FO ATC support. It is
  retained inside 1.3.0; no 1.2.1 release was built or published here.

## 1.2.0

- AOC MISC MENU free-text page with explicit Hoppie station, four message
  lines, VERIFY and direct `telex` transmission independent of ATC logon.
- Additive marked module so Maintenance Toolkit updates preserve other
  structurally managed changes in `B738.a_fms.lua`.
- Standalone installer supports direct transactional updates from 1.1.0 to
  1.2.0 while retaining idempotent verify and uninstall behavior.

## 1.1.0

- Toolkit-compatible package layout: the 14 insertions (12 LSK hooks, the
  `dlnk_in_use` hook and the FANS pages module) are `insert-marked-block-v1`
  blocks with unique begin/end markers; the eight real replacements stay
  `exact-text-replacements-v1`. One pipeline of 15 operations on
  `B738.a_fms.lua`.
- `dlnk_in_use` hook is idempotent (`if cpdlc_patch_page ~= 0 and
  dlnk_in_use == 0 then dlnk_in_use = 1 end`).
- Standalone installer: per-file operation pipelines, marked-block support,
  and in-place upgrade of a 1.0.0 installation (its unmarked hook lines are
  replaced by marked blocks; the result equals a fresh installation).
- No functional change to the pages.

## 1.0.0

- Boeing FANS ATC INDEX layout (EMERGENCY, POS REPORT, REQUEST, WHEN CAN WE,
  REPORT, FREE TEXT, LOG, LOGON/STATUS, VOICE).
- New pages WHEN CAN WE, REPORT, POSITION REPORT, EMERGENCY, VOICE with a
  shared VERIFY/SEND page and DO-258A downlink texts; reachable from the ATC
  INDEX, the DLK ATC MENU and the CPDLC REPORTS/REQUESTS menu.
- CMU request page 2: BLOCK altitude, HEADING, OFFSET, WEATHER DEVIATION,
  AT PILOTS DISCRETION; DO-258A request texts (CLIMB TO / DESCENT TO, KT, M.xx).
- Loadable PROCEED DIRECT TO clearances on the CMU/DLK message page; fixed
  ident parsing (stock stored "TO") and armed intercept course for the stock
  ATC-page LOAD.
- Fixes from 0.1.0: response attribute default, STANDBY status and prompt,
  no automatic abort of unanswered uplinks, ATC prompt on the datalink menu.

## 0.1.0

- Unknown or empty CPDLC response attribute means no response required.
- STANDBY is kept as the message status until the final response.
- STANDBY stays selectable on the CMU message page until it has been sent.
- No automatic ABORTED status for unanswered ATC uplinks; unanswered crew
  requests still expire.
- ATC prompt on the DLNK-APPLICATION MENU when CPDLC is FANS.
