# CPDLC 1.3.11 Experimental Beta candidate

The standalone package adds an addressed `CLRD TO` clearance without a
CLD/PDC prefix or logon. See [PREDEP evidence](predep_without_logon.md).
The public patch uses the existing bridge interface.

## Archive

* ZIP SHA-256 `c0da52645c2580b633ecb92132ec703a75d4a2a714e7d71abbea54c6da583611`
* Root manifest `059137f4043804bf8b2d421d06898e98b3325aadb84a229c2c276a461519650e`
* LevelUp manifest `a9ffe9846a588f0238e5df8d4accd87fec028fe5a73b145e81fac4c3ef7b9aa3`
* Zibo manifest `2d9087494ced339ecf159cee3970e9fb14cabfa606df84f634cc6eb15c1b9015`
* Published predecessor ZIP `6f9443b7c6882b3815dccc042ad8d2856ea3eda5d0e8cf7618849045f1e57ca6`

The generator checked both LevelUp sets of five ACFs and the original ATC
and ACARS images. It reproduced the FMS hashes in [SOURCE.md](../../SOURCE.md).
The archive passed CRC, checksum, uniqueness and byte comparison for all
156 entries. The three manifests verified 60, 69 and 60 payloads respectively.
The three changed Lua blocks matched their sources including markers.
Independent review checked the exact 1.3.10 predecessor blocks and the archive.
The final rebuild corrected the Helper link and the 5R instruction. A
comparison of every entry confirmed only README.md and RELEASE_NOTES.md
changed between the tested archive and the final candidate.

## Offline checks

The archived installer passed check, install and verify on disposable
copies of Zibo 4.05.35, LevelUp V2.S1.50A and the LevelUp S1.51C fixture
from the 1.3.10 qualification. The installed FMS hashes matched SOURCE.md.
LuaJIT passed predep_egll, predep_eddk, protocol_realism, intentional_response
and predep_without_logon on all three. The S1.51C stock FMS is byte-identical
to Zibo .35. The replay used the Zibo FMS pipeline for that stock input and
the LevelUp product installer independently produced the same bytes.

The package and lifecycle run passed 41 tests. It covered package integrity,
marked migration, ACF boundaries, ACARS and Upper DU, sound and the published
1.3.10 upgrade. Both product upgrades kept the original backups, passed verify
and repeat installation and restored the original files on uninstall. Changed
owned blocks were rejected without writes. The initial runner had one loader
error for test_native_source because test_dual_cdu was outside the Python
search path. With the repository and tests directory on PYTHONPATH, all five
native-source tests passed. The combined result is 46 passes across the two
runs, plus the focused LuaJIT scenarios above.

MTK catalog 2.0.25 lists 1.3.10. A catalog listing 1.3.11 is needed for
MTK distribution. S1.50 remains blocked there. No catalog changes, live
provider, simulator or physical CDU tests, publication or deployment.
