#!/usr/bin/env python3
"""[F100] Does each change of PRs 140, 143 and 147 still fit the current branch?

codex/planet-one shares no history with the branches those PRs sit on, so they cannot be merged:
their changes have to be carried over as patches. This takes every hunk of each PR's diff
(merge-base of the PR's base and head -> head) and tries it on the working tree, read-only
(`git apply --check`): fits, is already there (fits in reverse), or does not fit.

    python3 tools/fable/f100/apply_matrix.py [--json] [--hunks]

Needs the PR commits in the local repository (git fetch origin <branch>). Changes nothing.
"""
import json, re, subprocess, sys, tempfile, os

PRS = {
    140: ("47cf4da4", "f9a6c07d721402ece0c16b1b9d17b4fc466634fb", "game/crash-fold"),
    143: ("faccc5bc", "602cfce8bb42fa33bb853d887ab47c278325246b", "game/story-port"),
    147: ("faccc5bc", "28bc0425764d21ed10bbd88dc8e5c21009075a8f", "game/perf-load"),
}


def git(*a, inp=None, ok=(0,)):
    p = subprocess.run(["git", *a], input=inp, capture_output=True)
    return p.returncode, p.stdout


def check(patch, reverse=False):
    with tempfile.NamedTemporaryFile(suffix=".diff", delete=False) as f:
        f.write(patch)
    code, _ = git("apply", "--check", *(["-R"] if reverse else []), f.name)
    os.unlink(f.name)
    return code == 0


def split_hunks(diff):
    """One file's diff -> (header, [hunk, ...]) as bytes."""
    lines = diff.split(b"\n")
    head, hunks, cur = [], [], None
    for ln in lines:
        if ln.startswith(b"@@"):
            cur = [ln]
            hunks.append(cur)
        elif cur is None:
            head.append(ln)
        else:
            cur.append(ln)
    return b"\n".join(head) + b"\n", [b"\n".join(h) + b"\n" for h in hunks]


def file_state(base, head, path):
    _, diff = git("diff", base, head, "--", path)
    if b"GIT binary patch" in diff or b"Binary files" in diff:
        _, a = git("rev-parse", head + ":" + path)
        _, b = git("hash-object", path) if os.path.exists(path) else (0, b"")
        return {"path": path, "state": "there" if a.strip() == b.strip() else "binary differs", "hunks": []}
    if check(diff):
        return {"path": path, "state": "fits", "hunks": []}
    if check(diff, True):
        return {"path": path, "state": "there", "hunks": []}
    if not os.path.exists(path):
        return {"path": path, "state": "file missing here", "hunks": []}
    head_, hunks = split_hunks(diff)
    res = []
    for h in hunks:
        res.append("fits" if check(head_ + h) else ("there" if check(head_ + h, True) else "no"))
    n = {k: res.count(k) for k in ("fits", "there", "no")}
    state = "there" if n["no"] == 0 and n["fits"] == 0 else ("hunks fit" if n["no"] == 0 else "conflict")
    return {"path": path, "state": state, "hunks": res}


def main():
    out = {}
    for pr, (base, head, branch) in PRS.items():
        if git("cat-file", "-e", head)[0] != 0:
            print("[f100] PR %d: commit %s not here (git fetch origin %s)" % (pr, head[:8], branch))
            return 2
        _, names = git("diff", "--name-only", base, head)
        out[pr] = [file_state(base, head, p) for p in names.decode().split("\n") if p]
    if "--json" in sys.argv:
        print(json.dumps(out))
        return 0
    for pr, rows in out.items():
        c = {}
        for r in rows:
            c[r["state"]] = c.get(r["state"], 0) + 1
        print("[f100] PR %d: %d files: %s" % (pr, len(rows), ", ".join("%d %s" % (v, k) for k, v in sorted(c.items()))))
        for r in rows:
            if r["state"] in ("conflict", "file missing here", "binary differs") or ("--hunks" in sys.argv and r["hunks"]):
                h = r["hunks"]
                detail = " (%d of %d hunks do not fit, %d already there)" % (h.count("no"), len(h), h.count("there")) if h else ""
                print("[f100]   %-18s %s%s" % (r["state"], r["path"], detail))
    return 0


if __name__ == "__main__":
    sys.exit(main())
