#!/usr/bin/env python3
"""[F110] Tables from the sweep's JSON lines (tools/fable/f110/measure.gd).

    python3 tools/fable/f110/stats.py OUT_DIR [--json]
"""
import glob, json, os, statistics as st, sys


def load(d):
    rows = []
    for f in sorted(glob.glob(os.path.join(d, "*.jsonl"))):
        rows += [json.loads(l) for l in open(f) if l.strip()]
    return rows


def med(v):
    return st.median(v) if v else float("nan")


def main():
    d = sys.argv[1] if len(sys.argv) > 1 else "/tmp/f110"
    rows = load(d)
    keys = sorted({(r["cleaners"], r["tier"], r["west"], r["policy"]) for r in rows})
    out = []
    for k in keys:
        rs = [r for r in rows if (r["cleaners"], r["tier"], r["west"], r["policy"]) == k]
        mins = [r["repair_at"] / 60.0 * r["cleaners"] for r in rs]
        e = {
            "cleaners": k[0], "tier": k[1], "west": k[2], "policy": k[3], "n": len(rs),
            "east_claims_while_broken": sum(r["broken_east_claims"] for r in rs),
            "work_share": round(med([r["broken_work_share"] for r in rs]), 3),
            "idle_share": round(med([r["broken_idle_share"] for r in rs]), 3),
            "searches_per_cleaner_min": round(med([r["broken_searches"] / m for r, m in zip(rs, mins)]), 2),
            "search_ms_per_game_s": round(med([r["broken_search_ms"] / r["repair_at"] for r in rs]), 2),
            "first_claim_s": [round(med([r["first_claim_s"] for r in rs]), 1), max(r["first_claim_s"] for r in rs)],
            "all_on_order_s": [round(med([r["all_on_order_s"] for r in rs]), 1), max(r["all_on_order_s"] for r in rs)],
            "first_work_s": [round(med([r["first_work_s"] for r in rs]), 1), max(r["first_work_s"] for r in rs)],
            "order_done_s": [round(med([r["order_done_s"] for r in rs]), 1), max(r["order_done_s"] for r in rs)],
            "dropped": [round(med([r["dropped_at_repair"] for r in rs]), 1), max(r["dropped_at_repair"] for r in rs)],
            "tiles_by_order_done": round(med([r["cleaned_at_order_done"] - r["cleaned_at_repair"] for r in rs]), 1),
            "unfinished": sum(1 for r in rs if r["order_done_s"] < 0),
        }
        out.append(e)
    if "--json" in sys.argv:
        print(json.dumps(out))
        return 0
    print("[f110] %d runs. While broken: share of cleaner time working / idle, searches per cleaner-minute, search ms per game second." % len(rows))
    print("[f110] After the repair (median / worst, seconds): first cleaner turns to the order, every needed cleaner on it, first tile being worked, order finished; west tiles left half done; tiles finished between repair and order done.")
    print("[f110] %-4s %-4s %-5s %-12s %5s %5s %8s %8s | %12s %12s %12s %13s | %7s %6s %s" % ("crew", "tier", "west", "policy", "work", "idle", "srch/min", "ms/s", "first claim", "all on order", "first work", "order done", "dropped", "tiles", "east claims"))
    for e in out:
        f = lambda v: "%.0f/%.0f" % (v[0], v[1])
        print("[f110] %-4d %-4d %-5s %-12s %4.0f%% %4.0f%% %8.1f %8.2f | %12s %12s %12s %13s | %7s %6.1f %d%s" % (
            e["cleaners"], e["tier"], e["west"], e["policy"], 100 * e["work_share"], 100 * e["idle_share"],
            e["searches_per_cleaner_min"], e["search_ms_per_game_s"], f(e["first_claim_s"]), f(e["all_on_order_s"]),
            f(e["first_work_s"]), f(e["order_done_s"]), f(e["dropped"]), e["tiles_by_order_done"], e["east_claims_while_broken"],
            "  UNFINISHED %d" % e["unfinished"] if e["unfinished"] else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
