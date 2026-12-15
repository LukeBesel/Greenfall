#!/usr/bin/env python3
"""F015: cubes and Parts traced together over the six Verdance yards.

    python3 tools/fable/f015/scarcity.py            the report tables
    python3 tools/fable/f015/scarcity.py --json     one JSON object
    python3 tools/fable/f015/scarcity.py --check    exit 1 unless the findings hold

Built on tools/verdance_pace.py, used as a library and not changed. Every
purchase of a route is wrapped to record how long it waited on Parts with
the cubes already in hand, how long on cubes, and the wallet when it was
paid. A purchase is "starved" when it waited STARVE_MIN or more on Parts
alone and the wallet, when paid, held both RICH times its cube price and
SPARE cubes more than it.

The scanner-assisted alternative adds what the pace model leaves out:
buried robot parts (data/parts.json chance_per_hex, the rarity weights and
their Parts). Each hex cleaned at the yard Lumi stands in adds to a stock
of buried parts there. While a purchase is short of Parts alone, Lumi digs
them with the part detector, DIG_S seconds each with no scooping, and
finds FIND of them.
"""
import json
import sys
from dataclasses import replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import verdance_pace as vp  # noqa: E402

STARVE_MIN = 2.0
RICH = 1.5
SPARE = 400
DIG_S = 20.0
FIND = 0.8
PARTS = vp.data("parts")
PER_HEX = PARTS["chance_per_hex"]
MEAN_PART = (sum(r["weight"] * r["parts"] for r in PARTS["rarities"]) / sum(r["weight"] for r in PARTS["rarities"]))

ROUTES = {
    "direct": {},
    "low salvage": {"parts": 0.65},
    "hands off (30% active)": {"active": 0.3},
    "crew first": {"manual_first": 0},
    "three per yard": {"crew": 3},
    "required only": {"gear": False, "minimum": True, "crew": 1, "opening": "standard"},
}


class Traced(vp.Run):
    def __init__(self, route, *, scanner=False):
        super().__init__(route)
        self.scanner = scanner
        self.buys = []
        self.stock = 0.0
        self.digs = 0
        self.dug_parts = 0.0
        self.dig_minutes = 0.0

    def advance_work(self, dt, work, moving):
        here = self.here
        before = self.clean[here]
        super().advance_work(dt, work, moving)
        if here == self.here:
            self.stock += max(0.0, self.clean[here] - before) * PER_HEX * FIND

    def buy(self, name, cost, *, wake=None, keep=None, story_bench=False):
        start, earned = self.time, getattr(self, "earned", 0.0)
        parts_wait, cash_wait = self.parts_wait, self.cash_wait
        need_cubes = cost.get("cubes", 0) + (keep or {}).get("cubes", 0)
        need_parts = cost.get("parts", 0) + (keep or {}).get("parts", 0)
        digs = 0
        if self.scanner:
            while self.money >= need_cubes and self.parts < need_parts and self.stock >= 1.0:
                self.stock -= 1.0
                self.advance(DIG_S / 60.0, False)
                self.credit(0, MEAN_PART)
                digs += 1
            self.digs += digs
            self.dug_parts += digs * MEAN_PART
            self.dig_minutes += digs * DIG_S / 60.0
        here = self.here
        super().buy(name, cost, wake=wake, keep=keep, story_bench=story_bench)
        paid_cubes = self.money + cost.get("cubes", 0)
        self.buys.append({
            "name": name, "yard": vp.HUBS[here]["name"], "yard_index": here, "at_min": round(start, 2),
            "cubes": cost.get("cubes", 0), "parts": cost.get("parts", 0),
            "parts_wait": round(self.parts_wait - parts_wait, 2), "cash_wait": round(self.cash_wait - cash_wait, 2),
            "wallet_cubes": round(paid_cubes), "wallet_parts": round(self.parts + cost.get("parts", 0)),
            "earned_meanwhile": round(getattr(self, "earned", 0.0) - earned), "digs": digs,
        })


def starved(buy):
    return buy["parts_wait"] >= STARVE_MIN and buy["wallet_cubes"] >= max(RICH * buy["cubes"], buy["cubes"] + SPARE)


def play(changes, scanner=False):
    run = Traced(replace(vp.Route(), **changes), scanner=scanner).play()
    cases = [b for b in run.buys if starved(b)]
    by_yard, cash_by_yard = {}, {}
    for b in run.buys:
        by_yard[b["yard"]] = round(by_yard.get(b["yard"], 0.0) + b["parts_wait"], 2)
        cash_by_yard[b["yard"]] = round(cash_by_yard.get(b["yard"], 0.0) + b["cash_wait"], 2)
    return {
        "depart_min": round(run.times.get("Orbital drive", run.time), 1), "gate_min": round(run.times.get("gate", -1), 1),
        "parts_wait": round(run.parts_wait, 1), "cash_wait": round(run.cash_wait, 1),
        "starved": cases, "starved_min": round(sum(b["parts_wait"] for b in cases), 1),
        "parts_wait_by_yard": by_yard, "cash_wait_by_yard": cash_by_yard, "digs": run.digs, "dug_parts": round(run.dug_parts), "dig_min": round(run.dig_minutes, 1),
        "end_cubes": round(run.money), "end_parts": round(run.parts),
        "worst": max(run.buys, key=lambda b: b["parts_wait"]),
    }


def measure():
    return {name: {"today": play(changes), "scanner": play(changes, True)} for name, changes in ROUTES.items()}


def check(result):
    problems = []
    direct = result["direct"]
    if not direct["today"]["starved"]:
        problems.append("direct: no purchase waits on Parts with the cubes in hand")
    for name, pair in result.items():
        today, scan = pair["today"], pair["scanner"]
        if scan["parts_wait"] > today["parts_wait"] + 0.01:
            problems.append(f"{name}: digging lengthened the Parts wait")
        if scan["depart_min"] > today["depart_min"] + 0.5:
            problems.append(f"{name}: digging delayed the departure")
        if today["parts_wait"] >= 5 and scan["parts_wait"] > 0.75 * today["parts_wait"]:
            problems.append(f"{name}: digging removed under a quarter of a {today['parts_wait']} min Parts wait")
        first = max(today["parts_wait_by_yard"], key=today["parts_wait_by_yard"].get)
        if first != vp.HUBS[0]["name"]:
            problems.append(f"{name}: the Parts wait is no longer mostly at the first yard")
        for b in today["starved"]:
            if b["wallet_cubes"] < b["cubes"] + SPARE:
                problems.append(f"{name}: {b['name']} flagged without the cubes")
    return problems


def table(result):
    print("| Route | Departure (min) | Waiting on Parts alone | Waiting on cubes alone | Purchases starved of Parts while rich | With the detector: departure | Parts wait | Digs |")
    print("|---|---:|---:|---:|---:|---:|---:|---:|")
    for name, pair in result.items():
        t, s = pair["today"], pair["scanner"]
        print("| %s | %.1f | %.1f | %.1f | %d (%.1f min) | %.1f | %.1f | %d (%.1f min, %d Parts) |" % (
            name, t["depart_min"], t["parts_wait"], t["cash_wait"], len(t["starved"]), t["starved_min"],
            s["depart_min"], s["parts_wait"], s["digs"], s["dig_min"], s["dug_parts"]))
    print()
    print("| Route | Purchase | Yard | Price | Waited on Parts alone | Wallet when paid | Cubes earned meanwhile |")
    print("|---|---|---|---|---:|---|---:|")
    for name, pair in result.items():
        for b in pair["today"]["starved"]:
            print("| %s | %s | %s | %d cubes, %d Parts | %.1f min | %s cubes | %s |" % (
                name, b["name"], b["yard"], b["cubes"], b["parts"], b["parts_wait"], f"{b['wallet_cubes']:,}",
                f"{b['earned_meanwhile']:,}"))
    print()
    print("| Route | Waiting on Parts alone, by yard (min) | Waiting on cubes alone, by yard (min) | Parts unspent at the drive |")
    print("|---|---|---|---|")
    for name, pair in result.items():
        t = pair["today"]
        waits = ", ".join(f"{yard} {m:.1f}" for yard, m in t["parts_wait_by_yard"].items() if m >= 0.25)
        cash = ", ".join(f"{yard} {m:.1f}" for yard, m in t["cash_wait_by_yard"].items() if m >= 0.25)
        print(f"| {name} | {waits or 'none'} | {cash or 'none'} | {t['end_parts']:,} |")


def main():
    result = measure()
    if "--json" in sys.argv:
        print(json.dumps(result))
        return
    if "--check" in sys.argv:
        problems = check(result)
        for p in problems:
            print("FAIL " + p)
        print("F015 check: %d problem(s), %d routes" % (len(problems), len(result)))
        sys.exit(1 if problems else 0)
    print(f"A buried part pays {MEAN_PART:.1f} Parts on average; {PER_HEX} lie under each hex; {FIND:.0%} found; {DIG_S:.0f} s a dig.")
    table(result)


if __name__ == "__main__":
    main()
