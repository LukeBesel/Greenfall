# Extract fenced diff blocks and State lines from every O report copy.
# usage: python3 -I extract.py <reports_dir> <out_dir>
import os, re, sys, json
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
rows = []
for br in sorted(os.listdir(src)):
    d = os.path.join(src, br, "docs/opus")
    if not os.path.isdir(d):
        continue
    for fn in sorted(os.listdir(d)):
        if not fn.endswith(".md"):
            continue
        txt = open(os.path.join(d, fn), encoding="utf-8", errors="replace").read()
        m = re.search(r"^[-*\s]*\**State\**:?\**\s*(.*)$", txt, re.M | re.I)
        state = m.group(1).strip()[:200] if m else ""
        blocks = re.findall(r"^```[ \t]*(\w*)[^\n]*\n(.*?)^```", txt, re.M | re.S)
        k = 0
        files = []
        for lang, body in blocks:
            if lang.lower() in ("diff", "patch") or re.search(r"^(diff --git|--- a/|\+\+\+ b/)", body, re.M):
                if not re.search(r"^@@", body, re.M):
                    continue
                k += 1
                name = "%s__%s__%02d.diff" % (br, fn[:-3], k)
                open(os.path.join(out, name), "w").write(body)
                tf = re.findall(r"^\+\+\+ b/(\S+)", body, re.M)
                files.append((name, tf))
        rows.append({"branch": br, "report": fn, "state": state, "diffs": files})
json.dump(rows, open(os.path.join(out, "index.json"), "w"), indent=1)
for r in rows:
    print(r["branch"], r["report"], len(r["diffs"]), "|", r["state"][:90])
