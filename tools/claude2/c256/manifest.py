#!/usr/bin/env python3
"""C256: cross-branch manifest of proposed fixes and their apply order.

Reads every opus/* and claude2/* branch fetched under a private ref namespace, pulls out
every diff (committed .diff/.patch files and fenced ```diff blocks in the reports), and
tests them against the pinned base using a temporary git index only (no working tree, no
checkout, nothing written to any branch).

  python3 -I tools/claude2/c256/manifest.py REPO REFNS OUTDIR
  e.g. REPO=/home/user/Greenfall REFNS=refs/c256 (filled by
       git fetch origin '+refs/heads/opus/*:refs/c256/opus/*' '+refs/heads/claude2/*:refs/c256/claude2/*')

Outputs OUTDIR/manifest.tsv, pairs.tsv, order.tsv, summary.txt, patches/<key>.diff
"""
import os, re, subprocess, sys, hashlib, itertools, collections

BASE = "6762a03497ed4ea6f291029ba11f03225b569f63"
# Codex decisions, docs/OPUS_REPLY.md on codex/opus-brief-6762a034 @ 0eff3916
ACCEPTED = {
    "O011": "accepted locally 67fb4122", "O012": "part 1 accepted locally 67fb4122; part 2 rejected",
    "O024": "accepted locally c3417122", "O063": "accepted locally 2a05eb75 (covers O069 meter credit)",
    "O093": "accepted locally e1ef76fb", "O007": "agreed, Codex integrates",
    "O031": "addressed locally 7ba535d0 (Codex's own change)", "O003": "local a4e19686 (Codex's own change)",
}

def git(repo, *a, env=None, inp=None, check=False):
    e = dict(os.environ); e.update(env or {})
    p = subprocess.run(["git", "-C", repo] + list(a), input=inp, capture_output=True, env=e)
    if check and p.returncode: raise RuntimeError(p.stderr.decode()[:400])
    return p.returncode, p.stdout, p.stderr

def files_of(text):
    fs = []
    for m in re.finditer(r"^\+\+\+ (?:b/)?(\S+)", text, re.M):
        f = m.group(1)
        if f != "/dev/null" and f not in fs: fs.append(f)
    for m in re.finditer(r"^--- (?:a/)?(\S+)", text, re.M):
        f = m.group(1)
        if f != "/dev/null" and f not in fs: fs.append(f)
    return fs

class Index:
    def __init__(s, repo, path):
        s.repo, s.env = repo, {"GIT_INDEX_FILE": path}
        s.reset()
    def reset(s, tree=BASE): git(s.repo, "read-tree", tree, env=s.env, check=True)
    def apply(s, text, check=False, reverse=False):
        a = ["apply", "--cached", "--whitespace=nowarn"]
        if check: a.append("--check")
        if reverse: a.append("-R")
        rc, _, err = git(s.repo, *a, "-", env=s.env, inp=text.encode())
        return rc == 0, err.decode(errors="replace").strip().splitlines()[:1]
    def tree(s): return git(s.repo, "write-tree", env=s.env, check=True)[1].decode().strip()

def main():
    repo, refns, out = sys.argv[1], sys.argv[2], sys.argv[3]
    os.makedirs(out + "/patches", exist_ok=True)
    refs = git(repo, "for-each-ref", "--format=%(refname) %(objectname)", refns, check=True)[1].decode().split("\n")
    cands = []
    for line in filter(None, refs):
        ref, sha = line.split()
        br = ref[len(refns) + 1:]
        m = re.match(r"(opus|claude2)/([OC]\d+)-", br)
        if not m: continue
        ident = m.group(2)
        names = git(repo, "diff", "--name-only", BASE, sha, check=True)[1].decode().split("\n")
        for n in filter(None, names):
            if n.endswith((".diff", ".patch")):
                t = git(repo, "show", f"{sha}:{n}", check=True)[1].decode(errors="replace")
                cands.append(dict(id=ident, br=br, sha=sha[:8], src=n, text=t))
            elif n.endswith(".md") and "/docs/" in "/" + n:
                t = git(repo, "show", f"{sha}:{n}", check=True)[1].decode(errors="replace")
                for k, b in enumerate(re.findall(r"^```(?:diff|patch)[^\n]*\n(.*?)^```", t, re.M | re.S)):
                    cands.append(dict(id=ident, br=br, sha=sha[:8], src=f"{n}#diff{k}", text=b))
    ix = Index(repo, out + "/tmp.index")
    seen_pid = {}
    for c in cands:
        c["key"] = c["id"] + "_" + hashlib.sha1((c["src"]).encode()).hexdigest()[:6]
        c["files"] = files_of(c["text"])
        c["hunks"] = len(re.findall(r"^@@ ", c["text"], re.M))
        if not c["files"] or not c["hunks"]:
            c["state"], c["why"] = "fragment", "no file header or hunk"
        else:
            ix.reset()
            ok, err = ix.apply(c["text"], check=True)
            if ok: c["state"], c["why"] = "applies", ""
            else:
                rc, _, e2 = git(repo, "apply", "--cached", "--check", "--recount", "--whitespace=nowarn", "-C1", "-",
                                env=ix.env, inp=c["text"].encode())
                c["state"] = "applies-fuzzy" if rc == 0 else "rejects"
                c["why"] = (err[0] if err else "")[:110]
        pid = git(repo, "patch-id", "--stable", inp=c["text"].encode())[1].decode().split()
        c["pid"] = pid[0][:10] if pid else "-"
        if c["state"] == "applies":
            ix.reset(); ix.apply(c["text"]); c["tree"] = ix.tree()
            c["dup"] = seen_pid.get(c["tree"], "")
            seen_pid.setdefault(c["tree"], c["key"])
            c["prod"] = [f for f in c["files"] if not f.startswith(("tests/", "tools/", "docs/"))]
        open(f"{out}/patches/{c['key']}.diff", "w").write(c["text"])
    with open(out + "/manifest.tsv", "w") as f:
        f.write("key\tid\tbranch\tsha\tsource\tstate\thunks\tfiles\tcodex\tduplicate_of\tnote\n")
        for c in cands:
            f.write("\t".join([c["key"], c["id"], c["br"], c["sha"], c["src"], c["state"], str(c["hunks"]),
                               ",".join(c["files"]), ACCEPTED.get(c["id"], ""), c.get("dup", ""), c["why"]]) + "\n")
    # unique applicable patches
    uniq = [c for c in cands if c["state"] == "applies" and not c["dup"]]
    byfile = collections.defaultdict(list)
    for c in uniq:
        for fn in c["files"]: byfile[fn].append(c["key"])
    K = {c["key"]: c for c in uniq}
    pairs = set()
    for fn, ks in byfile.items():
        for a, b in itertools.combinations(sorted(set(ks)), 2): pairs.add((a, b))
    res = collections.Counter(); rows = []
    for a, b in sorted(pairs):
        def seq(x, y):
            ix.reset(K[x]["tree"])
            ok, _ = ix.apply(K[y]["text"])
            return ix.tree() if ok else None
        ab, ba = seq(a, b), seq(b, a)
        # contained: applying b on a fails but b reverse-applies on a  => a already includes b
        def contains(x, y):
            ix.reset(K[x]["tree"]); ok, _ = ix.apply(K[y]["text"], check=True, reverse=True); return ok
        if ab and ba: kind = "commute" if ab == ba else "ORDER-SENSITIVE"
        elif contains(a, b): kind = "a-contains-b"
        elif contains(b, a): kind = "b-contains-a"
        elif ab: kind = "a-then-b-only"
        elif ba: kind = "b-then-a-only"
        else: kind = "conflict"
        res[kind] += 1
        shared = sorted(set(K[a]["files"]) & set(K[b]["files"]))
        rows.append((a, b, kind, ",".join(shared)))
    # exact prerequisites: a diff that rejects on base but applies on top of exactly one other diff
    for c in cands:
        if c["state"] != "rejects" or not c["files"]: continue
        for k in sorted({k for fn in c["files"] for k in byfile.get(fn, [])}):
            ix.reset(K[k]["tree"])
            ok, _ = ix.apply(c["text"], check=True)
            if ok:
                rows.append((k, c["key"], "b-requires-a", ",".join(sorted(set(K[k]["files"]) & set(c["files"])))))
                res["b-requires-a"] += 1
    with open(out + "/pairs.tsv", "w") as f:
        f.write("a\tb\trelation\tshared_files\n")
        for r in rows: f.write("\t".join(r) + "\n")
    # greedy cumulative order: Codex-accepted first, then by ID; later passes retry rejects
    def prio(c): return (0 if c["id"] in ACCEPTED else 1, int(c["id"][1:]), c["src"])
    todo = sorted(uniq, key=prio); ix.reset(); order = []; left = []
    for rnd in range(3):
        left = []
        for c in todo:
            ok, err = ix.apply(c["text"])
            if ok: order.append((c, rnd))
            else: left.append((c, err))
        todo = [c for c, _ in left]
    with open(out + "/order.tsv", "w") as f:
        f.write("step\tkey\tid\tsource\tfiles\n")
        for i, (c, rnd) in enumerate(order, 1):
            f.write(f"{i}\t{c['key']}\t{c['id']}\t{c['br']}@{c['sha']}:{c['src']}\t{','.join(c['files'])}\n")
        for c, err in left:
            f.write(f"SKIPPED\t{c['key']}\t{c['id']}\t{c['br']}@{c['sha']}:{c['src']}\t{(err or [''])[0][:100]}\n")
    st = collections.Counter(c["state"] for c in cands)
    with open(out + "/summary.txt", "w") as f:
        f.write(f"base {BASE}\nbranches {len([l for l in refs if l])}\ncandidates {len(cands)} {dict(st)}\n")
        f.write(f"unique applicable {len(uniq)} (duplicates {sum(1 for c in cands if c.get('dup'))})\n")
        f.write(f"pairs sharing a file {len(pairs)} {dict(res)}\n")
        f.write(f"cumulative order: applied {len(order)}, skipped {len(left)}, final tree {ix.tree()}\n")
    print(open(out + "/summary.txt").read())
    os.remove(out + "/tmp.index")

main()
