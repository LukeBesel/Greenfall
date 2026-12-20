# X008: apply a (possibly hand-written, count-less) unified diff by search and replace.
# Each hunk's old block (' ' and '-' lines) must occur in the target file; the occurrence nearest
# to the hunk's stated old line number is replaced by the new block (' ' and '+' lines).
# Blank lines inside a hunk are read as blank context (markdown copies drop the leading space).
# usage: python3 -I sr_apply.py <repo_root> <diff> [--check]
# exit 0 = every hunk applied (or would apply), 1 = some hunk not found (nothing written).
import os, re, sys

root, diff = sys.argv[1], sys.argv[2]
check = "--check" in sys.argv[3:]
# --loose: a context line may differ from the file (another fix changed it); every '-' line and at
# least half of the context must still match. The file's own context is kept.
loose = "--loose" in sys.argv[3:]
lines = open(diff, encoding="utf-8").read().split("\n")
files = []  # (path, [ (old_start, old_lines, new_lines) ])
cur = None
hunk = None
i = 0
while i < len(lines):
    ln = lines[i]
    if ln.startswith("--- "):
        if i + 1 < len(lines) and lines[i + 1].startswith("+++ "):
            p = lines[i + 1][4:].strip().split("\t")[0]
            if p.startswith("b/"):
                p = p[2:]
            cur = (p, [])
            files.append(cur)
            hunk = None
            i += 2
            continue
    if ln.startswith("diff --git ") and not (i + 1 < len(lines) and (lines[i + 1].startswith("--- ") or lines[i + 1].startswith("index "))):
        p = ln.split()[-1]
        cur = (p[2:] if p.startswith("b/") else p, [])
        files.append(cur)
        hunk = None
        i += 1
        continue
    if ln.startswith("@@"):
        m = re.match(r"@@ -(\d+)", ln)
        hunk = [int(m.group(1)) if m else 0, [], [], []]
        cur[1].append(hunk)
        i += 1
        continue
    if hunk is not None and not ln.startswith("diff --git") and not ln.startswith("index "):
        if ln.startswith("\\"):
            pass
        elif ln.startswith("+"):
            hunk[2].append(ln[1:]); hunk[3].append("+")
        elif ln.startswith("-"):
            hunk[1].append(ln[1:]); hunk[3].append("-")
        elif ln.startswith(" "):
            hunk[1].append(ln[1:]); hunk[2].append(ln[1:]); hunk[3].append(" ")
        elif ln == "":
            hunk[1].append(""); hunk[2].append(""); hunk[3].append(" ")
    i += 1

ok = True
out = {}
for path, hunks in files:
    fp = os.path.join(root, path)
    if os.path.exists(fp):
        src = open(fp, encoding="utf-8").read().split("\n")
    else:
        src = []
    shift = 0
    for start, old, new, tags in hunks:
        # trim trailing blank context that markdown may have added
        while old and new and old[-1] == "" and new[-1] == "":
            old.pop(); new.pop(); tags.pop()
        if not old:
            if not src:
                src = new[:]
                continue
            print("FAIL %s: pure insertion hunk at %d without context" % (path, start)); ok = False; continue
        n = len(old)
        cands = [k for k in range(len(src) - n + 1) if src[k:k + n] == old]
        if not cands:
            # tolerate trailing whitespace differences
            norm = [s.rstrip() for s in old]
            cands = [k for k in range(len(src) - n + 1) if [s.rstrip() for s in src[k:k + n]] == norm]
        prefix = False
        if not cands:
            # context lines abbreviated in a report (a long comment cut short): prefix match
            octx = [t for t in tags if t != "+"]
            def pm(k):
                for j in range(n):
                    a, b = src[k + j].rstrip(), old[j].rstrip()
                    if a == b:
                        continue
                    if octx[j] == " " and len(b) >= 12 and a.startswith(b):
                        continue
                    return False
                return True
            cands = [k for k in range(len(src) - n + 1) if pm(k)]
            if not cands and loose:
                octx2 = [t for t in tags if t != "+"]
                nctx = max(1, octx2.count(" "))
                def lm(k):
                    miss = 0
                    for j in range(n):
                        if src[k + j].rstrip() == old[j].rstrip():
                            continue
                        if octx2[j] == "-":
                            return False
                        miss += 1
                    return miss * 2 <= nctx
                cands = [k for k in range(len(src) - n + 1) if lm(k)]
            prefix = bool(cands)
        if not cands:
            print("FAIL %s: hunk @@ -%d not found (%s)" % (path, start, (old[0] if old else "")[:70])); ok = False; continue
        want = start - 1 + shift
        k = min(cands, key=lambda c: abs(c - want))
        if prefix:
            real = src[k:k + n]
            nb = []
            oi = 0
            nb = []
            oi = 0
            ni = 0
            for t in tags:
                if t == " ":
                    nb.append(real[oi]); oi += 1; ni += 1
                elif t == "-":
                    oi += 1
                else:
                    nb.append(new[ni]); ni += 1
            new = nb
            print("NOTE %s: hunk @@ -%d matched with abbreviated context" % (path, start))
        src[k:k + n] = new
        shift += len(new) - n
    out[fp] = src
if not ok:
    sys.exit(1)
if not check:
    for fp, src in out.items():
        os.makedirs(os.path.dirname(fp), exist_ok=True)
        open(fp, "w", encoding="utf-8").write("\n".join(src))
print("OK")
