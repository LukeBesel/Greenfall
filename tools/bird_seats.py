#!/usr/bin/env python3
"""Writes data/bird_seats.json: where a bird sits on each mesh, so that no frame reads it from the graphics card.

Play any save with --bird-seats and give the logs to this tool; it adds what is new and keeps the rest:
  godot --headless --path . -- --orbit --no-intro --save-dir=NAME --autoplay --game-minutes=30 --bird-seats > run.log
  python3 tools/bird_seats.py run.log [more.log ...]
--fresh starts from an empty file. A mesh that changed gets a new key by itself; its old line does no harm.
"""
import json
import pathlib
import sys

OUT = pathlib.Path(__file__).resolve().parent.parent / "data" / "bird_seats.json"


def main() -> None:
    logs = [a for a in sys.argv[1:] if a != "--fresh"]
    seats = {"tops": {}, "boughs": {}}
    if OUT.exists() and "--fresh" not in sys.argv:
        seats = json.loads(OUT.read_text())
    before = sum(len(v) for v in seats.values())
    for log in logs:
        for line in open(log, errors="replace"):
            if line.startswith("[seat] ["):
                what, key, seat = json.loads(line[7:])
                seats[what][key] = [[round(x, 4) for x in b] if isinstance(b, list) else round(b, 4) for b in seat]
    rows = []
    for what in ("tops", "boughs"):
        body = ",\n".join("  %s: %s" % (json.dumps(k), json.dumps(seats[what][k], separators=(",", ":"))) for k in sorted(seats[what]))
        rows.append(' "%s": {\n%s\n }' % (what, body))
    OUT.write_text("{\n" + ",\n".join(rows) + "\n}\n")
    print("%d seats, %d new" % (sum(len(v) for v in seats.values()), sum(len(v) for v in seats.values()) - before))


if __name__ == "__main__":
    main()
