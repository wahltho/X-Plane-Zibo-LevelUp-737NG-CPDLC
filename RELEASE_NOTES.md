# CPDLC 1.3.11 - Experimental Beta

Either CDU can now acknowledge an addressed `CLRD TO` departure clearance
without an ATC logon or a CLD/PDC prefix. The sender, callsign and destination
must match a single outstanding PREDEP request. The clearance must include
the runway, SID, initial climb, squawk and next frequency. For response
class R, open the clearance in ATC LOG and press `SEND>` (5R) for ROGER. The other CDU
cannot send a second acknowledgement.

An incomplete or ambiguous clearance stays readable and leaves the request
open. A repeated clearance with changed spacing or display markers cannot
close a later request, even after a reset while the receipt remains in history.

Since 1.3.10, the patch prevents MESSAGE CLOSED on an OPEN PREDEP clearance
without logon. Once the clearance is matched, the 100-second uplink counter no longer prevents
either CDU from replying. The original request deadline still applies.
An explicit cancellation or reset retires the clearance. ATN reply actions
require COM3 data. A response already handed to the bridge cannot be sent
again just because COM3 drops during the status change.

On the ACARS or departure request page, send PREDEP to the departure station.
Either CDU can respond from the ATC LOG to a matching CLD/PDC clearance even
without an ATC logon. The request moves from SENT to RESPONSE RCVD. The
clearance remains open until the crew answers; the ATC indication can therefore
stay on after all messages have been read.

The exception needs one published, unexpired request, the correct sender and
compatible airport, no positive MRN, and an eligible response attribute.
Rejections, standby messages and incomplete headers cannot close the request
or enable a reply. Publication does not prove delivery, and a late reply with
no reference cannot always be distinguished from a new one.

Since 1.3.9, numbered CLD/PDC clearances can join the callsign and CLRD,
as in `RYR2277CLRD TO LOWS`. The flight and destination must match the
request, and the message must include runway, SID and squawk. FSM reports,
incomplete clearances, cancellations and a bare REVISED remain read-only.
An explicit FSM cancellation with the correct station, flight and clearance
reference also closes the earlier clearance on both CDUs. A processing
notice or missing acknowledgement alone does not cancel it.
The short CLEARED, ROUT or CLRD AS FILED and VECT TO forms remain supported.
Unrecognized wording can remain readable without offering a reply.
Check the full clearance with the controller if the format is not recognized.

- Preserves `hoppiebridge/*`, CPDLC/TELEX and `SERVER/inforeq` weather requests.
- Optional Helpers own provider selection, credentials, HTTP and translation.
  Neither YAL nor the private C++ port is a runtime dependency.
- Emptying the outbox means Helper takeover, not confirmed network delivery.
- Late replies after invisible request changes cannot be correlated reliably;
  no new request/ACK interface is required for this integration.
- Retains Captain/FO separation, LevelUp Upper DU cues and DingDong assets.
- Updates exact published predecessor blocks only; modified blocks fail closed.
- Use MTK 0.35.0 or later with a catalog listing CPDLC 1.3.11.
  LevelUp S1.50 remains blocked in MTK.

See the [PREDEP review](Documentation/investigations/predep_without_logon.md)
and the [prior Helper weather qualification](docs/helper-weather-1.3.7.md).
Simulator, physical CDU and live Hoppie/SayIntentions acceptance remain open.
Restart X-Plane after updating.
