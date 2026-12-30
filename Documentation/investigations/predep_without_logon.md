# Standalone PREDEP clearance response

**Historical 1.3.8 evidence.** For the 1.3.9 decision boundary see the
[current release notes](../../RELEASE_NOTES.md). A bare REVISED is no longer
clearance evidence. Numbered clearances require the addressed flight and
destination as well as runway, SID and squawk.

Local candidate on main 4c0d03e0df0560a51dc818b9ae36f24efd464ec4.
No release, installed aircraft change or live transport. The LevelUp report
showed a PREDEP request, two OLD FSM entries and an OPEN CLD in the ATC LOG.
The controller reportedly timed out the PDC. No original wire frame is available.

## Contract

The stock ACARS 5R and legacy departure 6R paths send a TELEX, not a numbered
CPDLC downlink. The log's local number is not evidence of a transmitted MIN.
The lifted handlers in tools/dual_cdu_codegen.py now mark those two producers
only. In src/cpdlc_dual_shared.lua the request becomes eligible at mailbox
publication, not queue admission. This is not a delivery receipt.

An idle-session response needs a single current, unexpired published request
to the originating station, a CPDLC CLD/PDC header, compatible departure ICAO,
no positive MRN, and a response class of ACCEPT or WILCO. The optional I06
helper still applies only to an actually empty attribute. Explicit N/NE,
unknown codes, whitespace, INFO and ordinary TELEX cannot grant this exception.
An unrelated message does not consume the request. The exception does not
permit LOAD, unrelated requests or synthetic logon.

The selected stable message ID and authority must still match during
admission, queue processing and completion. Reset invalidates response
authority. A bounded record of the 128 most recent candidate sender/MIN/text
tuples prevents an identical replay from taking over another request across
reset. This is not a guaranteed correlation protocol: the wire carries no
request ID for this TELEX and the history does not survive reloading Lua.

## Evidence

The independent read-only review found and prompted corrections for replay,
false local MRN matches, whitespace, ICAO mismatch, and premature consumption
by non-answerable messages. Final review checked the generated sources and
three manifests with no remaining blocking finding. Scoped git diff --check
passed. The new fixture initially omitted the dataref return; rerun after
restoring it passed without changing the assertions.

LuaJIT tests/test_dual_cdu.py, isolated stock copies, Zibo 4.05.35 and LevelUp
S1.50A: eight focused scenarios per baseline passed: predep_without_logon,
intentional_response, response_contract, protocol_realism, parser_reset,
admission_lifecycle, store_lifecycle and message_annunciators. The first two
also passed with the pinned I06 compatibility delta on Zibo. The new scenario
exercises both seats, cross-seat responses, duplicate/ambiguous requests,
reset, sender, expiry, unissued requests, attributes, and the ATC LOG workflow.

The simulated FSM/CLD/FSM sequence with all rows viewed leaves atc_new_msg at
zero and laminar/B738/atc_message at one while the CLD is OPEN. The cue clears
after a final answer. The LevelUp Upper DU uses that dataref. This explains
the cue without assuming that a new unread message exists. It does not prove
the content of the original FSM or that it should close a clearance.

The later wire capture distinguishes a processing FSM (no MRN) from a
terminal FSM referencing the clearance MIN. In 1.3.9 only an explicit
withdrawal matching the station, flight and live PREDEP identity closes
the referenced clearance. It cannot close the original TELEX again.
If a MIN is reused, all matching open replies are blocked. The original
clearance and the notice remain readable. A queued reply is removed, not
an already published packet. Missing acknowledgements alone are not proof
of cancellation.

## C++ port comparison (read-only)

The private port's zibomod/fms.inc:12422 also uses pending, not just unread,
for the ATC cue. It accepts a missing MRN as an ordinary scoped uplink
(13218, 13422) and can answer it without an established logon (5522, 5977,
7528). It does not prove the association with the published PREDEP in that
case. A positive MRN can match the port's local PDC number, which is not on
the TELEX. The request's delivered status is 9 (11905, 8606), whereas the
terminal match only handles 2/3/10 (13343). The current response tests
verify the received row, not closure of the request. Independent PDC uses
different expiry rules from ordinary FANS messages (1940, 12751).

Separate port investigation: exercise the exact no-MRN and conflicting-MRN
cases, original request retirement, duplicate and reset behavior, and
controller-expiry reports before changing the port. No port change or port
test was performed as part of this Lua candidate.

## Follow-up: clearance versus status (public Lua only)

The original local candidate failed on both stock baselines: after publication,
`/data2/80//WU/PDC REQUEST REJECTED` changed the outgoing row from 9 to 11.
The new fixture first reproduced this before the implementation changed.

* `src/cpdlc_dual_shared.lua`: separate the header, optional timestamp and
  departure ICAO from the initial subject and status. Bare headers and
  negative/status reports do not qualify. A runway restriction after the
  clearance is not a rejection. ROUT, CLRD and VECT are payload fields.
* `src/cpdlc_dual_protocol.lua`: keep these notices visible in the ATC log
  without response, timeout, I06 inference or downlink correlation. A
  standalone clearance that did not satisfy the admission rules cannot
  acquire response rights retroactively via a later logon. New current-session
  messages still use the established session path.
* `tests/dual_cdu_scenarios.lua`, predep_without_logon: both sending seats,
  both PREDEP paths, opposite seat reviewing the uplink, no reply for a
  notice, original SENT retained, later genuine clearance accepted. Includes
  CLEARANCE STANDBY, CLEARANCE NOT AVAILABLE, timestamp-only headers,
  runway restrictions and logon after an airport mismatch.
* Independent review checked the decision boundary and the receipt-time
  authority. The classification is limited to recognizable headings and
  leading status phrases, not a general natural-language parser. The
  no-MRN transport ambiguity described above remains.

The separate C++ comparison above is historical. No private port changes
were made in this public Lua follow-up.

Final local verification: regenerated using `tools/make_patch_payloads.py`
against Zibo 4.05.35 and LevelUp S1.50A. Both products passed the pipeline
idempotence check. The installed FMS SHA-256 values are:

* Zibo: `8b41f310a1e399420b0fdc9b447169958ceaa1d0e72d6bd86bb551f957ad89de`
* LevelUp: `a8ef91ca6738eb79567822b3921ddfedbef2d902a92aee136b34a9eecc112406`

Final LuaJIT run, `DualCduFocusedTests.test_installed_native_and_adapter_contracts`,
eight scenarios listed above on each product. Zibo with
the pinned I06 delta: predep_without_logon and intentional_response PASS.
The I06 session case CLD TEST CLEARANCE is separate from standalone PREDEP. The added
case CLEARANCE IS NOT AVAILABLE passed. The two independent reviewers
confirmed the final corrections without remaining blockers. The package
integrity test, all three manifests' payload hash/size checks, source
equality including the JSON block markers and git diff --check passed.
The release review added subject-only notices (CLEARANCE, STATUS and IS)
with no payload after the subject. These must stay non-actionable on both
CDUs and must leave the request open for the next eligible clearance.
The classifier matrix covers five heading forms with 28 notice and six
clearance suffixes. STATUS is a notice even when followed by ACCEPTED.
WAIT is a status word, not an airport. No live transport was used.

The recognized positive forms are CLEARED, terminal REVISED, ROUT AS FILED,
CLRD AS FILED and VECT TO a five-letter fix. A field name alone is not
evidence. Unknown formats may require controller clarification. The I06
session exception does not authorize standalone PREDEP.

## EGLL: addressed grant without CLD/PDC or logon

30 Dec 2026, HoppieBridge log lines 136, 146 and 155. The original TELEX
request and the two separate CPDLC polls are reproduced verbatim in
`test_predep_egll` (C++) and `cases.predep_egll` (Lua). No logon credentials
are in the tests. Processing MIN 10270/NE leaves SENT unchanged. MIN 10273/R
has no MRN and begins with the callsign, not a CLD/PDC header. The manually
sent TELEX WILCO in the log is not a CPDLC reply or a delivery confirmation.

* The bare grant must have the complete addressed runway, SID, initial
  climb, squawk and next-frequency fields as displayed. Only a unique live
  published request to the sender with matching flight and destination may
  close. No inference from an omitted response attribute. A malformed or
  unmatched grant has no reply rights or response alert.
* The four wrapped lines fit on 1/1. Both CDUs select the row in ATC LOG,
  offer ROGER instead of WILCO or REJECT and send CPDLC
  `/data2/<local MIN>/10273/N/ROGER` to EGLL, even after 101 simulated
  seconds. Either seat may request and the opposite seat can respond once.
* Tests cover wrong flight, destination, sender, local MRN, missing
  attribute, truncation, joined display tokens, ambiguity and an active
  session with a truncated message. An unmatched notice does not reserve
  the MIN against a corrected grant. A bound addressed MIN is reserved in
  the bounded receipt history, including against a legacy-format replay.
* This is a focused offline replay, not an installed-aircraft or controller
  acceptance test. No build of the plugin, deployment or release.

### Public Lua verification

The original request and polls match log lines 136, 146 and 155 verbatim.
The first LevelUp run failed at the cross-format replay after reset. The
successor was CLOSED (11) instead of SENT (9). A change of generation
ended the MIN reservation. The refused CLD variant must remain in the
receipt history across that reset. The final test retains the original
assertion and adds a replay with the display markers removed. The receipt
key for an addressed grant now uses the same visible text as validation.
The subsequent frequency change still binds the successor. This is an
intentional fix for standalone PREDEP.

The independent read-only review found no remaining EGLL blocker. The
focused `DualCduFocusedTests.test_installed_native_and_adapter_contracts`
run exited 0 in 263.190 s. Both Zibo 4.05.35 and LevelUp V2.S1.50A passed
`predep_egll`, `predep_eddk`, `protocol_realism`, `intentional_response`
and `predep_without_logon`. The EGLL case exercised both CDU directions,
the original polling sequence, ROGER, duplicate suppression and negative
cases. Both package integrity checks passed. The shared, protocol and UI
payloads matched their sources including the block markers.

Verified result SHA-256 values for the patched FMS

* Zibo 4.05.35 `15984887460e17a95fb0593998e4c2962ac6aca4680dc7d58b34f8e0d7b294ab`
* LevelUp V2.S1.50A `d45e0f99f45f09d307f14db544a7891244ad6f5a9607100ee6ea8623442bf990`
