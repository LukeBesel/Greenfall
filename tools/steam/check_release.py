"""Offline commercial preflight. Never uploads files or changes a player profile."""
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def blockers(root=ROOT):
    config = (root / "project.godot").read_text(encoding="utf8")
    ids = []
    for key in ("app_id", "demo_app_id"):
        match = re.search(rf"^steam/{key}=(\d+)$", config, re.M)
        if not match or int(match[1]) in (0, 480):
            yield f"Assign a Steamworks {key} before distribution."
        elif match[1] in ids:
            yield "Full and demo Steam IDs must differ."
        else:
            ids.append(match[1])
    if not any("steam" in p.name.lower() for p in root.rglob("*.gdextension")):
        yield "GodotSteam extension missing. Check native libraries for each target."
    ledger = json.loads((root / "docs/steam/music_rights.json").read_text(encoding="utf8"))
    for path in sorted((root / "audio/songs").rglob("*")):
        if not path.is_file() or path.suffix.lower() not in {".mp3", ".ogg", ".wav"}:
            continue
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        record = ledger.get(digest, {})
        if record.get("status") != "cleared" or not record.get("evidence", "").strip():
            yield f"{path.name} — {record.get('status', 'unreviewed')} ({digest[:12]})"


if __name__ == "__main__":
    issues = list(blockers())
    for issue in issues:
        print("BLOCKED", issue)
    print(f"{len(issues)} outstanding checks. Native Steam and license review still required.")
    sys.exit(1 if issues else 0)
