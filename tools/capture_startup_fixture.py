#!/usr/bin/env python3
"""Capture a disposable MTK-installed aircraft for local full-FMS startup tests.

Reads only the aircraft. Never store these OEM-containing fixtures in this repo.
This captures runtime inputs; it is not an installer/lifecycle test.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re

FMS = "plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua"
DOFILE = re.compile(rb'''\bdofile\s*\(\s*["']([^"'\r\n]+)["']\s*\)''')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--aircraft-root", required=True, type=Path)
    parser.add_argument("--product", required=True, choices=("zibo-737ng", "levelup-737ng"))
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    output, aircraft = args.output.resolve(), args.aircraft_root.resolve()
    if output.is_relative_to(Path(__file__).resolve().parents[1]):
        parser.error("The output must be outside the repository")
    if output.is_relative_to(aircraft):
        parser.error("The output must be outside the aircraft directory")
    source = (aircraft / FMS).read_bytes()
    resources_path = output / "resources.json"
    resources = json.loads(resources_path.read_text()) if resources_path.exists() else {}
    pending = [source]
    captured = {}
    while pending:
        for match in DOFILE.finditer(pending.pop()):
            key = match[1].decode("utf-8")
            if key in captured:
                continue
            path = ((aircraft / FMS).parent / key).resolve()
            if not path.is_relative_to(aircraft):
                raise ValueError("Module file leaves the aircraft: " + key)
            data = path.read_bytes()
            digest = hashlib.sha256(data).hexdigest()
            if key in resources and resources[key]["sha256"] != digest:
                raise ValueError("Conflicting group resource: " + key)
            captured[key] = (data, digest)
            pending.append(data)
    output.mkdir(parents=True, exist_ok=True)
    (output / "resources").mkdir(exist_ok=True)
    for key, (data, digest) in captured.items():
        target = output / "resources" / (digest + ".lua")
        target.write_bytes(data)
        resources[key] = {"path": str(target), "sha256": digest}
    (output / (args.product + ".lua")).write_bytes(source)
    (output / (args.product + ".json")).write_text(json.dumps({
        "hash": hashlib.sha256(source).hexdigest(), "aircraftRoot": str(aircraft),
        "kind": "local installed-source capture; not lifecycle evidence",
    }, indent=2) + "\n")
    resources_path.write_text(json.dumps(resources, indent=2) + "\n")
    print(args.product, len(captured), "module resources captured in", output)


if __name__ == "__main__":
    main()
