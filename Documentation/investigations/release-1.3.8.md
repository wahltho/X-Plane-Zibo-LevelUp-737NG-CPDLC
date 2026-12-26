# CPDLC 1.3.8 release evidence

The candidate was frozen before the installer runs. The following evidence
applies only to the 608,848-byte ZIP with SHA-256
`36b3618d71fc9d5e1afff48a3853544192f1a5f428da3038bcd2ef1bf75ce811`.
Earlier candidate builds are excluded.

* ZIP CRC, unique member names, exact source bytes and module copies passed
  for all 156 entries. All payload sizes and digests matched the root,
  LevelUp and Zibo manifests (60, 69 and 60 entries respectively).
* Root manifest SHA-256:
  `8ec8b3b5d8ae27697b3ae0d6bd740ee8393718fe00b3a31b0d187889d3592184`.
  The published 1.3.7 archive was checked against its GitHub asset digest;
  its four changed block hashes are explicit migration inputs.
* Independent read-only reviews checked the final classifier, both CDU
  handlers, the archived module layout and the MTK ownership contract.
  The notice/clearance matrix covers 170 combinations. Only the documented
  heading and payload forms are recognized, not arbitrary free text.
* LuaJIT: eight focused groups on each of Zibo 4.05.35 and LevelUp S1.50A.
  The separate Zibo I06 configuration passed predep_without_logon and
  intentional_response. Package and marked migration: 14 methods passed.
* Standalone: four methods passed using the actual 1.3.6 and 1.3.7 ZIPs and
  isolated Zibo 4.05.35 and LevelUp 2.S1.51C copies. Update, repeat,
  verification, uninstall, custom-file retention and modified-block
  rejection were checked. No simulator or installed aircraft was used.

See [PREDEP](predep_without_logon.md) for the decision boundary. Live
provider behavior, physical CDUs and simulator acceptance remain unverified.
