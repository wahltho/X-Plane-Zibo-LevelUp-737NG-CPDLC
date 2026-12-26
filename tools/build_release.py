#!/usr/bin/env python3
"""Build a deterministic CPDLC source-patch release archive."""

from __future__ import annotations

import hashlib
import json
import zipfile
from pathlib import Path


REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
DIST_ROOT = REPOSITORY_ROOT / "dist"
_MANIFEST = json.loads((REPOSITORY_ROOT / "package-manifest.json").read_text(encoding="utf-8"))
MODULE_ID = "cpdlc"
PRODUCT_MANIFESTS = tuple(route["path"] for route in _MANIFEST.get("productManifests", {}).values())
_PRODUCTS = [json.loads((REPOSITORY_ROOT / path).read_text(encoding="utf-8")) for path in PRODUCT_MANIFESTS]
MODULE_PAYLOADS = tuple(dict.fromkeys(
    item["path"] for manifest in [_MANIFEST, *_PRODUCTS] for item in manifest["payloads"]
))
PACKAGE_FILES = (
    "CHANGELOG.md",
    "INSTALLATION.md",
    "LICENSE",
    "README.md",
    "RELEASE_NOTES.md",
    "RUNTIME_TEST_PLAN.md",
    "SOURCE.md",
    "package-manifest.json",
    "patchlib.py",
    "z_Install.py",
    "standalone_guard.py",
    "standalone-ownership.json",
    "patches/LevelUp.datalink-sound.json",  # exact published 1.3.5 retirement contract
    "docs/levelup-chime-1.3.6.md",
    "docs/helper-weather-1.3.7.md",
    "Documentation/investigations/predep_without_logon.md",
) + PRODUCT_MANIFESTS + MODULE_PAYLOADS


def main() -> int:
    manifest = json.loads(
        (REPOSITORY_ROOT / "package-manifest.json").read_text(encoding="utf-8")
    )
    version = manifest["packageVersion"]
    archive = DIST_ROOT / f"X-Plane-Zibo-LevelUp-737NG-CPDLC-v{version}.zip"
    checksum = archive.with_suffix(archive.suffix + ".sha256")
    DIST_ROOT.mkdir(exist_ok=True)

    timestamp = (2026, 1, 1, 0, 0, 0)
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as bundle:
        for relative in PACKAGE_FILES:
            source = REPOSITORY_ROOT / relative
            if not source.is_file():
                raise FileNotFoundError(relative)
            info = zipfile.ZipInfo(f"X-Plane-Zibo-LevelUp-737NG-CPDLC-v{version}/{relative}", timestamp)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            bundle.writestr(info, source.read_bytes())
        for relative in MODULE_PAYLOADS:
            source = REPOSITORY_ROOT / relative
            info = zipfile.ZipInfo(
                f"X-Plane-Zibo-LevelUp-737NG-CPDLC-v{version}/modules/{MODULE_ID}/{relative}",
                timestamp,
            )
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            bundle.writestr(info, source.read_bytes())

    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    checksum.write_text(f"{digest}  {archive.name}\n", encoding="utf-8")
    print(archive)
    print(checksum)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
