#!/usr/bin/env python3
"""[frame-cpu] Sums Godot's own script profiler over a run, per function.

Godot prints one frame of its script profiler every second when run with the local debugger:
    godot --headless -d --profiling --max-fps 60 --path . -- --fresh --orbit --no-intro --quit-after=90 < /dev/null > LOG
(`< /dev/null`: a script error would otherwise wait at the debug> prompt). Then:
    python3 tools/gd_profile.py LOG [--skip=S] [--top=N] [--match=TEXT]
prints the average ms per sampled frame of each function (self and total time, calls), skipping
the first S sampled frames (loading). The profiler times every call, so small functions read high;
use it to find where a script's time goes, and tools/cpu_census.gd (--cpu-census) for the frame.
"""
import re
import sys


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[1:] if a.startswith("--"))
    skip = int(opts.get("skip", "45"))
    top = int(opts.get("top", "40"))
    match = opts.get("match", "")
    frames = []
    cur = None
    sig = None
    head = re.compile(r"^FRAME: total: ([0-9.e-]+) script: ([0-9.e-]+)")
    fn = re.compile(r"^\d+:(.*)$")
    st = re.compile(r"^\s+total: ([0-9.e-]+)/\S+ %\s+self: ([0-9.e-]+)/\S+ % tcalls: (\d+)")
    with open(args[0], errors="replace") as f:
        for line in f:
            m = head.match(line)
            if m:
                cur = {"total": float(m.group(1)), "script": float(m.group(2)), "fn": {}}
                frames.append(cur)
                continue
            if cur is None:
                continue
            m = fn.match(line)
            if m:
                sig = m.group(1)
                continue
            m = st.match(line)
            if m and sig is not None:
                cur["fn"][sig] = (float(m.group(1)), float(m.group(2)), int(m.group(3)))
                sig = None
    frames = frames[skip:]
    n = len(frames)
    if n == 0:
        print("no profiler frames (run with -d --profiling)")
        return
    agg = {}
    for fr in frames:
        for s, (t, sf, c) in fr["fn"].items():
            a = agg.setdefault(s, [0.0, 0.0, 0])
            a[0] += t
            a[1] += sf
            a[2] += c
    tot = sum(fr["total"] for fr in frames) / n * 1000.0
    scr = sum(fr["script"] for fr in frames) / n * 1000.0
    print(f"{n} sampled frames: frame {tot:.2f} ms, script {scr:.2f} ms (avg per sampled frame)")
    for title, idx in (("by self time", 1), ("by total time", 0)):
        print(f"--- {title} (ms per frame, calls per frame)")
        rows = sorted(agg.items(), key=lambda kv: -kv[1][idx])
        k = 0
        for s, (t, sf, c) in rows:
            if match and match not in s:
                continue
            print(f"{sf / n * 1000:8.3f} self {t / n * 1000:8.3f} total {c / n:8.1f} calls  {s}")
            k += 1
            if k >= top:
                break


if __name__ == "__main__":
    main()
