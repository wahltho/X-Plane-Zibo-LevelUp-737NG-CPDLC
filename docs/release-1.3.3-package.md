# CPDLC 1.3.3 Experimental Beta package qualification

Prepared on 2026-12-07. Publication is a separate authorized operation; no deploy.

Final archive: `X-Plane-Zibo-LevelUp-737NG-CPDLC-v1.3.3.zip`, 306218 bytes.
SHA-256: `465fc2b7c392a850b9563b36759429196ed8ed0bb153a47a8b2de2fc4ca2a5aa`.
The adjacent `.zip.sha256` records this digest and exact filename.

The archive was built twice with identical bytes; all 136 entries passed CRC,
path, duplicate, timestamp and mode checks. Only README, CHANGELOG,
RELEASE_NOTES and INSTALLATION differ from the qualified combined candidate.
All 132 other entries, 61 payloads, both product manifests, the root router,
installer and ownership files are unchanged. All 122 payload/archive-alias
copies were checked against their declared sizes and SHA-256 digests.
The extracted installer CLI help also passed.

Root manifest: `0b3f9ffa8c0ff1038d3f4234b553876b28035472b2902c0b001957fbe6387d69`.
Zibo manifest (60 targets): `56868e47ac9107de2d3c2358853eec4eaf324ab63f9d100c9cd5165e9fa61ffc`.
LevelUp manifest (65 targets): `89cb7ac750bdce04e75394cbdb734aaf5ad8d619ec9bca6770dd62fb3d3a04b1`.

The retained qualification includes 32 Standalone lifecycle tests, 19 focused
Lua checks, two exact MTK-installed FMS capture checks, and the repaired MTK
Core's 161-test gate plus 8 copied Reset/Undo and 8 managed lifecycle cases
for both 1.3.2 and 1.3.3. Four S1.50 controls remained blocked without writes.
Standalone success is not substituted for MTK transaction evidence.
The release-only delta passed 8 package/ACF checks; one additional native ACF
comparison was explicitly skipped because ZIBO_40535_ROOT was not set. This
does not replace the earlier complete-aircraft dry qualification. The corresponding catalog
passed 3 authoring checks and 309 focused Core tests, with no failures or skips.
Independent release-delta review found no open P1/P2; the final installation
instruction correction was separately checked before publication.

MTK 0.33.0 and catalog 2.0.11 are required. Final catalog SHA-256:
`89f48d4364de1fe3f150ac73f7ba31c4c923023c55c611d3413d3291563de851`. It is structurally identical to the dry-test
catalog `bcc3ba0c0a1ad5fc09045ab5b6fa9689b06001257de42612788845da6f328f02`; only canonical
JSON formatting changed. S1.50 approvals and upstream packages remain empty.

Simulator loading/reloading, physical CDU, live Hoppie/SayIntentions, and
Upper DU visibility/clearing/electrical/dimming acceptance remain open.
This release is Experimental Beta and does not change the Stable release.
