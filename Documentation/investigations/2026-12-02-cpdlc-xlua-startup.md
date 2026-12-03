# CPDLC 1.3.0 FMS load failure

## Cause and fix

The public 1.3.0 package fails while loading the complete FMS script under the
aircraft's XLua initializer. This happens on an original aircraft as well as
with the MTK companion patches. It does not require an unusual user history.

XLua wraps ordinary global tables in its namespace proxy. The shared
`cpdlc_dual` table was created without first declaring it through `raw_table`.
Writing its `contexts` field then entered `namespace_write` without the proxy's
`raw_table_keys` value. The load stopped with the `rkeys` nil error before the
later FMC display and `flight_start` functions were defined.

The runtime change is one line, before the first assignment to that table:

```lua
raw_table("cpdlc_dual")
```

The tested candidate is 1.3.1; it was unpublished during qualification. The
public 1.3.0 archive is unchanged.
Only the shared-module payload changes; the other payloads, native-function
recipes and marker names remain the same. No MTK Core change is needed.

## Existing installations

MTK uses the recorded predecessor package and backup to reconstruct the file
before applying the new payload. The tests use the production group installer,
catalog resolution, operation, state store and patch engine.

The test Core is byte-identical to the canonical Core at
`9627a4e3b2e9cf765316caadbd264da28109030f`. HTTP release responses and archives
come from local fixtures; the 1.3.1 response describes an unpublished candidate.
The local catalog changes only its version for cache separation, leaving the
published ownership policies, artifacts and approvals unchanged. This tests
the existing dynamic patch-update path without adding a release approval.

The standalone installer also needs to recognize the exact public 1.3.0 shared
block. That block must be replaced at its existing location: removing it and
reinserting it at the fresh-install anchor would put it after modules that use
it. The generator pins the predecessor block's normalized SHA-256. Edited,
partial or duplicated blocks are rejected. The original backup and unrelated
Lua edits are retained.

Frozen public 1.3.0 ZIP SHA-256:
`59dcd17c0558802b6645079a2a57a2b0b6163ed619ecbfb1e55e049fdbaf73eb`.

## Test inputs and limits

Baseline FMS hashes:

| Aircraft | Original FMS SHA-256 |
|---|---|
| Zibo 4.05.35 and LU V2.S1.51C | `ff313b0e88c62845ad1c4a2b1f4bd599f57d8799e8d6707bfc10a3369fd63a8e` |
| LU V2.S1.50 | `757057120c2953a9cdefbfebcd593bdb4fd9636721328fb1ce6d6550f8f49384` |

The permanent startup tests execute the whole FMS and real `init.lua`, with
only X-Plane's C/SDK calls replaced. They check stock, fixed and deliberately
broken copies, then the actual MTK full-group outputs. Each fixed copy must
define both FMC display functions and initialize both CDU contexts. Removing
the registration must reproduce the published failure.

The initializer hashes are pinned for the aircraft's original XLua and
Optimized XLua 1.3.7r5. Tests run on actual Lua 5.1 and LuaJIT, not Lua 5.4 with
a mocked version string. Private aircraft files and captured sources stay
outside the repository. Preparation commands are in `RUNTIME_TEST_PLAN.md`.

The MTK group runs use Zibo 4.05.35 and LU .51C fixtures containing the original
patch targets and aircraft identity files (26 and 29 files), plus an unrelated
user configuration file. They do not copy the full exterior texture packages.
File snapshots cover the whole fixture tree. LU .50 is covered by the
standalone upgrade and FMS load tests, not by an MTK group lifecycle run here.

This verifies Lua chunk loading and CPDLC context initialization. It does not
run X-Plane, execute the aircraft's complete `flight_start` callback, perform
flights, or exchange live Hoppie messages. Those checks remain open.

## Validation record

All runs below passed on the local candidate:

- Python suite: 31 tests, no failures or skips, 656.086 seconds.
- Whole-FMS startup: 26 cases on Lua 5.1 and the same 26 on LuaJIT, including
  expected failures without the registration. The captured MTK files must
  already equal the current package output; the test cannot silently fix them.
- Eight MTK group lifecycle runs, shown below, plus two missing-file/drift runs.
- Standalone update from the frozen public 1.3.0 archive on Zibo, LU .50 and
  LU .51C, retaining original backups and an unrelated Lua edit. Altering the
  predecessor's shared block blocks the update without writes.
- Package integrity, exact predecessor-block comparison and `git diff --check`.

| Starting CPDLC | Selection | Zibo 4.05.35 | LU .51C |
|---|---|---|---|
| 1.2.0 | CPDLC plus required product modules | Passed | Passed |
| 1.2.0 | All product-group modules | Passed | Passed |
| 1.3.0 | CPDLC plus required product modules | Passed | Passed |
| 1.3.0 | All product-group modules | Passed | Passed |

Each group run checks predecessor-pinned Repair, discovery of 1.3.1, an
injected post-write failure before state save, byte-exact rollback with
unchanged saved history, successful Update, Repeat, Repair, Restore, a fresh
Install matching the updated files, and Uninstall. Where other modules are
selected, CPDLC deselection must match the co-patch control and reselection
must return the exact candidate files.

The two extra runs delete the managed FMS after a full-group install and use
real Repair to reconstruct it exactly. An unknown local edit then has to block
Update, Repair, Uninstall and Restore without changing files or saved history.
Returning the test file to its known installed bytes allows Restore back to
the original fixture.

The Zibo full group contains VNAV 0.2.0, Tablet 0.1.7, Auto Jetway 0.2.3,
CPDLC 1.3.1, VREF 0.1.0-beta.1, 27K 0.1.0, Intentional Fixes 0.1.4 and Timer
0.1.0-beta.1. LU adds FANS CDU 0.1.7, Weight & Balance 0.5.3, GSE 0.2.2 and
the .51C version-information component. These are the tested combinations;
this is not a claim about every possible optional-module subset.

Both predecessor routes produced the same full-group FMS hashes:

- Zibo: `5ed621fd7eb694112fd0ca6fb946ff00b36c84968be771e4d5485420970452d9`.
- LU: `5e84d85e1c0d319d73aa229458ef9cb900b13d813c9769b119fa367c833efbe0`.

Detailed logs and the MTK harness are outside the repository at
`/Users/wahltho/dev/cpdlc-131-validation`. No source containing OEM aircraft
functions was added to the repository. No app build, commit, push or release
was performed during this qualification. Publication was authorized separately.
