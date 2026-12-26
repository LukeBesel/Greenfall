"""Verify the saved artwork or recover one source group in a new directory.

Run this file from the archive branch. It only reads Git objects. To recover
just the detailed source meshes use --group team-art --prefix docs/bakeoff/codex/checkpoint/.
"""
import argparse
import csv
import hashlib
import io
from pathlib import Path, PurePosixPath
import subprocess

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
ARCHIVE = HERE.relative_to(ROOT).as_posix()


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args])


def safe(path):
    value = PurePosixPath(path)
    if value.is_absolute() or ".." in value.parts or "\\" in path or ":" in path or not value.parts:
        raise ValueError(path)
    return value


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--group", help="One source group as named in SOURCES.tsv")
    parser.add_argument("--prefix", default="", help="Filter original paths by prefix")
    parser.add_argument("--out", type=Path, help="Write originals to a new directory outside this checkout")
    args = parser.parse_args()
    if args.out and not args.group:
        parser.error("Choose a group for extraction. Two groups can have different versions of the same file.")
    head = git("rev-parse", "HEAD").strip().decode("ascii")
    listing = git("ls-tree", "-rlz", head)
    entries = {}
    executable = set()
    for record in listing.split(b"\0"):
        if record:
            fields, path = record.split(b"\t", 1)
            mode, kind, oid, size = fields.split()
            if kind == b"blob" and mode in (b"100644", b"100755"):
                name = path.decode("utf-8")
                entries[name] = (oid.decode("ascii"), int(size))
                if mode == b"100755":
                    executable.add(name)
    raw = git("show", f"{head}:{ARCHIVE}/SOURCES.tsv").decode("utf-8")
    chosen = []
    for item in csv.DictReader(io.StringIO(raw), delimiter="\t"):
        if args.group and args.group != item["source"]:
            continue
        if not item["original_path"].startswith(args.prefix):
            continue
        key = item["backed_up_path"]
        safe(key)
        path = safe(item["original_path"])
        data = (item["git_blob"], int(item["bytes"]))
        if entries.get(key) != data:
            raise ValueError(f"Missing or changed file {key}")
        chosen.append((path, data, key in executable))
    if not chosen:
        parser.error("No entries for that group and prefix")
    print(f"{len(chosen)} Git paths and sizes match at {head[:12]}")
    if not args.out:
        return
    out = args.out.resolve()
    if out == ROOT or ROOT in out.parents or out.exists():
        parser.error("Choose an unused path outside the checkout")
    if len({str(p).casefold() for p, _, _ in chosen}) != len(chosen):
        parser.error("The selection contains colliding output names")
    out.mkdir(parents=True, exist_ok=False)
    for path, (oid, size), runnable in chosen:
        content = git("cat-file", "blob", oid)
        actual = hashlib.sha1(f"blob {len(content)}\0".encode("ascii") + content).hexdigest()
        if len(content) != size or actual != oid:
            raise ValueError(f"Git object mismatch at {path}")
        dest = out.joinpath(*path.parts)
        dest.parent.mkdir(parents=True, exist_ok=True)
        with dest.open("xb") as stream:
            stream.write(content)
        if runnable:
            dest.chmod(dest.stat().st_mode | 0o100)
    print(f"Recovered and checked {len(chosen)} files")


if __name__ == "__main__":
    main()
