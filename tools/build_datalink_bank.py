#!/usr/bin/env python3
"""Rebuild the one-event LevelUp bank in temporary storage and verify its bytes.

FMOD Studio 2.02.35 is required. Never install the generated Master bank: the
event references LevelUp's existing FMS bus and only CPDLC_Datalink.bank ships.
"""
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main():
    studio = Path("/Applications/FMOD Studio.app/Contents/MacOS/fmodstudio")
    with tempfile.TemporaryDirectory(prefix="cpdlc-fmod-build-") as name:
        project = Path(name) / "project"
        shutil.copytree(ROOT / "src/datalink_sound", project)
        result = subprocess.run([str(studio), "-build", "-banks", "CPDLC_Datalink",
                                 str(project / "CPDLC.fspro")], capture_output=True, text=True)
        bank = project / "Build/Desktop/CPDLC_Datalink.bank"
        if result.returncode or not bank.is_file():
            raise RuntimeError(result.stdout + result.stderr)
        data = bank.read_bytes()
        expected = (ROOT / "patches/CPDLC_Datalink.bank").read_bytes()
        if data != expected:
            raise RuntimeError("Rebuilt bank differs from the declared payload")
        print("Verified source rebuild:", len(data), hashlib.sha256(data).hexdigest())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
