#!/usr/bin/env python3
"""[O210] Fresh vs warm world loads from an O206 five-world run log made with --load-report.

Usage: python3 -I tools/opus/o210/parse_loads.py /tmp/o206/fw5.log [more logs...]
Each load is split at "[loader] loading"; per load it collects the [orbit-load] JSON phase times,
"[loader] ready in N ms, longest frame M ms", the hub-0 reach fix, the globe build summary and
the number of [lap]/[budget] slices. Load order in a fiveworld run: boot Verdance, then per loop
Ochre, Tidewell, Rime, Anvil, Verdance. Loop 1 = fresh (new world, grid files written), later
loops = warm (saved world, grid cache files and in-process caches). Prints a table per planet:
fresh value, warm median / max over the later loops, and warm/fresh.
"""
import json, re, sys, statistics as st

ORDER = ["ochre", "tidewell", "rime", "anvil", "verdance"]


def loads(path):
    out, cur = [], None
    for line in open(path, errors="replace"):
        if line.startswith("[loader] loading"):
            cur = {"laps": 0, "budget_frames_over_100": 0}
            out.append(cur)
            continue
        if cur is None:
            continue
        m = re.match(r"\[orbit-load\] (\{.*?\}) streamer=", line)
        if m:
            cur.update({k: v for k, v in json.loads(m.group(1)).items() if isinstance(v, (int, float)) and not isinstance(v, bool)})
        m = re.match(r"\[loader\] ready in (\d+) ms, longest frame (\d+) ms", line)
        if m:
            cur["ready_ms"] = int(m.group(1)); cur["longest_frame_ms"] = int(m.group(2))
        m = re.match(r"\[sites\] hub 0 reach fix: (\d+) ms", line)
        if m:
            cur["reach_fix_ms"] = int(m.group(1))
        m = re.match(r"\[orbit\] slice on the globe: .*?hexes=(\d+).*built=(\d+)ms planet=(\d+)ms grid=(\d+)ms settle=(\d+)ms junk_fill=(\d+)ms", line)
        if m:
            cur["hexes"] = int(m.group(1)); cur["globe_built_ms"] = int(m.group(2))
        m = re.match(r"\[orbit-load\] start site (\d+) ms", line)
        if m:
            cur["start_site_ms"] = int(m.group(1))
        m = re.match(r"\[orbit-load\] (\d+) models loaded on the main thread", line)
        if m:
            cur["main_thread_models"] = int(m.group(1))
        m = re.match(r"\[budget\] (\d+) ms \(cpu", line)
        if m and int(m.group(1)) >= 100:
            cur["budget_frames_over_100"] += 1
        m = re.match(r"\[lap\] (\d+) ms \(cpu (\d+)\): (.*)$", line.strip())
        if m:
            cur["laps"] += 1
            cur.setdefault("lap", {})
            lab = m.group(3)
            cur["lap"][lab] = cur["lap"].get(lab, 0) + int(m.group(2))
    return out


def main():
    rows = {}
    for path in sys.argv[1:]:
        ls = loads(path)
        # boot Verdance first, then ORDER repeated
        for i, l in enumerate(ls):
            if i == 0:
                planet, loop = "verdance", 0
            else:
                planet, loop = ORDER[(i - 1) % 5], (i - 1) // 5 + 1
            rows.setdefault(planet, []).append((loop, l))
    keys = ["ready_ms", "longest_frame_ms", "start_site_ms", "reach_fix_ms", "build_ms", "planet_ms", "grid_load_ms", "grid_ms",
            "field_ms", "junk_fill_ms", "settle_ms", "streamer_setup_ms", "site_patch_hud_ms", "layers_ms", "globe_built_ms", "main_thread_models", "budget_frames_over_100"]
    for planet in ["verdance"] + ORDER[:4]:
        rs = rows.get(planet, [])
        if not rs:
            continue
        fresh = [l for lp, l in rs if lp == (0 if planet == "verdance" else 1)]
        warm = [l for lp, l in rs if lp >= (1 if planet == "verdance" else 2)]
        print("\n## %s: fresh n=%d, warm n=%d" % (planet, len(fresh), len(warm)))
        print("| phase | fresh | warm median | warm max | warm/fresh |")
        print("| --- | ---: | ---: | ---: | ---: |")
        for k in keys:
            f = [l[k] for l in fresh if k in l]
            w = [l[k] for l in warm if k in l]
            if not f and not w:
                continue
            fv = f[0] if f else None
            wm = st.median(w) if w else None
            ratio = ("%.2f" % (wm / fv)) if (fv and wm is not None) else "-"
            print("| %s | %s | %s | %s | %s |" % (k, fv if fv is not None else "-", ("%g" % wm) if wm is not None else "-", max(w) if w else "-", ratio))
        # The main-thread laps (>= ~40 ms slices the load report names), warm median per label.
        labs = {}
        for l in warm:
            for lab, v in l.get("lap", {}).items():
                labs.setdefault(lab, []).append(v)
        fl = fresh[0].get("lap", {}) if fresh else {}
        top = sorted(((st.median(v + [0] * (len(warm) - len(v))), lab, len(v)) for lab, v in labs.items()), reverse=True)[:8]
        print("\nlargest repeated main-thread laps (cpu ms, warm median over %d loads; label: fresh value, loads it appeared in):" % len(warm))
        for med, lab, n in top:
            print("- %s: warm %g, fresh %s, in %d/%d warm loads" % (lab, med, fl.get(lab, "-"), n, len(warm)))


if __name__ == "__main__":
    main()
