#!/usr/bin/env python3
"""F019: look for self-locking combinations of spending, protected funds and automation.

Plays the six-yard pacing model (tools/verdance_pace.py, not edited) with a
player who also spends on things the goal card did not ask for, with the Bot
Fabricator's protected funds on or off, the automatic line running or absent,
and the junk in each region finite (past it he walks further for every load
and the robots based there stop earning). A run that has not departed after 900
simulated minutes is a lock. Each lock is replayed with one recovery action a
player can reach in the game (no grants) to show that it clears and how fast.
Simulated play, not a human walkthrough.

    python3 tools/fable/f019/lock_search.py [--check] [--trace NAME]
"""
import sys
from dataclasses import replace
from itertools import product
from math import pi, sqrt
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import verdance_pace as vp  # noqa: E402

LIMIT = 900
# HoverSled in player/vehicle.gd: first_cost 10000, then base_cost 2500 * growth 6 ** level.
SLED = [10000, 15000, 90000]
SPENDERS = ("none", "gear", "robots", "extras", "all")
HABITS = ("impatient", "always")
RECOVER_AT = 200
SOFT = 120  # minutes of delay over the baseline that count as a soft lock
HEX_AREA = 1.5 * sqrt(3) * vp.HEX["hex_size"] ** 2  # m2 of one hex, as verdance_pace's EAST_SHARE
ACTIONS = ("stop spending", "protect funds", "pause the line", "unprotect funds")


class LockRun(vp.Run):
    """spender: which optional rows he buys. habit: "impatient" buys the cheapest optional row
    only while the bill on the goal card is out of reach; "always" buys it whenever he can.
    protected: the Fabricator's protected funds switch. recover: (minute, action) or None."""

    def __init__(self, route, *, spender="none", habit="impatient", protected=True, recover=None):
        self.spender, self.habit, self.protected, self.recover = spender, habit, protected, recover
        self.paused = False
        self.bill = None
        self.stalled = None
        self.optional = {"gear": 0, "robots": 0, "extras": 0}
        self.optional_cubes = self.optional_parts = 0
        self.sled = 0
        self.lockers = set()
        self.window = []
        self.out_of_junk = 0.0
        self.recovered_at = None
        super().__init__(route)
        self.planned = dict(self.tech)

    # --- what he could buy on a whim -------------------------------------------------------
    def offers(self):
        out = []
        if self.spender in ("gear", "all"):
            for uid, d in vp.UPGRADES.items():
                level = self.tech.get(uid, 0)
                if level >= d.get("max_level", 1):
                    continue
                if any(self.tech.get(k, 0) < v for k, v in d.get("requires", {}).items()):
                    continue
                price = d["base_cost"] * d["growth"] ** level if level else d.get("first_cost", d["base_cost"])
                out.append((vp.round_price(price), 0, "gear", uid))
        if self.spender in ("robots", "all"):
            cfg = vp.data("robots")
            for robot in ("scoopie", "haulbug"):
                n = self.count(robot) - self.made.get(robot, 0)
                out.append((vp.round_price(vp.ROBOTS[robot]["cost"] * cfg["cost_growth"] ** n),
                            vp.round_price(vp.ROBOTS[robot]["parts"] * cfg["parts_growth"] ** n), "robots", robot))
        if self.spender in ("extras", "all"):
            if self.sled < len(SLED):
                out.append((SLED[self.sled], 0, "extras", "sled"))
            locker = vp.RULES["yard"]["locker"]
            for i in range(self.woken + 1):
                if i not in self.lockers:
                    out.append((locker["cubes"], locker.get("parts", 0), "extras", ("locker", i)))
        return sorted(out, key=lambda o: (o[0], o[1], str(o[3])))

    def whim(self):
        if self.spender == "none" or self.sum_fleet() >= vp.FLEET_CAP and self.spender == "robots":
            return
        for _ in range(40):
            if self.habit == "impatient":
                if not self.bill or (self.money >= self.bill[1] and self.parts >= self.bill[2]):
                    return
            pick = next((o for o in self.offers() if o[0] <= self.money and o[1] <= self.parts), None)
            if not pick:
                return
            cubes, parts, kind, what = pick
            if kind == "robots" and self.sum_fleet() >= vp.FLEET_CAP:
                return
            self.money -= cubes
            self.parts -= parts
            self.optional[kind] += 1
            self.optional_cubes += cubes
            self.optional_parts += parts
            if kind == "gear":
                self.tech[what] = self.tech.get(what, 0) + 1
            elif kind == "robots":
                self.fleet[self.here][what] += 1
            elif what == "sled":
                self.sled += 1
            else:
                self.lockers.add(what[1])

    def sum_fleet(self):
        return sum(sum(team.values()) for team in self.fleet)

    # --- the model's own steps, with the extra rules ----------------------------------------
    def order_quote(self):
        robot, cost, required = super().order_quote()
        return robot, cost, (required if self.protected else dict(cost))

    def start_order(self):
        if not self.paused:
            super().start_order()

    def advance_work(self, dt, work, moving):
        if self.recover and self.recovered_at is None and self.time >= self.recover[0]:
            self.recovered_at = self.time
            action = self.recover[1]
            if action == "stop spending":
                self.spender = "none"
            elif action == "protect funds":
                self.protected = True
            elif action == "unprotect funds":
                self.protected = False
            elif action == "pause the line":
                self.paused = True
        # Junk is finite: once his region is clean there is nothing left to scoop here.
        # He has to walk out past the cleaned ground and carry every load back to the yard.
        region = self.r.land / vp.PLANET["globe"]["hub_count"]
        route = self.r
        if work and self.clean[self.here] >= region:
            self.out_of_junk += dt
            self.r = replace(route, travel=max(route.travel, 2 * sqrt(region * HEX_AREA / pi)))
        before = (self.earned, self.parts + self.spent_parts + self.optional_parts)
        try:
            super().advance_work(dt, work, moving)
        finally:
            self.r = route
        after = (self.earned, self.parts + self.spent_parts + self.optional_parts)
        self.window.append((self.time, after[0] - before[0], after[1] - before[1]))
        if len(self.window) > 240:
            del self.window[0]
        self.whim()

    def upgrade(self, uid):
        # The route asks for "the next level" of a tool. If he already bought past the level the
        # route would have reached, the goal card has nothing more to ask for.
        self.planned[uid] = self.planned.get(uid, 0) + 1
        if self.tech.get(uid, 0) < self.planned[uid]:
            super().upgrade(uid)

    def buy(self, name, cost, *, wake=None, keep=None, story_bench=False):
        outer = self.bill
        self.bill = (name, cost.get("cubes", 0) + (keep or {}).get("cubes", 0), cost.get("parts", 0) + (keep or {}).get("parts", 0))
        try:
            super().buy(name, cost, wake=wake, keep=keep, story_bench=story_bench)
        except RuntimeError:
            if self.stalled is None:
                self.stalled = self.bill
            raise
        finally:
            self.bill = outer

    def income(self):
        """Cubes and Parts earned per minute over the last stretch of play."""
        if len(self.window) < 2:
            return 0.0, 0.0
        span = self.window[-1][0] - self.window[0][0]
        return sum(w[1] for w in self.window) / span, sum(w[2] for w in self.window) / span


def route_for(line):
    return replace(vp.Route(), name="f019", fabricator=line)


def play(**kw):
    line = kw.pop("line")
    run = LockRun(route_for(line), **kw)
    bill = None
    try:
        run.play()
    except RuntimeError as error:
        # Outside a purchase he is still cleaning toward a target (a cleanup lock).
        bill = run.stalled or ("cleanup target", 0, 0)
        if "stalled" not in str(error):
            raise
    return run, bill


def describe(run, bill):
    cubes_pm, parts_pm = run.income()
    short = []
    if run.money < bill[1]:
        short.append("cubes")
    if run.parts < bill[2]:
        short.append("Parts")
    hard = (("cubes" in short and cubes_pm <= 0) or ("Parts" in short and parts_pm <= 0))
    return {"bill": bill[0], "short": "+".join(short), "cubes_pm": cubes_pm, "parts_pm": parts_pm,
            "kind": "hard" if hard else "self-inflicted", "bought": dict(run.optional),
            "robots": run.sum_fleet(), "clean": run.eligible() / run.r.land * 100}


def main():
    args = sys.argv[1:]
    lines = {"no line": "", "line at Gantry Works": vp.FAB["unlock_site"]}
    base, _ = play(line="", spender="none")
    base_time = base.times["Orbital drive"]
    rows, locks = [], []
    for (line_name, line), protected, spender, habit in product(lines.items(), (True, False), SPENDERS, HABITS):
        if spender == "none" and habit == "always":
            continue
        if not line and not protected:
            continue
        run, bill = play(line=line, spender=spender, habit=habit, protected=protected)
        row = {"line": line_name, "protected": protected, "spender": spender, "habit": habit, "run": run, "bill": bill}
        rows.append(row)
        if bill or run.times["Orbital drive"] - base_time > SOFT:
            locks.append(row)

    print(f"Baseline (goal card only, no line): departure at {base_time:.0f} min.\n")
    print("### Every combination\n")
    print("| Automatic line | Protected funds | Optional buying | Habit | Outcome | Optional rows bought | Robots | Out of junk (min) |")
    print("|---|---|---|---|---|---:|---:|---:|")
    for row in rows:
        run, bill = row["run"], row["bill"]
        if bill:
            d = describe(run, bill)
            outcome = f"LOCK at {d['bill']} ({d['kind']}, short of {d['short']}, {d['clean']:.1f}% clean)"
        else:
            t = run.times["Orbital drive"]
            outcome = f"departs {t:.0f} min ({t - base_time:+.0f})"
        print(f"| {row['line']} | {'on' if row['protected'] else 'off'} | {row['spender']} | {row['habit'] if row['spender'] != 'none' else ''} | "
              f"{outcome} | {sum(run.optional.values())} | {run.sum_fleet()} | {run.out_of_junk:.0f} |")

    print("\n### Soft locks and what clears them\n")
    print(f"A soft lock departs more than {SOFT} minutes after the baseline. Each is replayed with one action taken at minute {RECOVER_AT}. No currency is granted.\n")
    print("| Combination | Left alone | " + " | ".join(ACTIONS) + " |")
    print("|---|---|" + "---|" * len(ACTIONS))
    cleared = 0
    for row in locks:
        hard = row["bill"] is not None
        d = describe(row["run"], row["bill"]) if hard else None
        was = None if hard else row["run"].times["Orbital drive"]
        cells = []
        fixed = False
        for action in ACTIONS:
            applies = (action == "stop spending"
                       or (action == "protect funds" and row["line"] != "no line" and not row["protected"])
                       or (action == "unprotect funds" and row["line"] != "no line" and row["protected"])
                       or (action == "pause the line" and row["line"] != "no line"))
            if not applies:
                cells.append("n/a")
                continue
            run, bill = play(line=lines[row["line"]], spender=row["spender"], habit=row["habit"],
                             protected=row["protected"], recover=(RECOVER_AT, action))
            if bill:
                cells.append("still locked")
            else:
                now = run.times["Orbital drive"]
                fixed = fixed or hard or was - now >= SOFT / 2
                cells.append(f"departs {now:.0f}" + ("" if hard else f" ({now - was:+.0f})"))
        cleared += fixed
        name = f"{row['line']}, protected {'on' if row['protected'] else 'off'}, {row['spender']} ({row['habit']})"
        state = f"never departs, stuck at {d['bill']}" if hard else f"departs {was:.0f}"
        print(f"| {name} | {state} | " + " | ".join(cells) + " |")

    if "--trace" in args:
        want = args[args.index("--trace") + 1]
        for row in rows:
            tag = f"{row['line']}/{row['protected']}/{row['spender']}/{row['habit']}"
            if tag == want:
                for t, event, share, money, parts in row["run"].log:
                    print(f"  {t:6.1f}m {event:28} {share:5.2f}% {int(money):11,} cubes {int(parts):6,} Parts")

    if "--check" in args:
        problems = []
        again, _ = play(line="", spender="none")
        if again.times != base.times:
            problems.append("baseline is not deterministic")
        if not 210 <= base_time <= 300:
            problems.append(f"baseline departure {base_time:.0f} outside 210 to 300")
        if cleared != len(locks):
            problems.append(f"{len(locks) - cleared} lock(s) have no reachable recovery")
        if any(r["bill"] for r in rows):
            problems.append("a combination never departs within 900 minutes")
        for p in problems:
            print("[f019-check] FAIL:", p)
        print("[f019-check] " + ("FAIL" if problems else f"PASS ({len(rows)} combinations, none stuck, {len(locks)} soft locks, all recover)"))
        sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
