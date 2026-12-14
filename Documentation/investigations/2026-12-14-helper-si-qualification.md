# Optional Helper SI contract qualification

Date: 2026-12-14. Status: bounded source candidate, independently reviewed and
offline qualified. Live-provider acceptance and release gates remain open.

## Scope and pins

Public patch 1.3.6, clean `main` at
`a9313f77ae9f3d04515631ff915b125ba0d11f71` before this qualification.
Only this repository is a write target. Helper, YAL, private C++ port,
installed settings and aircraft are not write targets. No plugin build,
deploy, install, commit or release is authorized or performed.

| Input | SHA-256 |
| --- | --- |
| Zibo .35 original FMS | `ff313b0e88c62845ad1c4a2b1f4bd599f57d8799e8d6707bfc10a3369fd63a8e` |
| LevelUp S1.50A original FMS | `757057120c2953a9cdefbfebcd593bdb4fd9636721328fb1ce6d6550f8f49384` |
| shared module before review | `5fc9bb6769a518e82c217bf8f5c8ebf8d07b426fadb00fe34423c7ce65497227` |
| protocol module | `ce8db3681278ad50451b1b02a37697c242ea8a5d8f128212a1e5b54032994e16` |
| package manifest | `be2fd5932120824e2b891737633f8ea6862528d2b76d0d9cca89e4d4c93a69d2` |

Original roots: `/Users/wahltho/dev/Zibo Mod/Original/Zibo Mod Original/B738X_XP12_4_05_35`
and `/Users/wahltho/dev/Zibo Mod/Original/737NG Series_V2.S1.50A`.
LevelUp S1.51C uses the same FMS source hash as Zibo .35 (SOURCE.md); S1.50
remains a standalone comparison, not a new MTK approval.

## Contract and closure matrix

| Owner chain | Concrete owners | Invariant / planned scenario | Status |
| --- | --- | --- | --- |
| Provider/network | Helper only; public patch shared module `ready`, `submit`, `flush` | No SI HTTP, credentials or provider selector in Lua; YAL/Helper/patch individually optional | source checked |
| Weather producer | Native .35 `server_add_req` 124642; `acars_metar_req` 124676; `acars_atis_req` 124719; shared `send_atis`, `send_metar` | `SERVER/inforeq`, unchanged METAR/VATATIS/IVAOATIS grammar | PASS offline |
| Outbox | shared `empty_mailbox`, `flush`, `before_tick`, `after_tick` | Empty tuple permits next publication; does not prove delivery; immediate and delayed takeovers | PASS offline |
| Weather queue/timer | native `server_req` 124586; `B738_read_atis` 124204; shared callback wrappers | Timer starts at publication, sequential job retirement, no stuck successor | PASS offline |
| Receive dispatch | native `B738_atc_comm` 124958-125133; protocol `consume_unmatched_weather_info` | Matching INFO retains native role; visible type/station mismatch stays ACARS; clear consumed poll once | PASS offline |
| Parser/store | native source-3 `parse_cpdlc` 125870-125922; dual `install_protocol` | REPORT and UNAVAILABLE retained; no session control, response obligation or direct-to action | PASS offline |
| Repeat/multi ICAO | native METAR send flags and counter; shared weather ownership | Two identical requests; METAR then ATIS; all three ICAOs; no-data then next request | PASS offline |
| Lifecycle | shared identity/reset/discard_server_jobs; native init hook | Unpublished obsolete work cancelled; published work may drain; no stale follow-up under new callsign | PASS offline |
| Captain/FO | dual UI environments, shared request owner | Both seats reach same transport and independent drafts | PASS offline |
| Hoppie regression | existing native dual-CDU scenarios | CPDLC/TELEX, delayed/immediate takeover and legacy ATIS fallback retained | PASS offline |

The legacy interface has no immutable weather request ID or delivery ACK.
Unobservable request changes cannot be correlated reliably. Do not invent a
guarantee, auto-retry a possibly delivered send, or add a required ACK/API.

## Evidence method

Use the existing Lua 5.1 dual-CDU fixture and apply actual manifest operations
in memory. Materialize only the single patched FMS script in a temporary
directory for the bounded local-source loader. No whole-aircraft copy,
installer lifecycle, live X-Plane, HTTP or installed configuration is involved.
The fixture must exercise actual native functions and installed modules,
not a second implementation of weather logic. A failed runtime assertion is
investigated before production edits. Independent review is read-only.

## Confirmed defects and bounded correction

W1-W3 are `intentional-fix` of inherited upstream behavior, not new SI
functionality or a regression introduced by immediate outbox takeover.
W4 is an `intentional-fix`, bounded hardening before the immediate-completion path
can be accepted; visible metadata is checked, invisible request IDs are not invented.

| Finding | Evidence before correction | Target invariant / correction |
| --- | --- | --- |
| W1: successful METAR leaves receive latch set | Native `parse_cpdlc` source 3 increments `acars_metar_req_n` but leaves `receive_msg=1`; `acars_metar_req` cannot start ICAO 2; 30-second timeout clears the counter | Once native INFO storage completes, release receive/timer and preserve native METAR index advance |
| W2: subsequent METAR job inherits sent flags | Native `server_req` kind 1 activates index 1 without resetting `acars_metar_req_send`; repeated request after timeout publishes nothing | Reset the three flags at actual kind-1 activation, never while enqueueing a successor |
| W3: ATC ATIS holds server job until timeout after response | Native INFO dispatcher clears receive/index before source 2, but status 11/timer remain | Complete the weather owner after source-2 informational storage without CPDLC downlink correlation |
| W4: visible REPORT kind/station mismatch | Independent post-review found that Source/Jobkind alone cannot identify the received report; the native dispatcher assigns by current receive role | Before native dispatch, unmatched `acars/info` REPORTs go to ACARS storage without request-state changes; matching reports retain the native AOC/ATC role |

`src/cpdlc_dual_shared.lua` adds `complete_weather(source)` and activation
reset. Completion requires an active non-SIM server job whose exact published
envelope is still the weather owner, and an appropriate source/kind pair.
`stale_server_owner` prevents old-generation METAR counters creating follow-ups.
`src/cpdlc_dual_protocol.lua` calls completion only after native source-3 parse
or safe source-2 insertion. CPDLC source 0 and TELEX source 1 are unchanged.
The before-tick receive filter mirrors native CPDLC/COM3/bridge/queue gates,
recognizes only the four-letter ICAO + METAR/ATIS REPORT envelope from `acars/info`,
and checks its visible kind/station against the exact published job envelope.
Unrelated/unsolicited labeled reports use native source-3 ACARS formatting with
the receive latch temporarily parked at zero; a protected call restores that
latch even on error. No parser/store rollback, session action or follow-up send
is performed. The completion leaf repeats the visible match check.
Generated changes are confined to the two module payloads, their two product
manifests and root integrity metadata. No selectors, original function bodies,
marker ownership, aircraft art, sound, catalog or transport plugin changes.

The generator was run against read-only original roots. Its incidental S1.50
sound-reference fingerprint refresh was removed: established S1.51C sound
fingerprints are preserved byte-for-byte, and root product integrity was
recalculated. No sound payload or source changed.

## Test and review work log

- First red run: INFO-isolation passed on both originals. Repeated completion,
  multi-ICAO progression and fresh request after timeout failed on both.
  Publication had a fixture expectation error: IVAO departure option 1 uses
  `_GND`, not `_APP`; the native contract was retained.
- After the bounded source correction, repeat, multi-ICAO, timeout, reset and
  callsign cases passed. The added LSK test found missing native `rst_vhf_prog`
  in the fixture; it is now extracted from the original, not stubbed.
- A premature run during payload regeneration correctly rejected the old
  manifest result hash. This was an orchestration failure, not a bypassed
  integrity assertion. Final execution waits for regeneration to finish.
- The Hoppie fallback fixture uses its recognized `THIS ATIS IS NOT AVAILABLE`
  wire form; an earlier invented station spelling did not enter the native
  fallback branch. The successor-publication assertion is unchanged.
- Independent read-only reviewer `01a27412-9a87-7ed2-88cb-eb06a0384294`
  confirmed W1/W2/W3, shared outbox semantics, source-2 safety and the legacy
  correlation limit. Initial post-review found W4 and the weather fixture's
  after-tick hook order. Both were corrected before the final source freeze.
  The final independent source review closed with no remaining P1/P2 at the
  source hashes below. The reviewer did not execute or author the tests.
- The weather step now follows original .35 order: `B738_read_atis`, METAR/AOC
  ATIS tails; `B738_atc_comm`, installed `after_tick`, `server_req`, ATC ATIS tail.
- Preliminary combined run before W4: all 29 groups on both baselines and
  nine additional package/native-loader tests passed (10 unittest methods,
  126.964 seconds, zero skips). After W4, all nine Helper groups on both
  baselines passed in 24.601 seconds. These are intermediate receipts, not
  substitutes for the final 30-group run.

No installed aircraft, simulator or installer lifecycle is exercised here.
The package version remains 1.3.6 as a working-tree base only. Release/version,
MTK integration and update/restore/uninstall qualification are separate gates;
this candidate must not replace the published same-version archive.

## Results

Final frozen-source run: **PASS**, 10 unittest methods in **130.677 seconds**,
zero failures and zero skips. The main method executes **30 Lua scenario groups
on each of two original baselines (60 group invocations)**, including nine
Helper groups on each baseline. Four package contract tests and five native
loader tests also pass. `git diff --check` passes.

| Helper group | Concrete coverage |
| --- | --- |
| `helper_weather_publication` | Immediate/delayed takeover; CPDLC sequence unaffected; TELEX successor; VATATIS/IVAOATIS vocabulary; 50 seconds blocked without timeout consumption; publication starts 30-second timer; takeover leaves 29-second timer and active job |
| `helper_weather_repeated` | Two identical METAR requests/reports, both actual text and UNAVAILABLE; fresh unread entries retained |
| `helper_weather_sequence` | Three ICAOs followed by ATIS, without waiting for the old timeout |
| `helper_weather_lifecycle` | No-response timeout then identical retry; callsign change before publication; published old-generation drain; native FMC INIT then fresh weather request |
| `helper_weather_info_isolation` | Three request roles; LOGON/LOGOFF/termination/direct-to/frame-shaped text and UNAVAILABLE; no session/reply side effect; both CDU renderers refuse Direct LOAD |
| `helper_weather_dual_ui` | Actual Captain and FO 5R SEND handlers, own request return page, shared weather storage |
| `helper_weather_queued` | Active two-ICAO request, queued identical METAR and ATIS; correct ordering, no rearm of active sent flags, complete drain |
| `helper_weather_legacy` | Recognized legacy Hoppie no-data fallback still publishes successor; unlabeled successful ATIS completes AOC and ATC jobs |
| `helper_weather_mismatch` | Wrong REPORT type and wrong ICAO in all three request roles preserve receive/counter/fallback/timer; remain readable; no-owner report and disconnected receive gate |

The final independent source review reports no remaining P1/P2 findings in
this bounded scope. **Source patch complete / offline qualified**, not
runtime verified, not a whole-ACARS/CPDLC audit closure and not release-ready
MTK integration. No build, deploy, install, settings, commit or release action.

## Final source freeze and reproduction

| File | Final SHA-256 |
| --- | --- |
| `src/cpdlc_dual_shared.lua` | `36f6e7a8a5a18ac95439fb73d27cd02d10e552b427a64224221ac81694146b61` |
| `src/cpdlc_dual_protocol.lua` | `4fb79b0b9270db4d4c2005e3b6442ace95847460f76ff691af95d918df718671` |
| `tests/dual_cdu_scenarios.lua` | `c84330e4ba11b4817a3cd7e903a3a09a2df0518cfa1377fd65652a911c032332` |
| `tests/test_dual_cdu.py` | `a47ca8565d97ac145a570ba4717f85889f404811129d98da37b0f9a579052297` |
| `package-manifest.json` | `7ba24d0085dac09decd00643d08476255e5d37ad832337e2e410e9d3e702268d` |
| `package-manifest.zibo.json` | `1e73e256bd0863657b0c24ab820f432c695e65f4c33f6c88106ae24aa41fa175` |
| `package-manifest.levelup.json` | `6d1f075a3d2b21b4d214cbe2b1998fe95efef79fa283d6a9ff5f47ebf4db6450` |

Installed in-memory FMS results: Zibo .35
`f577686000ce87c7a902d1118403e8411a6fb0d8cd456660fd0c5652f1058fe7`;
LevelUp S1.50A `4537879d9d5acf23a85f4849f42429fcd70258af8fdaee1ec57d54b6f2962206`.
Reference hashes were rechecked after execution and remain unchanged.

```sh
env PYTHONPATH=tests \
  CPDLC_LUA51=/Users/wahltho/dev/xlua2/luajit-c6ffc141/arm64/src/luajit \
  ZIBO_40535_ROOT='/Users/wahltho/dev/Zibo Mod/Original/Zibo Mod Original/B738X_XP12_4_05_35' \
  LEVELUP_V2S150_ROOT='/Users/wahltho/dev/Zibo Mod/Original/737NG Series_V2.S1.50A' \
  python3 -m unittest -v \
  tests.test_dual_cdu.DualCduFocusedTests.test_installed_native_and_adapter_contracts \
  tests.test_package tests.test_native_source
```

## Runtime and fidelity boundary

These are deterministic Lua 5.1/LuaJIT offline tests through installed payloads
and actual native functions. They do not prove HTTP/provider delivery, X-Plane
timing or sound/physical CDU acceptance. The 2-/3.5-second timer shim validates
scheduling requests; it does not execute a simulator scheduler. The explicit
weather clock test does run native weather timeout consumption with 50 seconds
queued, then publication, immediate takeover and INFO completion.

The Helper's unchanged-upstream qualification is owned by
`YAL_hoppiehelper/Documentation/SAYINTENTIONS_IMPLEMENTATION_TESTS.md`; that
report is cross-project evidence, not a Helper test run in this thread.
Provider and credential settings remain wholly outside this Lua patch.

The private C++ port was compared read-only: `zibomod/fms.inc` uses per-request
`nextPacket`/`awaitingResponse` state (make request 4691, updater 5084,
completion 5248), not Lua's reusable three-element send flags and receive latch.
METAR completion releases the request or advances its own packet cursor;
native SI weather additionally has request/attempt proofs. W1-W3 therefore
cannot be copied literally into the port. No C++ source or test was changed or
executed here; this is not a new whole-port parity claim.
