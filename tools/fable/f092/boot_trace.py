#!/usr/bin/env python3
"""[F092] Where the time before the first frame goes, from a trace of file opens.

    strace -f -tt -e trace=openat -o boot.strace godot --headless --path . --quit
    python3 tools/fable/f092/boot_trace.py boot.strace /abs/project/root

The engine compiles the autoloads' scripts and everything they name before the first frame, on
the main thread, and opens each script file as it reaches it. The time from one open on the main
thread to the next is given to the file opened first: for a script that is its own parse and
compile until it reaches the next file. The autoload whose turn it is (project.godot order) is
the top of the chain.
"""
import collections, re, sys
path, root = sys.argv[1], sys.argv[2].rstrip("/") + "/"
rx = re.compile(r'^(\d+)\s+(\d+):(\d+):(\d+\.\d+) openat\(AT_FDCWD, "([^"]+)"')
autoloads = []
for line in open(root + "project.godot"):
    m = re.match(r'^(\w+)="\*res://(.+)"', line)
    if m:
        autoloads.append((m.group(1), m.group(2)))
rows, main = [], None
for line in open(path):
    m = rx.match(line)
    if not m:
        continue
    pid = m.group(1)
    main = main or pid
    if pid != main:
        continue
    t = int(m.group(2)) * 3600 + int(m.group(3)) * 60 + float(m.group(4))
    rows.append((t, m.group(5)))
t0, t1 = rows[0][0], rows[-1][0]
first_gd = next(t for t, p in rows if p.endswith(".gd"))
self_t, opens = collections.Counter(), collections.Counter()
seg_t, seg_files = collections.Counter(), collections.defaultdict(set)
kind_t = collections.Counter()
seg = "(engine start)"
auto_first = {}
for i, (t, p) in enumerate(rows):
    rel = p[len(root):] if p.startswith(root) else p
    for name, ap in autoloads:
        if rel == ap and name not in auto_first:
            auto_first[name] = t - t0
            seg = name
    dt = (rows[i + 1][0] - t) if i + 1 < len(rows) else 0.0
    ext = rel.rsplit(".", 1)[-1] if "." in rel.rsplit("/", 1)[-1] else "(none)"
    if not p.startswith(root):
        ext = "(outside the project)"
    self_t[rel] += dt
    opens[rel] += 1
    seg_t[seg] += dt
    seg_files[seg].add(rel)
    kind_t[ext] += dt
gd = [r for r in opens if r.endswith(".gd")]
print("main thread: %.2f s from the first open to the last; first script opened at %.2f s" % (t1 - t0, first_gd - t0))
print("%d script files opened %d times (%.1f opens a file; most: %s)" % (
    len(gd), sum(opens[r] for r in gd), sum(opens[r] for r in gd) / max(1, len(gd)),
    ", ".join("%s x%d" % (r, opens[r]) for r in sorted(gd, key=lambda r: -opens[r])[:3])))
print("\ntime by the autoload whose turn it is (first open, then seconds until the next one starts):")
for name, _ in autoloads:
    if name in auto_first:
        print("  %-13s starts %6.2f s  takes %6.2f s  %4d files" % (name, auto_first[name], seg_t[name], len(seg_files[name])))
print("  %-13s               takes %6.2f s" % ("(before them)", seg_t["(engine start)"]))
print("\ntime by kind of file opened:")
for k, v in kind_t.most_common(8):
    print("  %-22s %6.2f s" % (k, v))
print("\nthe 25 files with the most time to the next open:")
for r, v in self_t.most_common(25):
    print("  %6.0f ms  x%-3d %s" % (v * 1000, opens[r], r))
by_dir = collections.Counter()
for r, v in self_t.items():
    if r.endswith(".gd"):
        by_dir[r.split("/")[0]] += v
print("\nscript time by top folder:")
for k, v in by_dir.most_common(12):
    print("  %-12s %6.2f s" % (k, v))
