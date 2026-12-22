#!/usr/bin/env python3
"""What an exported Godot pack holds, by folder and by its largest files.

usage: tools/pack_report.py GAME.pck|EXPORT.zip [--top 40] [--list OUT.tsv]

Imported files (.godot/imported/*, .godot/exported/*) are counted under the source file their
.import / .remap entry names, so a texture's size shows next to the picture it came from.
"""

import argparse
import collections
import io
import re
import struct
import sys
import zipfile


def read_index(f):
    """[(path, offset, size)] from a PCK of format 2 or 3."""
    if f.read(4) != b"GDPC":
        sys.exit("not a .pck file")
    version, _major, _minor, _patch, _flags = struct.unpack("<5I", f.read(20))
    file_base = struct.unpack("<Q", f.read(8))[0]
    if version >= 3:
        dir_offset = struct.unpack("<Q", f.read(8))[0]
        f.seek(dir_offset)
    else:
        f.read(64)
    out = []
    for _ in range(struct.unpack("<I", f.read(4))[0]):
        length = struct.unpack("<I", f.read(4))[0]
        path = f.read(length).rstrip(b"\0").decode("utf-8")
        offset, size = struct.unpack("<QQ", f.read(16))
        f.read(20)  # md5, flags
        out.append((path.removeprefix("res://"), file_base + offset, size))
    return out


def open_pack(path):
    if not path.endswith(".zip"):
        return open(path, "rb")
    z = zipfile.ZipFile(path)
    name = next(n for n in z.namelist() if n.endswith(".pck"))
    return io.BytesIO(z.read(name))


def sources(f, entries):
    """imported file -> the project file it was made from."""
    owner = {}
    for path, offset, size in entries:
        if not path.endswith((".import", ".remap")):
            continue
        f.seek(offset)
        text = f.read(size).decode("utf-8", "replace")
        source = path.rsplit(".", 1)[0]
        for target in re.findall(r'res://(\.godot/(?:imported|exported)/[^"\]]+)', text):
            owner.setdefault(target, source)
    return owner


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("pack")
    ap.add_argument("--top", type=int, default=40)
    ap.add_argument("--list", help="write every source file and its packed bytes")
    args = ap.parse_args()
    with open_pack(args.pack) as f:
        entries = read_index(f)
        owner = sources(f, entries)
    files = collections.Counter()
    for path, _offset, size in entries:
        if path.endswith((".import", ".remap")):
            path = path.rsplit(".", 1)[0]
        files[owner.get(path, path)] += size
    folders = collections.Counter()
    counts = collections.Counter()
    for path, size in files.items():
        parts = path.split("/")
        key = "/".join(parts[: min(2, len(parts) - 1)]) or "(root)"
        folders[key] += size
        counts[key] += 1
    total = sum(files.values())
    print(f"{args.pack}: {len(entries)} entries, {total / 1e6:.1f} MB")
    print("\nby folder (MB, files)")
    for key, size in folders.most_common():
        if size >= 200_000:
            print(f"{size / 1e6:9.1f} {counts[key]:6d}  {key}")
    print(f"\n{args.top} largest (MB)")
    for path, size in files.most_common(args.top):
        print(f"{size / 1e6:9.1f}  {path}")
    if args.list:
        with open(args.list, "w") as out:
            for path, size in files.most_common():
                out.write(f"{size}\t{path}\n")


if __name__ == "__main__":
    main()
