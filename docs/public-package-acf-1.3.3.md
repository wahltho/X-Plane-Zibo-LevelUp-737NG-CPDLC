# Public-package ACF integration: 1.3.3 (unreleased)

Source candidate only. No application/plugin build, release, deploy or
simulator acceptance is claimed. Private fixture archives and Core-only test
assemblies are test machinery, not a release or operational installation.

## Native Instrument Contract

The reference is Zibo 4.05.35 `b738.acf`, lines 49091-49111. All 21 native
instrument lines are retained, except the owned instrument name becomes
`gen_rotary CPDLC PATCH ATC MSG`. Position, empty DATAREF, SHOW_EQUAL on
`laminar/B738/atc_message`, image, glass lighting, rheostat 4, bus 3, frames and
NO_CLICK settings are unchanged. No Lua consumer, ACARS instrument, texture,
complete ACF or complete upstream Lua file is added.

`patches/LevelUp.upper-du-atc.json` uses `exact-text-replacements-v1`. Its
21-line old anchor spans the final EICAS fuel TOTAL instrument, all three
END_GROUP closures and `GROUP Lower DU`. The inserted native instrument is
outside the closed EICAS group, immediately before Lower DU. Earlier fuel
TOTAL instruments are not anchors. Ownership is the FMS plus exactly
`737_60NG.acf`, `737_70NG.acf`, `737_80NG.acf`, `737_90NG.acf`, `737_9ENG.acf`.
Each ACF has native-name and `IMAGE EICAS/atc_message` signatures, so an
unowned foreign ATC consumer is detectable without full-file hash ownership.

## Manifest And Archive Contract

- Root schema 6 routes each actual product to a size/SHA-256-bound sidecar.
  Its 60 FMS targets, module and two FMS baselines remain technical oracles,
  not an installer fallback. Older MTK readers must reject schema 6.
- `package-manifest.zibo.json`: schema 3, same package identity/version,
  only `zibo-737ng`, CPDLC module, 60 FMS targets and the Zibo .35 baseline.
- `package-manifest.levelup.json`: schema 3, only `levelup-737ng`, CPDLC,
  60 FMS plus five ACF targets, one six-file S1.50 baseline. `additiveTargets`
  names exactly the five ACFs for the parent's bounded legacy-state migration.
  S1.51C is a structural fixture, not an exact-hash baseline despite its FMS
  matching Zibo; no cross-product exact-baseline fallback is introduced.
- The release inventory includes both sidecars and the union of 61 payloads,
  including the ACF payload under `modules/cpdlc/`. Only private fixture archives
  are generated for the approved tests; no release archive is published.
- There is no existing `requiredExistingFiles` contract in Core or the public
  installer, so no unused field is emitted. The stock PNG pair is verified
  during generation; installation prerequisites remain owned by the installer.

## Mechanical Evidence

Generation used these complete, read-only originals:

- Z35: `/Users/wahltho/dev/Zibo Mod/Original/Zibo Mod Original/B738X_XP12_4_05_35`
- LU50: `/Users/wahltho/dev/Zibo Mod/Original/737NG Series_V2.S1.50A`
- LU51C: `/Users/wahltho/dev/mtk-cpdlc-132-check/full-original-fixtures/levelup-737ng`

All five ACF boundaries in both LevelUp roots accepted the same payload. Both
existing 64x16 PNGs are byte-identical across all three aircraft roots:

| Existing file in `cockpit_3d/generic/EICAS/` | SHA-256 |
| --- | --- |
| `atc_message.png` | `22078c0857e9cb58dfca19784e68e995283cfb262ff5c28854a39ec784104b3d` |
| `atc_message-1.png` | `44b0c018e8a99b0eaca9a723822afb6620c666f16c23e310213f42390fa7098c` |

The initial Upper-DU-only snapshot retained all 60 existing payloads against
HEAD `14a60a19fea393deaacbe77c6d2d982f4e81defa`. The user subsequently approved
the independently reviewed Dual-CDU frame-isolation correction documented in
`fo-frame-isolation-2026-12-06.md`. The combined candidate intentionally changes
only `patches/B738.a_fms.lua.dual-ui.json`; the other **59/60 existing payloads
and path/size/SHA-256 metadata remain unchanged**, including callsign recovery
and transport. Root/sidecar hashes and FMS result hashes are regenerated from
that UI source. Earlier Upper-DU-only archive/result hashes are not final
combined-candidate evidence.

## Pending Gates

`tests/test_acf_payload.py` defines native-contract, bounded-anchor, LF/CRLF,
roundtrip, idempotence, ambiguity, partial-block, mutation and companion cases.
Complete fixture checks use `ZIBO_40535_ROOT`, `LEVELUP_V2S150_ROOT` and
`LEVELUP_V2S151C_ROOT`. Generator option: `--levelup-v2s151c-root`.
The parent owns standalone lifecycle tests and execution. Runtime still needs
all five LevelUp variants, ATC cue visibility/clearing, electrical/dimming
behavior, loading/reloading, and unchanged Zibo behavior. Physical CDU and live
Hoppie acceptance remain open independently.

## Independent MTK Core Review

Read-only review of the other worker's implementation in
`/Users/wahltho/Documents/Projects/Maintenance Toolkit`, 2026-12-06. No MTK
file was edited and no test, build or provisioning operation was executed by
this reviewer. **No actionable P0/P1 source finding was identified** in the
requested routing, provenance, historical behavior and catalog changes.

| Requested surface | Static finding |
| --- | --- |
| Historical schema 3/4/5 | With no route map, selector returns the original root bytes and parsed root; adapter keeps the historical conversion. Declared routing metadata on old schemas fails rather than silently changing semantics. |
| Actual product vs shared entry | Provision/proof pass the group's single explicit product. Shared CPDLC source entries may still name both products; sidecars must name exactly the selected product. |
| Router validation | Schema 6 is source-only; canonical distinct routes, size/hash, identity, version, repository, restart and exact module identity are checked. There is no root-module or other-product fallback. |
| Root receipt binding | Provision records the root SHA-256, not the sidecar SHA-256. The root binds the route's sidecar hash; the original archive hash binds all source bytes. |
| Archive proof | Proof reopens the verified archive, reselects by actual group product and reconstructs the adapter module. Exact serialized module equality and every payload hash are compared with the prepared package. |
| Aggregate schema | Selected sidecar schema, not router schema 6, determines the materialized module/aggregate schema. Ordinary loader Parse rejects an unselected router. |
| Catalog and ownership | current/next catalogs are byte-identical at 2.0.11/minToolkit 0.33.0; CPDLC advertises schema 6. Ownership adds only the five ACF paths and ten requested signatures, with no companion full-file hashes. App declaration is 0.33.0. |
| Historical provenance | Entire `aircraftCompatibility` object is structurally identical to catalog HEAD: historical artifact/approval/baseline bindings were not rewritten. |

Reviewed Core sources and their SHA-256 at review completion (relative to
`src/LevelUp.NavTableUpdater.Core/`):

| Source | SHA-256 |
| --- | --- |
| `Content/CatalogProductManifestSelector.cs` | `42ad4eea973aff4fc76d7f743ce2f59b453c49758e267eca79be7e5f48cd3381` |
| `Content/CatalogSourceAdapter.cs` | `aecec0d5718a6214cc35661c5a2120cda555971a75efe5e09ec9bc2a1a5f72db` |
| `Content/CatalogGroupReleaseSource.cs` | `695b4aa31bfa0ee23e5cc4d73167da8cdf124423503f1e055fa3f695074c68ac` |
| `Content/CatalogArtifactProof.cs` | `8c8167ca1aa7f1fc2add990daebc4c76ffb76b6adbf12c6611fa12ee3387c2df` |
| `Manifest/CompatibilityPackageManifest.cs` | `ddf88b93b51c0d13b467b7680b130de75968bfeb146e2f5aee798123cdad7985` |
| `Manifest/CompatibilityPackageManifestParser.cs` | `7f09dbecd1f67c0d2c457e3cbb920d3262d220286cab10c7ec03b5c0eb4c2953` |

Both catalog files: `bcc3ba0c0a1ad5fc09045ab5b6fa9689b06001257de42612788845da6f328f02`.
App project: `295ad71d40d28b54c123e3471736c71d167e5d60f2381023875e405a73b21bb3`.
Synthetic routing tests were read, not executed. Real historical lifecycle,
companion composition, rollback and simulator evidence remain the parent's
separate gates; this is not a claim that those runs passed.
