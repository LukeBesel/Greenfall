#!/usr/bin/env python3
"""F100: does a pull request still fit this checkout, file by file and hunk by hunk?

    python3 tools/fable/f100/pr_probe.py 140 143 147            (fetches each diff with gh)
    python3 tools/fable/f100/pr_probe.py --diff pr143.diff      (a diff already on disk)
    add --json for machine output, --repo OWNER/NAME for another repository

Nothing is merged, applied or written: every check is `git apply --check` against the working
tree. A shallow clone is enough, because the diff comes from GitHub and not from `git diff`.

Per file:  clean            the whole file's change applies as it is
           already here     the change reverse-applies: this branch already has it
           conflict n/m     n of its m hunks no longer apply (listed with their line numbers)
           missing          the file it changes is not in this checkout
           skipped          translations and binary files (not compared)
Then the cross-file check: ids a clean data file adds that a conflicting file also adds lines
for. Taking the clean files alone would leave those ids half defined.
"""
import json
import re
import subprocess
import sys

SKIP = (".otf", ".ttf", ".png", ".jpg", ".import", ".uid", ".po", ".pot", ".mo")
ID = re.compile(r'"id"\s*:\s*"([A-Za-z0-9_.]+)"')
FLAG = re.compile(r'flags(?:\.get\(|\.has\(|\.erase\(|\[)\s*"([A-Za-z0-9_.]+)"|(?:set_flag|has_flag)\(\s*"([A-Za-z0-9_.]+)"')


def run(args, data=None):
    return subprocess.run(args, input=data, capture_output=True)


def applies(text, reverse=False):
    args = ["git", "apply", "--check"] + (["-R"] if reverse else []) + ["-"]
    return run(args, text.encode("utf-8", "replace")).returncode == 0


def split_files(diff):
    for part in re.split(r"(?m)^(?=diff --git )", diff):
        m = re.match(r"diff --git a/(\S+) b/(\S+)", part)
        if m:
            yield m.group(2), part


def split_hunks(part):
    pieces = re.split(r"(?m)^(?=@@ )", part)
    return pieces[0], pieces[1:]


def here(word):
    r = run(["git", "grep", "-l", "-F", '"%s"' % word, "--", "*.gd", "data"])
    return r.stdout.decode().split()


def probe(diff):
    files, added_ids, flags_plus, flags_minus = [], {}, {}, {}
    for name, part in split_files(diff):
        plus = [l[1:] for l in part.splitlines() if l.startswith("+") and not l.startswith("+++")]
        minus = [l[1:] for l in part.splitlines() if l.startswith("-") and not l.startswith("---")]
        if name.endswith(".gd"):
            for line in plus:
                for a, b in FLAG.findall(line):
                    flags_plus.setdefault(a or b, set()).add(name)
            for line in minus:
                for a, b in FLAG.findall(line):
                    flags_minus.setdefault(a or b, set()).add(name)
        row = {"file": name, "hunks": 0, "failed": []}
        if name.endswith(SKIP) or name.startswith("locale/") or "GIT binary patch" in part:
            row["state"] = "skipped"
        elif applies(part):
            row["state"] = "clean"
        elif applies(part, reverse=True):
            row["state"] = "already here"
        elif "new file mode" not in part and run(["git", "cat-file", "-e", "HEAD:" + name]).returncode != 0:
            row["state"] = "missing"
        else:
            head, hunks = split_hunks(part)
            row["state"] = "conflict"
            row["hunks"] = len(hunks)
            for h in hunks:
                if not applies(head + h):
                    row["failed"].append(h.split("\n", 1)[0])
        if name.startswith("data/") and name.endswith(".json"):
            mine = set(i for l in plus for i in ID.findall(l)) - set(i for l in minus for i in ID.findall(l))
            if mine:
                added_ids[name] = mine
        row["plus"] = plus
        files.append(row)
    # Ids a clean data file brings that a conflicting file also writes about.
    split = []
    for name, ids in sorted(added_ids.items()):
        if next(r for r in files if r["file"] == name)["state"] != "clean":
            continue
        for other in files:
            if other["state"] != "conflict":
                continue
            text = "\n".join(other["plus"])
            hit = sorted(i for i in ids if re.search(r'"%s"' % re.escape(i), text))
            if hit:
                split.append({"clean": name, "conflicting": other["file"], "ids": hit})
    flags = []
    for f in sorted(set(flags_plus) | set(flags_minus)):
        if (f in flags_plus) == (f in flags_minus):
            continue
        flags.append({"flag": f, "change": "added" if f in flags_plus else "removed",
                      "in": sorted(flags_plus.get(f, flags_minus.get(f))), "here": len(here(f))})
    for r in files:
        del r["plus"]
    return {"files": files, "split_ids": split, "flags": flags}


def fetch(repo, number):
    r = run(["gh", "api", "repos/%s/pulls/%s" % (repo, number), "-H", "Accept: application/vnd.github.diff"])
    if r.returncode != 0:
        sys.exit("could not fetch PR %s: %s" % (number, r.stderr.decode()[:200]))
    return r.stdout.decode("utf-8", "replace")


def main():
    args = sys.argv[1:]
    as_json = "--json" in args
    repo = "LukeBesel/Greenfall"
    jobs = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--repo":
            repo = args[i + 1]; i += 1
        elif a == "--diff":
            jobs.append((args[i + 1], open(args[i + 1], errors="replace").read())); i += 1
        elif a.isdigit():
            jobs.append(("PR " + a, None, a))
        i += 1
    if not jobs:
        sys.exit(__doc__)
    out = {}
    for job in jobs:
        diff = job[1] if job[1] is not None else fetch(repo, job[2])
        out[job[0]] = probe(diff)
    if as_json:
        print(json.dumps(out, indent=1))
        return
    for label, res in out.items():
        count = {}
        for r in res["files"]:
            count[r["state"]] = count.get(r["state"], 0) + 1
        print("%s: %d files: %s" % (label, len(res["files"]), ", ".join("%d %s" % (v, k) for k, v in sorted(count.items()))))
        for r in res["files"]:
            if r["state"] == "conflict":
                print("  conflict %d/%d  %s" % (len(r["failed"]), r["hunks"], r["file"]))
                for h in r["failed"]:
                    print("      %s" % h[:90])
            elif r["state"] in ("already here", "missing"):
                print("  %-13s %s" % (r["state"], r["file"]))
        for s in res["split_ids"]:
            print("  split: %s (clean) adds %d ids that %s (conflict) also needs: %s" % (s["clean"], len(s["ids"]), s["conflicting"], ", ".join(s["ids"])))
        for f in res["flags"]:
            print("  flag %s: %s in %s; files here that name it: %d" % (f["change"], f["flag"], ", ".join(f["in"]), f["here"]))


if __name__ == "__main__":
    main()
