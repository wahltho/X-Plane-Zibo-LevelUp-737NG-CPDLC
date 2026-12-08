"""LevelUp FMOD bindings for the verified Zibo DingDong sample.

Keep the native Master Bank, native FMC event and every unrelated attachment.
The additional bank contains one event and references LevelUp's existing FMS bus.
"""
from pathlib import Path
from copy import deepcopy
from patchlib import apply_operation, sha256_bytes

BANK_PATH = "fmod/CPDLC_Datalink.bank"
BANK_PAYLOAD = "patches/CPDLC_Datalink.bank"
SND_PATHS = tuple(f"fmod/737_{v}NG.snd" for v in ("60", "70", "80", "90", "9E"))
GUIDS_PATH = "fmod/GUIDS.txt"
SOUND_PATHS = (*SND_PATHS, GUIDS_PATH, BANK_PATH)
EVENT_GUID = "{1ef21f6e-2193-421e-b281-29a47814c235}"
BANK_GUID = "{2d705ea6-33c6-4d0c-bd20-19c26002041e}"
EVENT_NAME = "/cpdlc_datalink_chime"


def bindings(root: Path):
    snd = {"format": "exact-text-replacements-v1", "replacements": [{
        "name": "CPDLC dedicated datalink chime bank and attachment",
        "oldLines": ["REQUIRES_BANK Cabin.bank", "", "# Spaces "],
        "newLines": ["REQUIRES_BANK Cabin.bank", "REQUIRES_BANK CPDLC_Datalink.bank", "",
                     "BEGIN_SOUND_ATTACHMENT", "\tEVENT_NAME " + EVENT_NAME,
                     "\tVEH_XYZ -0.250 1.592 -14.849",
                     "\tEVENT_START_COND laminar/B738/fmod/ding_dong == 1",
                     "\tEVENT_START_COND laminar/B738/fmc_beep_sound != 0",
                     "END_SOUND_ATTACHMENT", "", "# Spaces "],
    }]}
    # A stable native bank entry anchors the two additional GUIDs. No native
    # event or bus is renamed; the GUID file remains ordinary FMOD export text.
    anchor = "{7f158b59-1bb6-4e24-a9ca-f53ba85216e5} bank:/Cabin"
    following = "{288cd365-fedd-4e1b-a1e0-43e39a9f4fbb} bank:/LEAP"
    guids = {"format": "exact-text-replacements-v1", "replacements": [{
        "name": "CPDLC dedicated datalink bank and event GUIDs",
        "oldLines": [anchor, following],
        "newLines": [anchor, BANK_GUID + " bank:/CPDLC_Datalink",
                     EVENT_GUID + " event:" + EVENT_NAME, following],
    }]}
    result = []
    for relative in SND_PATHS:
        text = (root / relative).read_text()
        attachments = [part.split("END_SOUND_ATTACHMENT", 1)[0]
                       for part in text.split("BEGIN_SOUND_ATTACHMENT")[1:]]
        native = [part for part in attachments
                  if "EVENT_NAME /b737ng/equipment/alerts/fms_ding\n" in part]
        if len(native) != 1:
            raise RuntimeError("Native FMC attachment is missing or ambiguous: " + relative)
        position = [line for line in native[0].splitlines() if line.strip().startswith("VEH_XYZ ")]
        if len(position) != 1:
            raise RuntimeError("Native FMC position is missing or ambiguous: " + relative)
        spec = deepcopy(snd)
        spec["replacements"][0]["newLines"][5] = "\t" + position[0].strip()
        apply_operation((root / relative).read_bytes(), spec["format"], spec)
        result.append(("patches/LevelUp.datalink-" + Path(relative).stem + ".json", spec, (relative,)))
    apply_operation((root / GUIDS_PATH).read_bytes(), guids["format"], guids)
    return result + [("patches/LevelUp.datalink-guids.json", guids, (GUIDS_PATH,))]



def make_targets(repository, root, write_json):
    payloads, targets, files = [], [], []
    for path, spec, relatives in bindings(root):
        write_json(repository / path, spec)
        data = (repository / path).read_bytes()
        payloads.append(dict(path=path, size=len(data), sha256=sha256_bytes(data)))
        for relative in relatives:
            source = (root / relative).read_bytes()
            result = apply_operation(source, spec["format"], spec)
            targets.append(dict(operation=spec["format"], payload=path,
                                relativePath=relative, sourceSha256=[]))
            files.append(dict(relativePath=relative, sourceSha256=sha256_bytes(source),
                              resultSha256=sha256_bytes(result)))
    data = (repository / BANK_PAYLOAD).read_bytes()
    digest = sha256_bytes(data)
    payloads.append(dict(path=BANK_PAYLOAD, size=len(data), sha256=digest))
    targets.append(dict(operation="copy-file-v1", payload=BANK_PAYLOAD,
                        relativePath=BANK_PATH, sourceSha256=[], resultSha256=digest))
    files.append(dict(relativePath=BANK_PATH, sourceSha256=None, resultSha256=digest))
    return payloads, targets, files
