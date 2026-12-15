#!/usr/bin/env python3
"""[Q05] Sums (every START..END window in the log) a `godot --debug --profiling` log between two marker lines: per function self and
total seconds over the sampled FRAME blocks, top N by self time.
  python3 tools/claude/q05_prof.py LOG [START_MARK] [END_MARK] [N] [SKIP_FIRST_FRAMES]"""
import re, sys
log = sys.argv[1]
start = sys.argv[2] if len(sys.argv) > 2 else "[bench] start"
end = sys.argv[3] if len(sys.argv) > 3 else "[bench] route played"
top = int(sys.argv[4]) if len(sys.argv) > 4 else 30
skip = int(sys.argv[5]) if len(sys.argv) > 5 else 0  # profiled frames to leave out at the start of each window
win_n = 0
on = False
frames = 0
ftotal = fscript = 0.0
selfs, totals, calls = {}, {}, {}
name = None
with open(log, errors="replace") as f:
    for line in f:
        if start in line:
            on = True
            win_n = 0
            continue
        if end in line and on:
            on = False  # several windows: every START..END pair counts
            continue
        if not on:
            continue
        m = re.match(r"FRAME: total: ([\d.]+) script: ([\d.]+)", line)
        if m:
            win_n += 1
            if win_n <= skip:
                name = None
                cur_skip = True
                continue
            cur_skip = False
            frames += 1
            ftotal += float(m.group(1)); fscript += float(m.group(2))
            continue
        if win_n <= skip:
            continue
        m = re.match(r"\d+:(res://\S+)", line)
        if m:
            name = m.group(1)
            continue
        m = re.match(r"\s*total: ([\d.]+)/\S+ %\s+self: ([\d.]+)/\S+ %\s+tcalls: (\d+)", line)
        if m and name:
            totals[name] = totals.get(name, 0.0) + float(m.group(1))
            selfs[name] = selfs.get(name, 0.0) + float(m.group(2))
            calls[name] = calls.get(name, 0) + int(m.group(3))
            name = None
print(f"{frames} profiled frames; mean frame {1000*ftotal/max(frames,1):.2f} ms, mean script {1000*fscript/max(frames,1):.2f} ms")
print(f"{'self ms/fr':>10} {'total ms/fr':>11} {'calls/fr':>9}  function")
for k in sorted(selfs, key=lambda k: -selfs[k])[:top]:
    print(f"{1000*selfs[k]/frames:10.3f} {1000*totals[k]/frames:11.3f} {calls[k]/frames:9.1f}  {k.replace('res://','')}")
