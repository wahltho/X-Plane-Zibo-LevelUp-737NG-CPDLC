# CPDLC 1.3.9 Experimental Beta

Only the 613,581-byte archive with SHA-256
`335f3f5541f1978c2fa1c5450922af211a7e49f90455a39c22d99c0b021e40eb`
is the release candidate. Earlier candidates were superseded during review.

* ZIP CRC, unique member names, byte comparisons with source and module
  copies passed for all 156 files. The root, LevelUp and Zibo manifests
  bind 60, 69 and 60 payloads respectively, including the product routes.
  Root SHA-256: `45df58b432b6f597c0857e23f3c50515cba69c2de443c69cd01927aaeeae8dae`.
* The published 1.3.8 ZIP hash is
  `36b3618d71fc9d5e1afff48a3853544192f1a5f428da3038bcd2ef1bf75ce811`.
  The shared and protocol block hashes are explicit migration inputs.
* Independent review checked the source, ownership, 58 marker pairs and
  migration. The focused follow-up checked short PDC, reused MIN, queued
  replies and the session fallback after withdrawal.
* The wire replay used a processing FSM, a WU CLD and a separate TELEX,
  then an NE FSM referencing the CLD. Both seats on Zibo .35 and LevelUp
  S1.51C answered the open clearance, and neither could reply after an
  explicit withdrawal at 30 or 600 simulator seconds. Each bridge item
  was handed to the native polling code separately. The test did not
  connect to a live provider.
* The shared PREDEP corpus contains 23 clearances, 63 notices and four
  ordinary texts. Each request direction checks 90 classifications and
  86 response keys. Additional scenarios exercise terminal notices,
  unrelated references, short forms and the publication boundary.
* LuaJIT PREDEP and intentional response scenarios passed on Zibo .35,
  LevelUp S1.51C and the standalone S1.50A comparison. All 20 package,
  marked migration and standalone tests passed on isolated .35 and S1.51C
  inputs. The published 1.3.6, 1.3.7 and 1.3.8 predecessors were updated,
  updated again, verified and uninstalled. Altered blocks were rejected.

See [PREDEP](predep_without_logon.md). No aircraft installation, simulator,
physical CDU or network service was used for qualification.
