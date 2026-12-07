#!/usr/bin/env python3
"""Install and manage the Zibo/LevelUp CPDLC patch."""

from __future__ import annotations

from standalone_guard import native_operation, owned_write, owned_replace, owned_unlink, owned_copy, owned_rmtree, owned_mkdir

import argparse
import json
import os
import shutil
import stat
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path, PurePosixPath
from typing import Any

from patchlib import (
    PatchError,
    apply_operation,
    load_json,
    remove_operation,
    sha256_bytes,
    sha256_path,
)


PACKAGE_ROOT = Path(__file__).resolve().parent
MANIFEST_PATH = PACKAGE_ROOT / "package-manifest.json"
STATE_DIRECTORY = ".zibo-cpdlc-patch"
STATE_FILENAME = "state.json"
LEVELUP_ACFS = tuple(f"737_{variant}NG.acf" for variant in ("60", "70", "80", "90", "9E"))
ATC_IMAGES = ("cockpit_3d/generic/EICAS/atc_message.png", "cockpit_3d/generic/EICAS/atc_message-1.png")
ACARS_IMAGES = ("cockpit_3d/generic/EICAS/acars_message.png", "cockpit_3d/generic/EICAS/acars_message-1.png")


def _safe_relative_path(value: str) -> Path:
    posix = PurePosixPath(value)
    if posix.is_absolute() or not posix.parts or ".." in posix.parts:
        raise PatchError(f"Unsafe relative path in manifest: {value!r}")
    return Path(*posix.parts)


def _load_manifest(aircraft_root: Path | None = None) -> dict[str, Any]:
    manifest = load_json(MANIFEST_PATH)
    if manifest.get("schemaVersion") == 6:
        if aircraft_root is None:
            raise PatchError("An aircraft root is required to select the product manifest")
        levelup = [name for name in LEVELUP_ACFS if (aircraft_root / name).is_file()]
        zibo = any((aircraft_root / name).is_file() for name in ("b738.acf", "b738_4k.acf"))
        if levelup and zibo or not levelup and not zibo:
            raise PatchError("Aircraft product is missing or ambiguous")
        if levelup and len(levelup) != len(LEVELUP_ACFS):
            raise PatchError("The LevelUp installation must contain all five ACF variants")
        product = "levelup-737ng" if levelup else "zibo-737ng"
        routes = manifest.get("productManifests", {})
        if set(routes) != set(manifest.get("supportedProducts", [])):
            raise PatchError("Product manifest routes do not match supported products")
        route = routes[product]
        path = PACKAGE_ROOT / _safe_relative_path(route["path"])
        if path == MANIFEST_PATH or path.stat().st_size != route["size"] or sha256_path(path) != route["sha256"]:
            raise PatchError("Product manifest integrity check failed")
        selected = load_json(path)
        for field in ("packageId", "packageVersion", "repositoryUrl"):
            if selected.get(field) != manifest.get(field):
                raise PatchError(f"Product manifest identity mismatch: {field}")
        if selected.get("supportedProducts") != [product] or "productManifests" in selected:
            raise PatchError("Product manifest applicability is invalid")
        manifest = selected
    if manifest.get("schemaVersion") != 3:
        raise PatchError("Unsupported package manifest schema")
    if manifest.get("packageId") != "wahltho.zibo-40535.cpdlc":
        raise PatchError("Unexpected package identity")
    _validate_baselines(manifest)
    return manifest


def _baseline_file_map(baseline: dict[str, Any]) -> dict[str, dict[str, Any]]:
    files = baseline.get("files", [])
    result = {item["relativePath"]: item for item in files}
    if len(result) != len(files):
        raise PatchError(f"Duplicate file in baseline: {baseline.get('id', '<unknown>')}")
    return result


def _validate_baselines(manifest: dict[str, Any]) -> None:
    target_paths = {target["relativePath"] for target in manifest.get("targets", [])}
    baselines = manifest.get("supportedBaselines", [])
    if not target_paths or not baselines:
        raise PatchError("Manifest contains no targets or supported baselines")
    identifiers = [baseline.get("id") for baseline in baselines]
    if any(not value for value in identifiers) or len(set(identifiers)) != len(identifiers):
        raise PatchError("Supported baseline identifiers are missing or duplicated")

    fingerprints: set[tuple[tuple[str, str], ...]] = set()
    for baseline in baselines:
        files = _baseline_file_map(baseline)
        if set(files) != target_paths:
            raise PatchError(
                f"Baseline target closure mismatch: {baseline['id']}"
            )
        fingerprint = tuple(
            sorted((relative, metadata["sourceSha256"]) for relative, metadata in files.items())
        )
        if fingerprint in fingerprints:
            raise PatchError(f"Duplicate source fingerprint: {baseline['id']}")
        fingerprints.add(fingerprint)
        for relative, metadata in files.items():
            for field in ("sourceSha256", "resultSha256"):
                value = metadata.get(field)
                if not isinstance(value, str) or len(value) != 64:
                    raise PatchError(
                        f"Invalid {field} for {baseline['id']}: {relative}"
                    )


def _validate_payloads(manifest: dict[str, Any]) -> None:
    declared = {item["path"]: item for item in manifest["payloads"]}
    referenced = {target["payload"] for target in manifest["targets"]}
    if set(declared) != referenced:
        raise PatchError("Manifest payload declarations do not match target references")
    for relative, metadata in declared.items():
        path = PACKAGE_ROOT / _safe_relative_path(relative)
        if not path.is_file():
            raise PatchError(f"Missing patch payload: {relative}")
        if path.stat().st_size != metadata["size"] or sha256_path(path) != metadata["sha256"]:
            raise PatchError(f"Patch payload integrity check failed: {relative}")


def _state_path(aircraft_root: Path) -> Path:
    return aircraft_root / STATE_DIRECTORY / STATE_FILENAME


def _load_state(aircraft_root: Path) -> dict[str, Any] | None:
    path = _state_path(aircraft_root)
    return load_json(path) if path.exists() else None


def _validate_state_identity(state: dict[str, Any], manifest: dict[str, Any]) -> None:
    if state.get("packageId") != manifest["packageId"]:
        raise PatchError("Installed state belongs to a different package")


def _target_path(aircraft_root: Path, target: dict[str, Any]) -> Path:
    return aircraft_root / _safe_relative_path(target["relativePath"])


def _detect_baseline(
    aircraft_root: Path, manifest: dict[str, Any]
) -> dict[str, Any] | None:
    actual: dict[str, str] = {}
    for target in _unique_targets(manifest):
        path = _target_path(aircraft_root, target)
        if not path.is_file():
            raise PatchError(f"Required aircraft file is missing: {target['relativePath']}")
        actual[target["relativePath"]] = sha256_path(path)

    matches = []
    for baseline in manifest["supportedBaselines"]:
        files = _baseline_file_map(baseline)
        if all(actual[relative] == metadata["sourceSha256"] for relative, metadata in files.items()):
            matches.append(baseline)
    if len(matches) == 1:
        return matches[0]
    if len(matches) > 1:
        raise PatchError("Source files ambiguously match multiple supported baselines")

    return None


def _targets_by_path(manifest: dict[str, Any]) -> dict[str, list[dict[str, Any]]]:
    """Targets grouped per file in manifest order: one pipeline per file."""
    grouped: dict[str, list[dict[str, Any]]] = {}
    for target in manifest["targets"]:
        grouped.setdefault(target["relativePath"], []).append(target)
    return grouped


def _unique_targets(manifest: dict[str, Any]) -> list[dict[str, Any]]:
    return [targets[0] for targets in _targets_by_path(manifest).values()]


def _apply_pipeline(data: bytes, targets: list[dict[str, Any]]) -> bytes:
    for target in targets:
        payload = load_json(PACKAGE_ROOT / _safe_relative_path(target["payload"]))
        data = apply_operation(data, target["operation"], payload)
    if targets[0]["relativePath"] in LEVELUP_ACFS:
        lines = data.decode("utf-8").splitlines()
        for image in ("atc_message", "acars_message"):
            if sum(line.strip() == "IMAGE EICAS/" + image for line in lines) != 1:
                raise PatchError(f"LevelUp ACF must contain exactly one {image} instrument")
    return data


def _remove_pipeline(data: bytes, targets: list[dict[str, Any]]) -> bytes:
    for target in reversed(targets):
        payload = load_json(PACKAGE_ROOT / _safe_relative_path(target["payload"]))
        data = remove_operation(data, target["operation"], payload)
    return data


def _transform_targets(
    aircraft_root: Path, manifest: dict[str, Any], baseline: dict[str, Any] | None
) -> dict[str, bytes]:
    if any(target["relativePath"] in LEVELUP_ACFS for target in manifest["targets"]):
        for relative in ATC_IMAGES + ACARS_IMAGES:
            if not (aircraft_root / relative).is_file():
                raise PatchError(f"Required original LevelUp image is missing: {relative}")
    transformed: dict[str, bytes] = {}
    baseline_files = _baseline_file_map(baseline) if baseline is not None else None
    for relative, targets in _targets_by_path(manifest).items():
        source = _target_path(aircraft_root, targets[0]).read_bytes()
        result = _apply_pipeline(source, targets)
        actual = sha256_bytes(result)
        expected = baseline_files[relative]["resultSha256"] if baseline_files else None
        if expected is not None and actual != expected:
            raise PatchError(
                f"Generated result hash mismatch for {baseline['id']}: {relative}\n"
                f"  actual: {actual}\n"
                f"  expected: {expected}"
            )
        transformed[relative] = result
    return transformed


def _remove_targets(aircraft_root: Path, manifest: dict[str, Any]) -> dict[str, bytes]:
    transformed: dict[str, bytes] = {}
    for relative, targets in _targets_by_path(manifest).items():
        source = _target_path(aircraft_root, targets[0]).read_bytes()
        transformed[relative] = _remove_pipeline(source, targets)
    return transformed


def _write_json_atomic(path: Path, value: dict[str, Any]) -> None:
    owned_mkdir(path.parent, parents=True, exist_ok=True)
    payload = (json.dumps(value, indent=2, sort_keys=True) + "\n").encode("utf-8")
    temporary = path.with_name(path.name + ".tmp")
    owned_write(temporary, payload)
    owned_replace(temporary, path)


def _verify_state(aircraft_root: Path, state: dict[str, Any], manifest: dict[str, Any]) -> None:
    if state.get("packageId") != manifest["packageId"]:
        raise PatchError("Installed state belongs to a different package")
    state_paths = [item["relativePath"] for item in state.get("files", [])]
    if len(set(state_paths)) != len(state_paths) or set(state_paths) != set(_targets_by_path(manifest)):
        raise PatchError("Installed state target set does not match the product manifest")
    for item in state.get("files", []):
        path = aircraft_root / _safe_relative_path(item["relativePath"])
        if not path.is_file():
            raise PatchError(f"Installed file is missing: {item['relativePath']}")
        current = path.read_bytes()
        targets = _targets_by_path(manifest).get(item["relativePath"], [])
        if not targets:
            raise PatchError(f"Installed file is not a package target: {item['relativePath']}")
        verified = _apply_pipeline(current, targets)
        if verified != current:
            raise PatchError(
                f"Installed CPDLC blocks are missing from: {item['relativePath']}"
            )


@native_operation
def command_check(aircraft_root: Path, manifest: dict[str, Any]) -> int:
    state = _load_state(aircraft_root)
    if state is not None:
        _validate_payloads(manifest)
        _validate_state_identity(state, manifest)
        if state.get("packageVersion") == manifest["packageVersion"]:
            _verify_state(aircraft_root, state, manifest)
            print(f"Installed and verified: {state['packageId']} {state['packageVersion']}")
        else:
            _transform_targets(aircraft_root, manifest, None)
            print(
                f"Ready to update {state['packageId']} {state.get('packageVersion', '<unknown>')} "
                f"to {manifest['packageVersion']}"
            )
        return 0
    _validate_payloads(manifest)
    baseline = _detect_baseline(aircraft_root, manifest)
    _transform_targets(aircraft_root, manifest, baseline)
    print(f"Ready to install {manifest['packageId']} {manifest['packageVersion']}")
    if baseline is not None:
        print(
            f"Detected baseline: {baseline['id']} "
            f"({baseline['aircraftFamily']} {baseline['release']})"
        )
    else:
        print("No exact baseline fingerprint; all owned patch anchors validated structurally.")
    print(f"Validated {len(manifest['targets'])} source files; no files were changed.")
    return 0


@native_operation
def command_install(aircraft_root: Path, manifest: dict[str, Any]) -> int:
    state = _load_state(aircraft_root)
    if state is not None:
        _validate_payloads(manifest)
        _validate_state_identity(state, manifest)
        if state.get("packageVersion") == manifest["packageVersion"]:
            _verify_state(aircraft_root, state, manifest)
            print(f"Already installed and verified: {state['packageId']} {state['packageVersion']}")
            return 0
        return _update_installation(aircraft_root, state, manifest)

    _validate_payloads(manifest)
    baseline = _detect_baseline(aircraft_root, manifest)
    transformed = _transform_targets(aircraft_root, manifest, baseline)
    timestamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    state_root = aircraft_root / STATE_DIRECTORY
    backup_root = state_root / "backups" / timestamp
    owned_mkdir(backup_root, parents=True, exist_ok=False)
    state_files: list[dict[str, Any]] = []

    for target in _unique_targets(manifest):
        relative = target["relativePath"]
        source = _target_path(aircraft_root, target)
        backup = backup_root / _safe_relative_path(relative)
        owned_mkdir(backup.parent, parents=True, exist_ok=True)
        owned_copy(source, backup)
        state_files.append(
            {
                "relativePath": relative,
                "originalSha256": sha256_path(source),
                "installedSha256": sha256_bytes(transformed[relative]),
            }
        )

    try:
        with tempfile.TemporaryDirectory(prefix="cpdlc-stage-", dir=state_root) as name:
            staging_root = Path(name)
            staged: dict[str, Path] = {}
            for target in _unique_targets(manifest):
                relative = target["relativePath"]
                destination = _target_path(aircraft_root, target)
                temporary = staging_root / _safe_relative_path(relative)
                owned_mkdir(temporary.parent, parents=True, exist_ok=True)
                owned_write(temporary, transformed[relative])
                os.chmod(temporary, stat.S_IMODE(destination.stat().st_mode))
                staged[relative] = temporary
            for target in _unique_targets(manifest):
                relative = target["relativePath"]
                owned_replace(staged[relative], _target_path(aircraft_root, target))

        state_document = {
            "schemaVersion": 1,
            "packageId": manifest["packageId"],
            "packageVersion": manifest["packageVersion"],
            "manifestSha256": sha256_path(MANIFEST_PATH),
            "baselineId": baseline["id"] if baseline is not None else None,
            "aircraftFamily": baseline["aircraftFamily"] if baseline is not None else None,
            "aircraftRelease": baseline["release"] if baseline is not None else None,
            "installedAtUtc": datetime.now(timezone.utc).isoformat(),
            "backupRelativePath": backup_root.relative_to(aircraft_root).as_posix(),
            "files": state_files,
        }
        _write_json_atomic(_state_path(aircraft_root), state_document)
    except Exception:
        for target in _unique_targets(manifest):
            relative = target["relativePath"]
            backup = backup_root / _safe_relative_path(relative)
            destination = _target_path(aircraft_root, target)
            if backup.exists():
                owned_copy(backup, destination)
        raise

    print(f"Installed {manifest['packageId']} {manifest['packageVersion']}.")
    print(f"Backup: {backup_root}")
    print("Restart X-Plane before testing the aircraft.")
    return 0


def _update_installation(
    aircraft_root: Path, state: dict[str, Any], manifest: dict[str, Any]
) -> int:
    transformed = _transform_targets(aircraft_root, manifest, None)
    state_paths = {item["relativePath"] for item in state.get("files", [])}
    target_paths = {target["relativePath"] for target in _unique_targets(manifest)}
    added_paths = target_paths - state_paths
    if not state_paths or not state_paths <= target_paths or not added_paths <= set(LEVELUP_ACFS):
        raise PatchError("Installed state target set does not match the update package")
    backup_root = aircraft_root / _safe_relative_path(state["backupRelativePath"])
    for relative in added_paths:
        if (backup_root / relative).exists():
            raise PatchError(f"New target backup is already occupied: {relative}")

    state_root = aircraft_root / STATE_DIRECTORY
    previous_version = state.get("packageVersion", "<unknown>")
    with tempfile.TemporaryDirectory(prefix="cpdlc-update-", dir=state_root) as name:
        staging_root = Path(name)
        staged: dict[str, Path] = {}
        rollback: dict[str, Path] = {}
        for relative in sorted(target_paths):
            destination = aircraft_root / _safe_relative_path(relative)
            temporary = staging_root / "updated" / _safe_relative_path(relative)
            owned_mkdir(temporary.parent, parents=True, exist_ok=True)
            owned_write(temporary, transformed[relative])
            os.chmod(temporary, stat.S_IMODE(destination.stat().st_mode))
            staged[relative] = temporary
            rollback_file = staging_root / "installed" / _safe_relative_path(relative)
            owned_mkdir(rollback_file.parent, parents=True, exist_ok=True)
            owned_copy(destination, rollback_file)
            rollback[relative] = rollback_file

        updated_state = json.loads(json.dumps(state))
        updated_state["packageVersion"] = manifest["packageVersion"]
        updated_state["manifestSha256"] = sha256_path(MANIFEST_PATH)
        updated_state["installedAtUtc"] = datetime.now(timezone.utc).isoformat()
        for item in updated_state["files"]:
            item["installedSha256"] = sha256_bytes(transformed[item["relativePath"]])
        for relative in sorted(added_paths):
            current = aircraft_root / relative
            backup = backup_root / relative
            owned_mkdir(backup.parent, parents=True, exist_ok=True)
            owned_copy(current, backup)
            updated_state["files"].append({
                "relativePath": relative,
                "originalSha256": sha256_path(current),
                "installedSha256": sha256_bytes(transformed[relative]),
            })

        try:
            for relative in sorted(target_paths):
                owned_replace(staged[relative], aircraft_root / _safe_relative_path(relative))
            _write_json_atomic(_state_path(aircraft_root), updated_state)
        except Exception:
            for relative in sorted(target_paths):
                if rollback[relative].exists():
                    owned_copy(rollback[relative], aircraft_root / _safe_relative_path(relative))
            raise

    _verify_state(aircraft_root, updated_state, manifest)
    print(
        f"Updated {manifest['packageId']} {previous_version} to {manifest['packageVersion']}."
    )
    print("Restart X-Plane before testing the aircraft.")
    return 0


@native_operation
def command_verify(aircraft_root: Path, manifest: dict[str, Any]) -> int:
    state = _load_state(aircraft_root)
    if state is None:
        raise PatchError("The CPDLC patch is not installed")
    _validate_payloads(manifest)
    _validate_state_identity(state, manifest)
    if state.get("packageVersion") != manifest["packageVersion"]:
        raise PatchError(
            f"Installed version is {state.get('packageVersion', '<unknown>')}; "
            f"run install to update to {manifest['packageVersion']}"
        )
    _verify_state(aircraft_root, state, manifest)
    print(f"Verified {state['packageId']} {state['packageVersion']} ({len(state['files'])} files).")
    return 0


@native_operation
def command_uninstall(aircraft_root: Path, manifest: dict[str, Any]) -> int:
    state = _load_state(aircraft_root)
    if state is None:
        raise PatchError("The CPDLC patch is not installed")
    _validate_payloads(manifest)
    _validate_state_identity(state, manifest)
    if state.get("packageVersion") == manifest["packageVersion"]:
        _verify_state(aircraft_root, state, manifest)
    installed_manifest = dict(manifest)
    state_paths = {item["relativePath"] for item in state["files"]}
    if not state_paths <= set(_targets_by_path(manifest)):
        raise PatchError("Installed state contains unknown targets")
    installed_manifest["targets"] = [target for target in manifest["targets"] if target["relativePath"] in state_paths]
    transformed = _remove_targets(aircraft_root, installed_manifest)

    state_root = aircraft_root / STATE_DIRECTORY
    with tempfile.TemporaryDirectory(prefix="cpdlc-restore-", dir=state_root) as name:
        staging_root = Path(name)
        staged: dict[str, Path] = {}
        rollback: dict[str, Path] = {}
        for item in state["files"]:
            relative = item["relativePath"]
            temporary = staging_root / _safe_relative_path(relative)
            owned_mkdir(temporary.parent, parents=True, exist_ok=True)
            temporary.write_bytes(transformed[relative])
            current = aircraft_root / _safe_relative_path(relative)
            os.chmod(temporary, stat.S_IMODE(current.stat().st_mode))
            staged[relative] = temporary
            rollback_file = staging_root / "installed" / _safe_relative_path(relative)
            owned_mkdir(rollback_file.parent, parents=True, exist_ok=True)
            owned_copy(current, rollback_file)
            rollback[relative] = rollback_file
        try:
            for item in state["files"]:
                relative = item["relativePath"]
                owned_replace(staged[relative], aircraft_root / _safe_relative_path(relative))
        except Exception:
            for item in state["files"]:
                relative = item["relativePath"]
                rollback_file = rollback[relative]
                if rollback_file.exists():
                    owned_copy(rollback_file, aircraft_root / _safe_relative_path(relative))
            raise

    owned_rmtree(state_root)
    print(f"Uninstalled {manifest['packageId']} and removed only its owned blocks.")
    return 0


def _parse_arguments() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("check", "install", "verify", "uninstall"))
    parser.add_argument("--aircraft-root", required=True, type=Path)
    return parser.parse_args()


def main() -> int:
    arguments = _parse_arguments()
    aircraft_root = arguments.aircraft_root.expanduser().resolve()
    if not aircraft_root.is_dir():
        raise PatchError(f"Aircraft root is not a directory: {aircraft_root}")
    manifest = _load_manifest(aircraft_root)
    actions = {
        "check": command_check,
        "install": command_install,
        "verify": command_verify,
        "uninstall": command_uninstall,
    }
    return actions[arguments.action](aircraft_root, manifest)


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (PatchError, OSError, ValueError, KeyError, json.JSONDecodeError) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        raise SystemExit(1)
