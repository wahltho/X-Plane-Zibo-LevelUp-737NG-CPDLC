# CPDLC fixes for Zibo and LevelUp 737NG

This unofficial source patch corrects five CPDLC/ACARS behaviors in the stock
FMS datalink pages of supported Zibo and LevelUp 737NG aircraft. It does not
contain complete Zibo, LevelUp or X-Plane aircraft files and does not modify
`zibomod.xpl`, the tablet or the Hoppie transport plugin.

**1.3.11 — Experimental Beta.** Either CDU can reply to a matching PREDEP
clearance without an ATC logon. An addressed `CLRD TO` clearance can omit
the CLD/PDC prefix. For response class R, either CDU offers ROGER in the
ATC LOG. Numbered CLD/PDC messages may join the
callsign and CLRD. The flight and destination must match the request.
FSM reports, incomplete and withdrawn clearances stay readable without a reply.
An explicit FSM cancellation closes the referenced open clearance on both CDUs
when the station, flight and clearance reference match.
The existing Helper weather interface, LevelUp DingDong bank and Upper DU
ATC/ACARS indications are retained.

An open matched clearance no longer returns MESSAGE CLOSED when the
100-second uplink counter expires. A reset or matching withdrawal still
ends the reply right. A COM3 interruption after bridge handoff cannot
reopen a completed response.

Use **MTK 0.35.0 or newer with a catalog listing CPDLC 1.3.11**.
Restart X-Plane after updating. LevelUp S1.50 remains blocked in MTK.
The tone was checked offline with LevelUp's original sound banks. Audible
simulator acceptance, physical CDU and live Hoppie/SayIntentions tests remain
open. See [RELEASE_NOTES.md](RELEASE_NOTES.md).

## Behavior

**Fixes to the stock pages**

1. An uplink whose `/data2/` response field is empty or unknown is stored as
   *no response required*; `Y` still requires a response. With the verified
   Intentional Fixes I06 helper installed, PDC/CLD with a missing attribute
   retain its legacy WILCO exception. Explicit `N`/`NE` and INFO are excluded.
2. STANDBY keeps the message in status `STANDBY` until the final response and
   stays selectable on the CMU message page until it has been sent.
3. An unanswered ATC uplink stays `OPEN` with the ATC MSG cue on; only a crew
   request ATC never answered expires after 270 s.
4. `<ATC` on the Captain DLNK-APPLICATION MENU when CPDLC is `FANS` opens
   LOGON/STATUS before logon, or the relevant ATC index/message/log page after
   logon, without requiring a physical ATC key.
5. `PROCEED DIRECT TO <fix>` uplinks store the fix (stock stored the word
   `TO`), and the stock ATC-page `LOAD>` arms the intercept course in flight.

**FANS 1/A pages (DO-258A texts)**

- ATC INDEX in the Boeing FANS layout: `<EMERGENCY POS REPORT>`,
  `<REQUEST WHEN CAN WE>`, `<REPORT FREE TEXT>`, `<LOG MONITOR>`,
  `<LOGON/STATUS VOICE>`. The DLK ATC MENU and the CPDLC REPORTS/REQUESTS
  menu offer the same pages.
- WHEN CAN WE: HIGHER/LOWER ALTITUDE, CLIMB TO / DESCENT TO, BACK ON ROUTE,
  SPEED, CRUISE CLIMB TO.
- REPORT: LEAVING, LEVEL, CLIMBING TO, DESCENDING TO, PASSING, BACK ON
  ROUTE, ASSIGNED ALTITUDE, ASSIGNED SPEED, PRESENT SPEED. Present and
  assigned values come from the aircraft (FL above transition altitude).
- POSITION REPORT from the active route: overhead, time, altitude, next with
  ETA, ensuing, speed.
- EMERGENCY: MAYDAY / PAN PAN, DESCENDING TO, DIVERTING TO, OFFSETTING,
  FUEL/SOULS (`HHMM/N`), CANCEL EMERGENCY.
- VOICE: REQUEST VOICE CONTACT with optional frequency.
- Every page composes its downlink on a VERIFY page (`SEND>`); reports are
  sent without response attribute, requests with response attribute `Y`.
- CMU request page 2 (NEXT PAGE): BLOCK altitude, HEADING, OFFSET, WEATHER
  DEVIATION, AT PILOTS DISCRETION. Request texts follow DO-258A: `REQUEST
  CLIMB TO FL350`, `REQUEST DESCENT TO 10000 FT`, `REQUEST 250 KT`,
  `REQUEST M.78`, `REQUEST DIRECT TO XXXXX`, `REQUEST HEADING 270`,
  `REQUEST OFFSET 5NM LEFT OF ROUTE`, `REQUEST WEATHER DEVIATION UP TO ...`,
  modifiers `DUE TO WEATHER`, `DUE TO AIRCRAFT PERFORMANCE`,
  `AT PILOTS DISCRETION`.
- Loadable clearance on the CMU/DLK message page: `=LOAD` (CMU, LSK 5L) or
  `LOAD>` (DLK, LSK 4R) for a `PROCEED DIRECT TO` uplink loads the direct-to
  into the active route as a LEGS 1L entry would; then EXEC and WILCO.
- AOC MISC MENU `FREE TEXT>` opens a four-line message editor with an explicit
  Hoppie station, a VERIFY step and direct `telex` transmission. This path is
  independent of the active ATC logon.

The pages are available with any CMU layout (CPDLC `ATN B1` or `FANS`) as
soon as a CPDLC logon is established. The Hoppie transport, the tablet
options and `zibomod.xpl` are not changed.

Captain and First Officer have separate page navigation, drafts, pagination
and scratchpads, with one shared aircraft session, message store and transport.
The patch adds the missing FO ATC page controls. FMC COMM ATIS is not added.

## Optional Helper providers

The public Lua patch uses the existing `hoppiebridge/*` interface. Provider
selection, credentials, HTTP and weather translation belong to the transport
Helper, optionally configured through YAL. Neither YAL nor this patch is a
requirement for the standalone Helper; the private C++ port is not a dependency.
Lua does not select SayIntentions or implement its network/weather API.

Weather requests retain `SERVER/inforeq` with `METAR`, `VATATIS` or
`IVAOATIS`, including the existing departure/arrival fallback suffixes.
Helper weather replies use `from=acars`, `type=info` and a labeled
`<ICAO> METAR REPORT ...` or `<ICAO> ATIS REPORT ...`, including
`REPORT UNAVAILABLE`. They remain information, not CPDLC clearances.
Recognizably unrelated report types/stations remain readable ACARS information
without closing the active weather request.
CPDLC and TELEX use the same transport interface as before.

An emptied outbox means only that the Helper took the message, not that a
server delivered it. There is no delivery ACK or immutable weather request ID
in this interface. Late replies after an unobservable request change cannot
be assigned with a guarantee. No new request/ACK interface is required.

Version 1.3.7 fixes inherited METAR completion and
send-flag reuse, plus the ATC-ATIS completion timer. Qualification, tested
boundaries and remaining live-provider acceptance are recorded in
[the Helper qualification](docs/helper-weather-1.3.7.md).
Version 1.3.11 retains those fixes.

## Local aircraft source

The FO extension reads the installed `B738.a_fms.lua` once during startup.
It checks the required functions and branches against known source hashes,
then builds separate Captain and FO functions in memory. Those original
function bodies are read from your aircraft; they are not included in this
package. The runtime does not write the script or create a source cache.
Known Intentional Fixes variants are supported; unrecognized changes stop
this extension and leave the existing handlers in control, with a reason in
`Log.txt`. Keep the script readable at its normal aircraft-relative path.
On ordinary Lua 5.1, the initial source check can add a few seconds to startup;
it is not repeated on each frame or page change.

## Supported baselines

- Standalone source baselines: Zibo B737-800X 4.05.35 and LevelUp 737NG
  Series V2.S1.50 for X-Plane 12.
- MTK integration: Zibo 4.05.35 and LevelUp V2.S1.51C with Zibomod 4.05.35.
  LevelUp S1.50 is not approved by the MTK catalog and remains blocked there
  without changes to the aircraft.

LevelUp V2.S1 has no CPDLC implementation and is not supported. Standalone
checks can accept other revisions when every owned block still matches exactly;
unrelated local changes elsewhere in `B738.a_fms.lua` are preserved. This does
not extend MTK's approved baselines. See `SOURCE.md` for the baseline hashes.

## Install

Close X-Plane, then run from the unpacked release folder:

```bash
python3 z_Install.py check --aircraft-root "/path/to/B737-800X"
python3 z_Install.py install --aircraft-root "/path/to/B737-800X"
```

Use the LevelUp aircraft root for LevelUp. On Windows use `py` or `python`.
Restart X-Plane afterwards. `verify` and `uninstall` are available as well;
uninstall restores only the owned blocks and keeps unrelated changes.

The package uses a schema-6 `compatibilityPackage` source manifest with
integrity-bound, product-specific schema-3 manifests. MTK 0.35.0 or newer
offers this Experimental Beta through a catalog listing 1.3.11 under the optional
`CPDLC FANS PAGES (Experimental Beta)` module, off by default. Refresh the
catalog, select the module in the patch selection and review the change before
installing. There is no separate Stable/Beta switch for this patch.

## Updating

The experimental 1.3.x releases add FO datalink UI support over one shared
aircraft backend; they do not add ATIS to FMC COMM. Version 1.3.1 fixes the
FMS load failure in 1.3.0 by registering the shared CPDLC table with XLua.
Standalone installations of 1.1.0, 1.2.0, the 1.2.1 candidate, 1.3.0, 1.3.1
or 1.3.2 through 1.3.10 update by running `install` from the complete newer package. The
installer validates the existing owned blocks, adds missing modules
transactionally and retains the original uninstall contract and backups.
Existing MTK installations use the normal patch Update action after updating
to MTK 0.35.0 or newer and refreshing to a catalog listing 1.3.11. CPDLC remains optional
and initially unselected, with no separate Stable/Beta switch.

For 1.3.3, the actual MTK group installer and state store passed updates from
the published 1.3.0, 1.3.1 and 1.3.2 packages, repeat, Repair, Restore,
Uninstall and rollback with companion modules on temporary Zibo .35 and
LevelUp S1.51C copies. The repaired LevelUp copied-install Reset/Undo path
passed for both 1.3.2 and 1.3.3, with minimal and full companion selections.
Original backups, foreign files and no-write guards for modified or ambiguous
blocks were checked. S1.50 remained an unchanged blocking control. Separate
Standalone lifecycle tests passed; they are not counted as MTK proof. These
checks do not replace simulator testing.
The full FMS also passes load tests with the
original and Optimized XLua initializers on Lua 5.1 and LuaJIT. See
`Documentation/investigations/2026-12-02-cpdlc-xlua-startup.md` for the tested
combinations and limits.

## Upgrading from 1.0.0

Run `install` from the current package: the standalone installer replaces the
unmarked 1.0.0 hook lines by marked blocks and the result equals a fresh
installation. When installing through the Maintenance Toolkit over a file that
still carries a 1.0.0 standalone installation, uninstall 1.0.0 with its own
installer first. The Toolkit engine does not remove unmarked lines; a leftover
1.0.0 hook line would be harmless at runtime (the hooks are idempotent) but
the file would not match a clean installation.

## Tests

`python3 -m unittest` runs the package contract tests. Set `ZIBO_40535_ROOT`
and `LEVELUP_V2S150_ROOT` to untouched stock aircraft roots to run the
install/verify/uninstall integration tests. A Lua 5.1 compiler (`luac5.1`),
when available, syntax-checks the patched script.

## Runtime verification

The patch author cannot test the Lua result in the simulator. The behaviors
are ports of the WahlthoMod C++ implementation, which was reviewed and
deployed. `RUNTIME_TEST_PLAN.md` lists the checks a tester should run with a
Hoppie CPDLC controller before relying on the pages in a flight.

## Installation ownership

MTK and the standalone installer remain separate supported installation methods.
Use the same owner for updates and removal. To switch, uninstall through the
current owner first, then install through the other. Neither installer adopts
already patched files on the strength of matching hashes alone.

Keep the complete extracted package, including `standalone_guard.py` and
`standalone-ownership.json`. The standalone installer checks its recorded
original backups and stops if MTK owns this patch or a shared target file.
Unknown, duplicate or incomplete patch blocks and unowned companion files also
block the operation. Other correctly installed patches are preserved.

A failed operation restores the bytes it changed. If the process is interrupted,
keep the `.patch-ownership` receipt, transaction journal and lock, together with
any older patch backup/state directory. Do not delete them to retry. Ask for
support before changing those files.

Older standalone installs without a complete receipt are not automatically
migrated. Remove them using the installer and original backups that created
them. Those ownership checks are separate from the 1.2.1 ATC-routing change.
