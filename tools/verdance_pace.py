#!/usr/bin/env python3
"""Estimate six-yard Verdance pacing under different player assumptions.

Run with --trace for a purchase ledger. Check the seed 4471 starting balances
against a GUT log with --verify-opening. See docs/qa/verdance_opening.md.
"""
from argparse import ArgumentParser
from dataclasses import asdict, dataclass, replace
from functools import cache
import json
from math import acos, ceil, floor, log10, sqrt
from pathlib import Path
from random import Random
import re
import sys

ROOT = Path(__file__).resolve().parents[1]


@cache
def data(name):
    # --data has to be known before the module constants below read their files.
    folder = Path(sys.argv[sys.argv.index("--data") + 1]) if "--data" in sys.argv[:-1] else ROOT / "data"
    return json.loads((folder / (name + ".json")).read_text())


def by_id(items):
    return {d["id"]: d for d in items}


PLANET = data("planets")["verdance"]
HOME = data("homeward")["planets"][0]
FAR = data("hub")["far_hub"] | HOME.get("far_hub", {})
RULES = data("planets")["_default"]["hub_defaults"] | PLANET["hub_defaults"]
HUBS = sorted(PLANET["hubs"], key=lambda h: h["order"])[:RULES["main_path"]]
ROBOTS = by_id(data("robots")["types"])
PICKUP = next(u for u in ROBOTS["scoopie"]["upgrades"] if u["stat"] == "scoop_rate")
# Fleet.TIER_PARTS[0] and Fleet.tier_requirements.
MK_II = {"cubes": ROBOTS["scoopie"]["cost"] * data("robots")["tiers"][1]["cost_mult"], "parts": 200}
UPGRADES = by_id(data("upgrades")["upgrades"])
GOALS = data("goals")["goals"]
PERFECT = by_id(GOALS)["perfect_1"]
JUNO = data("camp")["builds"]["glim"]["cost"]
POWER_SALES = by_id(data("objectives")["objectives"])["power"]["target"]
CREW_HEXES = by_id(data("objectives")["objectives"])["hex10"]["target"]  # crew clears before the Haul Bug card
PLANS = by_id(data("research")["story_unlocks"])["haul_rig"]["when"]
GATE = HOME["leave"]["pct"]
DRIVE = next(d for d in data("homeward")["drive"] if d["tier"] == 5)
FAB = data("fabricator")["verdance"]
CELLS = 10 * PLANET["globe"]["frequency"] ** 2 + 2
FLEET_CAP = round(CELLS * data("fabricator")["cap_per_kcell"] / 1000)
PATCH = data("patch")["stats"]
TOWERS = data("signal_tower")["tiers"]
STUDIES = by_id(n for n in data("research")["nodes"]
                if not (n.get("study_only") or n.get("hidden") or n.get("retired") or n.get("requires_tech")))
# Levels bought in a new game before the first hire, or without a use on dry land.
SHELF_SKIP = {"baler", "auto_collect", "air_conditioner", "heater", "hover_jets"}
CLEAN = data("hex_levels")["auto_levels"][1]["reward"]["cubes"]
HEX = data("planet")["slice_field"]
JUNK = data("junk")["types"]
MIX = sum(j["weight"] * j["value"] for j in JUNK) / sum(j["weight"] for j in JUNK)
# SphereField.FLAT_HEX_VOL, SphereWork.UNITS_PER_CELL, SphereCells.CLEAN_LEFT.
PLAYER_VOLUME = 407 * 0.95
ROBOT_UNITS = 70 * 0.9 * 0.95
# --bellford-report, new game 4471. Bank cells include outlying streets.
LAND, WEST, EAST = 8864, 1599, 445
RIVER = data("bellford")
# Approximate the 18-ring region with a disk of equal area. Only the segment
# beyond the water contributes to both the east-bank and planetary targets.
RADIUS = 286
EDGE = RIVER["river"]["offset_m"] + RIVER["river"]["half_w_m"]
SEGMENT = RADIUS**2 * acos(EDGE / RADIUS) - EDGE * sqrt(RADIUS**2 - EDGE**2) if EDGE < RADIUS else 0
EAST_SHARE = min(1, SEGMENT / (1.5 * sqrt(3) * HEX["hex_size"]**2) / EAST)
MINUTES = 0.25  # time step for post-hire work, in active minutes


@dataclass(frozen=True)
class Opening:
    """Measured at the first hire. Money and earnings already include any Perfect reward."""
    loads: int
    dumps: int
    sold: int
    juno: int
    perfect_at_power: int
    work: int
    clean: int
    cubes: float
    parts: int
    earned: float

    def trips(self, name):
        # Finish the three-sale lesson, then use the extra slot on the
        # Carry Stack route. Return to the bench for Juno between batches.
        slots = PATCH["carry_stack"] + (UPGRADES["carry_stack"]["amount"] if name == "carry_stack" else 0)
        return self.dumps + POWER_SALES + ceil((self.juno - POWER_SALES) / slots) + ceil((self.sold - self.juno) / slots)


# Printed by tests/support/opening_pace.gd. Keep every purchase order tied
# to its own work, personal sales, wallet and cumulative earnings.
# Loads, dumps, sold, sold at Juno, Perfect at power, work seconds, clean, cubes, Parts, earned.
OPENINGS = {
    "standard": Opening(37, 8, 29, 9, 3, 228, 1, 122.7, 26, 697.7),
    "detour": Opening(49, 8, 41, 9, 3, 308, 2, 34.7, 31, 909.7),
    "compactor_pressure": Opening(37, 8, 29, 10, 3, 228, 1, 130.6, 26, 715.6),
    "carry_stack": Opening(37, 8, 29, 10, 3, 228, 1, 114.7, 26, 697.7),
    "scoop_speed_sold_held": Opening(38, 20, 18, 5, 0, 166, 1, 2.6, 27, 622.6),
    "chest_first": Opening(37, 8, 13, 9, 3, 227, 1, 31.4, 26, 606.4),
    "scoop_speed_first": Opening(39, 20, 7, 5, 3, 165, 1, 6.2, 26, 626.2),
    "chest_held": Opening(40, 8, 20, 14, 0, 263, 1, 2.9, 35, 577.9),
    "scoop_speed_held": Opening(47, 20, 19, 11, 0, 217, 2, 149.4, 44, 769.4),
}


def verify_openings(path):
    seen = set()
    log = path.read_text()
    if "All tests passed!" not in log or "[Failed]" in log or "SCRIPT ERROR:" in log:
        raise ValueError(f"{path.name} needs a complete, passing GUT run")
    for line in log.splitlines():
        if "[opening-anchor]" not in line:
            continue
        observed = json.loads(line.split("[opening-anchor]", 1)[1])
        name = observed.pop("route", None)
        if name not in OPENINGS:
            raise ValueError(f"unmodelled opening {name}: {observed}")
        expected = asdict(OPENINGS[name])
        if observed != expected:
            diff = {k: (expected.get(k), observed.get(k)) for k in expected.keys() | observed.keys()
                    if expected.get(k) != observed.get(k)}
            raise ValueError(f"{name} changed (model, GUT): {diff}")
        seen.add(name)
    if missing := OPENINGS.keys() - seen:
        raise ValueError(f"no opening measurement for {sorted(missing)} in {path}")
    print(f"Verified {len(seen)} opening balances and work counts against {path.name}.")


def replay_pre_reward(path):
    """Reprice the unchanged prefix only. A different Juno stop changes the following cleanup."""
    text = path.read_text()
    if "power: the third sale recognizes" in text:
        raise ValueError(f"{path.name} already checks the new reward at power")
    ledger = dict(re.findall(r"\[walk-opening\] ledger: (power|tower|glim|robot) \| (.*)", text))
    if ("[walk-opening] mode: full grind" not in text or "[walk-opening] PASS" not in text
            or any(k not in ledger for k in ("power", "tower", "glim", "robot"))):
        raise ValueError(f"{path.name} needs a full, pre-reward walk through the first hire")

    def count(stage, key):
        match = re.search(rf"(\d+) {key}", ledger[stage])
        if not match:
            raise ValueError(f"{path.name} is missing the {key} count at {stage}")
        return int(match[1])

    perfect = count("power", "perfect")
    bonus = PERFECT["reward"]["cubes"] if perfect >= PERFECT["target"] else 0
    sold = {k: count(k, "sold") for k in ledger}
    if sold["power"] != POWER_SALES:
        raise ValueError(f"{path.name} reached power at {sold['power']} sales, expected {POWER_SALES}")
    # Only the rounds after the tower count. The Baler also costs 80.
    prefix = text.split(ledger["tower"], 1)[1].split(ledger["glim"], 1)[0]
    rounds = re.findall(rf"earning {JUNO['cubes']}, round (\d+), wallet (\d+), parts (\d+)", prefix)
    if [int(r[0]) for r in rounds] != list(range(1, sold["glim"] - sold["tower"] + 1)):
        raise ValueError(f"{path.name} has missing sales or additional earning steps before Juno")
    affordable = next((sold["tower"] + i for i, (_, wallet, parts) in enumerate(rounds)
                       if int(wallet) + bonus >= JUNO["cubes"] and int(parts) >= JUNO["parts"]), sold["glim"])
    unsold = count("robot", "bales") - sold["robot"]
    print(f"{path.name} had {perfect} Perfect at power, +{bonus} cubes. Sales for Juno {sold['glim']} → {affordable}. "
          f"Original first hire left {unsold} bales unpaid.")


@dataclass(frozen=True)
class Route:
    name: str = "direct"
    land: int = LAND
    boost: float = 0.4  # share of distance at full boost
    aim: float = 12  # seconds aligning, searching and handling a load near home
    travel: float = 62  # m round trip per deposit
    first_travel: float | None = None  # override only the trips before the first hire
    explore: float = 7  # minutes learning controls, reading, repairing and shopping up to first hire
    parts: float = 1  # manual salvage multiplier after the opening
    # Bellford.west_needed for a new save: the home bank first, then one trip over the bridge.
    bridge: int = max(ceil(WEST * RIVER["starter"]["banks_goal"]), min(floor(WEST * 0.2), RIVER["starter"]["west_blocks"]))
    west: int = ceil(WEST * RIVER["starter"]["banks_goal"])
    east: int = ceil(EAST * RIVER["starter"]["banks_goal"])
    east_overlap: float = EAST_SHARE
    repair_first: bool = False
    gear: bool = True
    minimum: bool = False
    manual_first: int = RULES["clean_before_crew"]
    crew: int = 2  # 1 cleaner, 2 cleaner + hauler, 3 two cleaners + hauler per remote yard
    early_haul: bool = False  # buy the local hauler immediately after the cleaner
    fabricator: str = ""  # yard where the player starts a protected single arm
    fund_first_order: bool = False  # wait for the Build tab’s example budget before buying
    builder_tip: bool = False  # accept a funded offer during a story workbench visit
    fleet_tips: bool = False  # take affordable shared upgrades during the remaining local clears
    opening: str = "compactor_pressure"
    extras: bool = False  # optional Locker purchases
    uptime: float = 0.84  # cleaner work after travel
    sales: float = 0.86  # share of production reaching a hauler
    active: float = 0.65  # share of post-hire earning time spent doing manual loops
    browse: float = 0  # minutes between optional purchases at a bench, 0 = never look
    share: float = 0.25  # most of either balance spent on one optional purchase

    @property
    def held(self):
        return self.opening.endswith("_held")


def round_price(v):
    return ceil(v - 0.0001)


def wake_cost(n):
    if str(n) in FAR["cost_override"]:
        return FAR["cost_override"][str(n)]
    cost = {}
    for k, base in FAR["cost_base"].items():
        v = base * FAR["cost_growth"][k] ** n
        step = 10 ** max(0, floor(log10(v)) - 1)
        cost[k] = floor(v / step + 0.5) * step
    return cost


class PartDrops:
    """Approximate Patch._maybe_salvage_part on manual bites after the measured opening."""
    # SphereField.FLAT_BITE_VOL. Use independent junk draws in place of the
    # actual pile layout, bag swaps and repeated bites from the same piece.
    BITE = 1.22
    chance = (sum(j["weight"] * data("robots")["part_drop"].get(j["id"], 0) for j in JUNK)
              / sum(j["weight"] for j in JUNK))
    payouts = [r["parts"] for r in data("parts")["rarities"]]
    weights = [r["weight"] for r in data("parts")["rarities"]]

    def __init__(self, seed):
        self.rng = Random(seed)
        self.volume = 0.0
        self.bites = 0
        self.paid = 0

    def scoop(self, volume):
        # Carry partial bites across time steps. Only complete bites roll.
        self.volume += volume
        total = floor(self.volume / self.BITE + 1e-9)
        parts = 0
        for _ in range(self.bites, total):
            if self.rng.random() < self.chance:
                parts += self.rng.choices(self.payouts, self.weights)[0]
        self.bites = total
        self.paid += parts
        return parts


class Run:
    def __init__(self, route, *, drop_seed=None):
        self.r = route
        self.drops = PartDrops(drop_seed) if drop_seed is not None else None
        self.log = []
        # The Bot Bay's kit includes this one.
        self.studied = set(data("workbench")["tiers"][1].get("grants_research", []))
        self.queue = []  # [node id, seconds left], at most max_queue
        self.owned = set()  # one-off optional purchases
        self.shopping = False
        self.bill = (0, 0)  # cubes and Parts of the purchase being saved for
        self.went_home = False
        self.looked = 0.0
        self.plan = {}
        self.saving = []
        self.times = {}
        self.longest = (0, "")
        self.parts_wait = self.cash_wait = self.manual = self.kept = 0
        self.sold = self.spent = self.spent_parts = 0
        self.tier = self.woken = self.here = 0
        self.pickup = False
        self.base = 1
        self.east = 0
        self.crossing = False
        self.clean = [0.0] * len(HUBS)
        self.fleet = [{"scoopie": 0, "haulbug": 0} for _ in HUBS]
        self.fleet[0]["scoopie"] = 1
        self.made = dict.fromkeys(FAB["default_mix"], 0)
        self.assembly = None
        self.seconds_left = 0.0
        self.tech = {"compartment_size": 1, "baler": 1}
        self.goal = next(i for i, g in enumerate(GOALS) if g["id"] == "lift_1")
        self.counts = {"research_done": 0, "robot_bales": 0, "rocket_tier": 0}
        opening = OPENINGS[route.opening]
        if route.opening.startswith("scoop_speed"):
            self.tech["scoop_speed"] = 1
        elif route.opening in ("compactor_pressure", "carry_stack"):
            self.tech[route.opening] = 1
        self.start_tech = dict(self.tech)
        self.perfect_paid = opening.perfect_at_power >= PERFECT["target"]
        self.money, self.parts, self.earned = opening.cubes, opening.parts, opening.earned
        self.clean[0] = opening.clean
        self.loads, self.delivered = opening.loads, opening.sold
        first_trip = route.travel if route.first_travel is None else route.first_travel
        # Pressing in place still costs a load of work, but no trip or receipt.
        self.time = (opening.work + self.loads * route.aim + opening.trips(route.opening) * self.walk(first_trip)) / 60 + route.explore
        self.mark("Scoopie")
        self.manual_sold = 0.0

    def walk(self, metres):
        return metres * (1 - self.r.boost + self.r.boost / data("patch")["move"]["boost_mult"]) / self.stat("move_speed")

    def stat(self, stat):
        value = PATCH[stat]
        for uid, level in self.tech.items():
            d = UPGRADES[uid]
            if d["stat"] == stat:
                amount = level * d["amount"]
                value = value + amount if d["mode"] == "add" else value * (1 + amount)
        return value * self.studied_mult(stat)

    def studied_mult(self, stat):
        """Studies that multiply a stat. Flat reach and unlocks do not change the estimate."""
        value = 1
        for uid in self.studied:
            for e in STUDIES[uid]["effects"]:
                if e.get("stat") == stat and e.get("mode") == "mul_pct":
                    value *= 1 + e["amount"]
        return value

    def shelf(self):
        """Optional things a player can see and buy now: (rank, cubes, Parts, name, action).
        Machines and new robots come first, then studies, then another level of a tool."""
        out = []
        def add(name, cost, action, rank=0):
            out.append((rank, cost.get("cubes", 0), cost.get("parts", 0), name, action))
        for uid, d in UPGRADES.items():
            level = self.tech.get(uid, 0)
            if (uid in SHELF_SKIP or d.get("retired") or d.get("requires_station") or level >= d["max_level"] > 0
                    or self.base < d.get("min_base_level", 1)
                    or d.get("requires_research") and d["requires_research"] not in self.studied
                    or any(self.tech.get(k, 0) < v for k, v in d.get("requires", {}).items())):
                continue
            add(f"{uid} {level+1}", {"cubes": self.upgrade_price(uid)},
                lambda uid=uid, level=level: self.tech.update({uid: level + 1}), 2 if level else 0)
        if self.r.bridge and "Bridge" not in self.times and self.clean[0] >= self.r.bridge:
            # Needs cleared blocks and Parts, not the Workshop.
            add("Bridge", RIVER["bridge"]["cost"], lambda: None)
        desk = data("workbench")["tiers"]
        if self.base >= 2 and "Research Desk" not in self.owned:
            add("Research Desk", desk[2]["cost"], lambda: self.owned.add("Research Desk"))
        if self.base >= 3 and "Research Desk" in self.owned and "Requests Board" not in self.owned:
            add("Requests Board", desk[3]["cost"], lambda: self.owned.add("Requests Board"))
        if "Research Desk" in self.owned and len(self.queue) < data("research")["max_queue"]:
            waiting = {q[0] for q in self.queue}
            for uid, n in STUDIES.items():
                if (uid not in self.studied | waiting and self.base >= n.get("min_base_level", 1)
                        and self.studied.issuperset(n["requires"])):
                    add("Study " + n["name"], {"cubes": n["cost"]}, lambda uid=uid: self.start_study(uid), 1)
        # The first of each optional robot. They do not add to cleaning or sales here:
        # Seedling and Drip plant and water, a Finder looks for Parts, a Skimmer works the lakes.
        for uid, opened in (("finder", self.count("haulbug") > 0),
                            ("skimmer", self.base >= 3 or self.time > self.times.get("Scoopie", 0) + 35 and self.count("haulbug")),
                            ("seedling", "seedling_blueprint" in self.studied),
                            ("drip", "drip_blueprint" in self.studied),
                            ("multibot", "multibot_blueprint" in self.studied)):
            if opened and uid not in self.owned:
                add("First " + ROBOTS[uid]["name"], {"cubes": ROBOTS[uid]["cost"], "parts": ROBOTS[uid]["parts"]},
                    lambda uid=uid: self.owned.add(uid))
        for tier in (3, 4):
            if f"Tower {tier-1}" in self.owned and f"Tower {tier}" not in self.owned:
                add(f"Tower {tier}", TOWERS[tier-1]["cost"], lambda tier=tier: self.owned.add(f"Tower {tier}"))
        return out

    def start_study(self, uid):
        self.queue.append([uid, STUDIES[uid]["time_s"]])

    def look(self):
        """At the bench now and then: take one optional thing the wallet can spare, new kinds first."""
        if not self.r.browse or self.shopping or self.time - self.looked < self.r.browse:
            return
        if self.crossing and (self.went_home or self.time - self.log[-1][0] < 4):
            return  # the only bench is back over the bridge: one trip home, when nothing else is new
        self.looked = self.time

        def spare(pick):
            # Another level is a small treat. A new kind of thing is worth twice as much.
            limit = min(1, self.r.share * (1 if pick[0] == 2 else 2))
            for price, wallet, bill in ((pick[1], self.money, self.bill[0]), (pick[2], self.parts, self.bill[1])):
                # Once 60% of the next big bill is there, only spend what is left over from it.
                if price and price > (wallet - bill if bill and wallet >= 0.6 * bill else limit * wallet):
                    return False
            return True
        picks = [p for p in self.shelf() if spare(p)]
        if not picks:
            return
        _, cubes, parts, name, action = min(picks, key=lambda p: p[:4])
        self.shopping = True
        if self.crossing:
            # Lumi rolls home alone at Lumi's speed. The crew keeps working.
            self.went_home = True
            self.advance(self.walk(2 * RIVER["river"]["offset_m"]) / 60, False)
        self.spent += cubes
        self.spent_parts += parts
        self.money -= cubes
        self.parts -= parts
        action()
        self.advance(0.5, False)
        self.mark(name)
        self.shopping = False

    def count(self, robot):
        return sum(y.get(robot, 0) for y in self.fleet)

    def credit(self, cubes=0, parts=0):
        self.earned += cubes
        self.money += cubes
        self.parts += parts

    def eligible(self):
        return sum(map(floor, self.clean)) - round(self.east * (1 - self.r.east_overlap))

    def mark(self, name):
        if self.log:
            self.longest = max(self.longest, (self.time - self.log[-1][0], self.log[-1][1] + " to " + name))
        self.times[name] = self.time
        self.log.append((self.time, name, self.eligible() / self.r.land * 100, self.money, self.parts))

    def fold(self):
        # Ordered goals can pay at most three rewards per objective. After
        # Signal Heights the card follows the goal list itself.
        self.counts.update(upgrades_bought=sum(self.tech.values()) + self.pickup, cubes_cashed=floor(self.delivered),
                           hexes_cleaned=sum(map(floor, self.clean)), hubs_seen=self.here, hubs_woken=self.woken)
        for _ in range(3 if self.woken < 3 else len(GOALS)):
            if self.goal >= len(GOALS):
                break
            goal = GOALS[self.goal]
            if goal["id"] == "perfect_1" and self.perfect_paid:
                self.goal += 1
                continue
            key = goal.get("key")
            value = {"earned": self.earned, "hub_level": self.base, "tier": self.tier,
                     "planet_pct": self.eligible() / self.r.land, "robot": self.count(key),
                     "upgrade": self.tech.get(key, 0)}.get(goal["type"], self.counts.get(key, 0))
            if value < goal["target"]:
                break
            self.credit(**goal["reward"])
            self.goal += 1
            if goal["type"] == "planet_pct" and goal["target"] < GATE:
                self.mark(f"{goal['target']:.0%} clean")

    def order_quote(self):
        """Use the same mix and protected balance at checkout and at the table."""
        mix = FAB["default_mix"]
        total = sum(self.made.values()) + 1
        robot = max(mix, key=lambda k: mix[k] / sum(mix.values()) - self.made[k] / total)
        cost = {k: ceil(ROBOTS[robot][field] * FAB["cost_mult"])
                for k, field in (("cubes", "cost"), ("parts", "parts"))}
        bill = {}
        if self.woken == len(HUBS) - 1:
            bill = DRIVE["cost"]
        elif self.base == 2:
            bill = data("hub")["levels"][2]["cost"]
        required = {key: price + max(FAB["reserve"][key], bill.get(key, 0)) for key, price in cost.items()}
        return robot, cost, required

    def build_table(self):
        # A player can wait for the warning to clear before buying. Count
        # that time in the same ledger as other purchases, but only charge
        # the table price at the workbench.
        keep = self.order_quote()[2] if self.r.fund_first_order else None
        self.buy("Bot Fabricator", FAB["cost"], keep=keep)
        # This route starts the line at the Bay before buying any more
        # upgrades. Give it the same chance to pay as a normal work tick.
        self.start_order()

    def offer_builder(self, job):
        """Try the optional Juno tip at the bench without waiting for extra income."""
        if "Bot Fabricator" in self.times or not 2 <= self.woken < len(HUBS) - 1:
            return
        _, order, protected = self.order_quote()
        wallet = {"cubes": self.money, "parts": self.parts}
        for key, price in FAB["cost"].items():
            # The reserve can cover the job. Both must survive the first payment.
            need = price + max(protected[key], job.get(key, 0) + order[key])
            if wallet[key] < need:
                return
        self.build_table()

    def start_order(self):
        # Use completed deliveries for mix and manual price growth. No
        # walking or checkout delay when the table pays from the wallet.
        if self.assembly or sum(sum(team.values()) for team in self.fleet) >= FLEET_CAP:
            return
        robot, cost, required = self.order_quote()
        if self.money < required["cubes"] or self.parts < required["parts"]:
            return
        self.money -= cost["cubes"]
        self.parts -= cost["parts"]
        self.spent += cost["cubes"]
        self.spent_parts += cost["parts"]
        self.assembly = robot
        self.seconds_left = FAB["build_s"]
        if not any(self.made.values()):
            self.mark("First automatic payment")

    def deliver(self):
        # The estimate has yard totals but no individual bales or paths.
        # Prefer unfinished work, missing partners and then balanced crews.
        robot = self.assembly
        other = "haulbug" if robot == "scoopie" else "scoopie"
        region = self.r.land / PLANET["globe"]["hub_count"]

        def priority(i):
            team = self.fleet[i]
            pair = team[robot] == 0 and team[other] > 0
            rank = (sum(team.values()), team[robot])
            if robot == "haulbug":
                rank = rank[::-1]
            return self.clean[i] >= region, not pair, rank, HUBS[i]["site"]

        site = min(range(self.woken + 1), key=priority)
        self.fleet[site][robot] += 1
        self.made[robot] += 1
        if sum(self.made.values()) == 1:
            self.times["First delivery"] = self.time
        self.assembly = None
        self.mark(f"Auto {robot} {self.made[robot]} at {site+1}")

    def advance(self, dt=MINUTES, work=True, moving=False):
        self.advance_line(dt, work, moving)
        if self.queue:
            self.queue[0][1] -= dt * 60 * (1.1 if "field_notebook" in self.studied else 1)
            if self.queue[0][1] <= 0:
                uid = self.queue.pop(0)[0]
                self.studied.add(uid)
                self.counts["research_done"] += 1
                if self.r.browse:
                    self.mark(STUDIES[uid]["name"] + " done")
        if work:
            self.look()

    def advance_line(self, dt, work, moving):
        if "Bot Fabricator" not in self.times:
            self.advance_work(dt, work, moving)
            return
        while dt > 1e-9:
            if not self.assembly:
                self.start_order()
            step = min(dt, MINUTES)
            if self.assembly:
                step = min(step, self.seconds_left / 60)
            self.advance_work(step, work, moving)
            dt -= step
            if self.assembly:
                self.seconds_left -= step * 60
                if self.seconds_left < 1e-7:
                    self.deliver()

    def advance_work(self, dt, work, moving):
        r = self.r
        old = sum(self.clean)
        self.time += dt
        if self.time > 900:
            raise RuntimeError(f"{r.name} stalled after {self.log[-1]}")
        trade = FAR["sell_growth"] ** self.woken / FAR["pace"]
        manual = 0
        if work:
            # Each load needs pulses, a press, aiming and its share of a return trip.
            # A held scoop overshoots by about half of a standard 1.22-unit
            # bite. It receives the regular price inside the last-bite margin.
            size = self.stat("capacity") + 0.61 if r.held else self.stat("capacity") * 0.92
            # The hauler can collect bales on the other bank, so leave them there.
            handling = r.aim * 0.5 + (0 if self.crossing else self.walk(r.travel) / self.stat("carry_stack"))
            speed = self.stat("scoop_rate") * self.stat("pickup_count")
            volume = 60 * dt * r.active * size / (size / speed + 1.7 + handling)
            manual = volume / PLAYER_VOLUME
            self.manual += manual
            self.loads += volume / size
            if not self.crossing:
                self.delivered += volume / size
            scale = 1 + data("hub")["levels"][self.base-1].get("bonus", {}).get("sell_mult", 0)
            grade = 1 if r.held else data("patch")["cube"]["perfect_mult"]
            raw = volume * MIX * grade * self.stat("cube_value_mult")
            sale = 0 if self.crossing else raw * scale * trade
            self.manual_sold += sale
            self.credit(sale, volume * 0.11 * r.parts)
            if self.drops:
                self.credit(parts=self.drops.scoop(volume))
        # CrewRate.unit_rate and units_value, discounted for movement, pickup
        # and missed deliveries. A cleaner without a local hauler earns no sales.
        bot = ROBOTS["scoopie"]["stats"]
        mk = data("robots")["tiers"][self.tier]["mult"]
        pickup = 1 + PICKUP["amount"] if self.pickup else 1
        region = r.land / PLANET["globe"]["hub_count"]
        keep = FAR["keep"]
        for i, team in enumerate(self.fleet):
            robots = team["scoopie"]
            if not robots or moving:
                continue
            units = robots * dt * 60 * bot["scoop_rate"] * 0.35 * 0.9 * mk * pickup * r.uptime * self.studied_mult("scoopie.scoop_rate")
            away = 0
            if 0 < i <= self.woken and i != self.here:
                level = FAR["level"] + sum(self.clean[i] >= f * region for f in RULES["level_at"])
                away = dt * (keep["cells_per_min"] + keep["per_level"] * (level - 1) + keep["per_robot"] * sum(team.values()))
            addition = units / ROBOT_UNITS + away
            factor = min(1, max(0, region - self.clean[i]) / addition)
            self.clean[i] += addition * factor
            self.kept += away * factor
            self.counts["robot_bales"] += units * factor / (bot["capacity"] * mk)
            if team["haulbug"]:
                sold = units * factor * 0.75 * bot["efficiency"] * mk * trade * r.sales
                self.sold += sold
                self.credit(sold)
        self.clean[self.here] += manual
        if self.crossing:
            self.east += sum(self.clean) - old
        new = sum(self.clean) - old
        salvage = data("parts")["hex_salvage"]
        # Unmaterialized cells carry a ledger volume of 1 in SphereWork.write_cell.
        self.credit(new * (HEX["bonus_base"] + CLEAN) + HEX["bonus_per_volume"] * (new - manual + 407 * manual),
                    new * (salvage["parts"] + self.woken * salvage["per_hub"]))
        if self.r.bridge and not self.here and "bridge ready" not in self.times and self.clean[0] >= self.r.bridge:
            self.times["bridge ready"] = self.time
        if "gate" not in self.times and self.eligible() >= ceil(self.r.land * GATE):
            self.mark("gate")

    def buy(self, name, cost, *, wake=None, keep=None, story_bench=False):
        start, cash, parts = self.time, self.money, self.parts
        loads, manual, crew = self.loads, self.manual_sold, self.sold
        cubes_needed = cost.get("cubes", 0) + (keep or {}).get("cubes", 0)
        parts_needed = cost.get("parts", 0) + (keep or {}).get("parts", 0)
        self.bill = (cubes_needed, parts_needed)
        while self.money < cubes_needed or self.parts < parts_needed:
            if self.money >= cubes_needed:
                self.parts_wait += MINUTES
            elif self.parts >= parts_needed:
                self.cash_wait += MINUTES
            self.advance()
        self.bill = (0, 0)
        if story_bench and self.r.builder_tip:
            self.offer_builder(cost)
        if name in ("Base level 2", "Orbital drive"):
            # Exclude the approach and checkout. Crews can earn more in that half minute.
            self.saving.append((name, start, cash, parts, self.time - start, self.loads - loads,
                                self.manual_sold - manual, self.sold - crew))
        self.spent += cost.get("cubes", 0)
        self.spent_parts += cost.get("parts", 0)
        self.money -= cost.get("cubes", 0)
        self.parts -= cost.get("parts", 0)
        if wake is not None:
            # HubPlan awards the piece and gift on payment. In particular,
            # the drive reserve applies before another order can start.
            self.woken += 1
            gift = wake.get("gift", {})
            if "research" in gift:
                self.studied.add(gift["research"])
            self.credit(gift.get("cubes", 0), gift.get("parts", 0))
        self.advance(0.5, False)  # approach, compare, build
        self.mark(name)

    def robot(self, robot):
        cfg = data("robots")
        n = self.count(robot) - self.made.get(robot, 0)
        price = {k: round_price(ROBOTS[robot][field] * cfg[field + "_growth"] ** n)
                 for k, field in (("cubes", "cost"), ("parts", "parts"))}
        self.buy(f"{robot} {n+1}", price)
        self.fleet[self.here][robot] += 1

    def upgrade_price(self, uid):
        d = UPGRADES[uid]
        level = self.tech.get(uid, 0)
        return round_price(d["base_cost"] * d["growth"]**level if level else d.get("first_cost", d["base_cost"]))

    def upgrade(self, uid):
        # Planned levels already taken while browsing are not bought twice.
        self.plan[uid] = self.plan.get(uid, 1 if uid in self.start_tech else 0) + 1
        level = self.tech.get(uid, 0)
        if level >= self.plan[uid]:
            return
        self.buy(f"{uid} {level+1}", {"cubes": self.upgrade_price(uid)})
        self.tech[uid] = max(level + 1, self.tech.get(uid, 0))

    def improve_home(self):
        self.buy("Base level " + str(self.base + 1), data("hub")["levels"][self.base]["cost"], story_bench=True)
        self.base += 1
        self.fold()

    def rocket(self, tier):
        self.buy(f"Rocket {tier}", data("rockets")["tiers"][tier-1]["cost"], story_bench=True)
        self.counts["rocket_tier"] = tier
        self.fold()

    def bellford(self):
        if not self.r.bridge:
            return
        while self.clean[0] < self.r.bridge:
            self.advance()
        if "Bridge" not in self.times:
            self.buy("Bridge", data("bellford")["bridge"]["cost"])
        if self.r.gear:
            # Heavy debris in mixed hexes can exceed the final sweep's 5%.
            # Buy Lift II near home before heading over the bridge.
            self.upgrade("lift_strength")
        # Cross the river, then return to the yard. Travel is charged once
        # per crossing at Scoopie speed. Only work on the east counts there.
        duration = data("bellford")["river"]["offset_m"] / ROBOTS["scoopie"]["stats"]["speed"] / 60
        self.advance(duration, False, moving=True)
        self.crossing = True
        while self.east < self.r.east:
            self.advance()
        self.mark("East ready")
        self.crossing = False
        self.advance(duration, False, moving=True)
        while self.clean[0] - self.east < self.r.west:
            self.advance()
        self.mark("Both banks")

    def fleet_tip(self, chain):
        # Juno offers at most one optional purchase per town. No earning
        # detour for a tip, and leave the mandatory bills in the wallet.
        reserve = wake_cost(self.woken)
        repair = data("outposts")["repair_cost"] if "outposts" in chain else {}
        price = MK_II if self.pickup else {"cubes": round_price(PICKUP["base_cost"])}
        for key, balance in (("cubes", self.money), ("parts", self.parts)):
            if balance < reserve.get(key, 0) + repair.get(key, 0) + price.get(key, 0):
                return
        if not self.pickup:
            self.buy(PICKUP["name"], price)
            self.pickup = True
        elif not self.tier:
            self.buy("Mk II cleaners", price)
            self.tier = 1
        return True

    def station(self, i):
        hub = HUBS[i]
        # Median configured walk to Garden Row. Allow time for navigation and
        # landing on subsequent hops, including the first failed climb.
        duration = self.walk(sum(data("journey")["second"]["from_home_m"]) / 2) / 60 if i == 1 else 1
        self.advance(duration, False)
        self.here = i
        self.mark("Arrive " + hub["name"])
        self.fold()
        chain = {d["do"]: d for d in hub.get("chain", [])}
        target = chain.get("clean", {}).get("hexes", RULES["clean_hexes"])
        if self.r.manual_first:
            while self.clean[i] < min(self.r.manual_first, target):
                self.advance()
            self.mark("Start " + hub["name"])
        for building in RULES["build"]:
            self.buy(f"{building} {i+1}", RULES["yard"][building])
        self.robot("scoopie")
        if self.r.early_haul and self.r.crew >= 2:
            self.robot("haulbug")
        if self.r.manual_first < target:
            tip = self.r.fleet_tips and self.fleet[i]["haulbug"] and hub["id"] in {"gantry_works", "signal_heights", "fairground"}
            while self.clean[i] < target:
                if tip and (self.fleet_tip(chain) or floor(self.clean[i]) + 1 >= target):
                    tip = False
                self.advance()
            self.mark("Clear " + hub["name"])
        if "outposts" in chain:
            # Allow for the outpost being a separate, untouched patch.
            start = self.manual
            while self.manual - start < data("outposts")["clean_needed"]:
                self.advance()
            self.buy("Weigh Station", data("outposts")["repair_cost"])
        self.buy(hub["name"], wake_cost(self.woken), wake=hub)
        self.fold()
        if hub.get("first_rocket"):
            self.buy("First rocket", data("camp")["builds"]["shuttle"]["cost"])
            self.counts["rocket_tier"] = 1
            self.fold()
        if self.r.crew >= 2 and not self.r.early_haul:
            self.robot("haulbug")
        if self.r.crew >= 3:
            self.robot("scoopie")
        if self.r.extras:
            self.buy(f"Locker {i+1}", RULES["yard"]["locker"])
        if self.r.fabricator == hub["id"] and "Bot Fabricator" not in self.times:
            self.build_table()

    def play(self):
        if not self.r.minimum:
            for uid in ("lift_strength", "scoop_speed", "carry_stack", "compactor_pressure"):
                if uid not in self.tech:
                    self.upgrade(uid)
        while sum(map(floor, self.clean)) < 3:
            self.advance()
        self.fold()
        self.robot("scoopie")
        self.fold()
        until = next(c[1] for c in PLANS if c[0] == "since_first_robot") / 60
        target = next(c[2] for c in PLANS if c[0] == "stat" and c[1] == "hexes_cleaned")
        while sum(self.clean) < target or self.time < self.times["Scoopie"] + until:
            self.advance()
        self.robot("haulbug")
        while sum(self.clean) < CREW_HEXES:
            self.advance()
        self.fold()
        self.fold()
        if self.r.repair_first:
            self.bellford()
        self.improve_home()
        if not self.r.minimum:
            for uid in ("multi_lock", "compartment_size", "scoop_speed"):
                self.upgrade(uid)
        if not self.r.repair_first:
            self.bellford()
        if self.r.gear:
            for uid in ("compartment_size", "carry_stack", "multi_lock"):
                self.upgrade(uid)
        self.station(1)
        if self.r.gear:
            for uid in ("compartment_size", "compactor_pressure", "tread_speed"):
                self.upgrade(uid)
        self.station(2)
        self.buy("Tower II", data("signal_tower")["tiers"][1]["cost"], story_bench=True)
        self.fold()
        self.owned.add("Tower 2")
        if "Research Desk" not in self.owned:
            self.buy("Research Desk", data("workbench")["tiers"][2]["cost"], story_bench=True)
            self.owned.add("Research Desk")
        if not self.counts["research_done"] and not self.queue:
            project = STUDIES["scoop_beam"]
            self.buy("Scoop Beam", {"cubes": project["cost"]}, story_bench=True)
            self.start_study("scoop_beam")
        while not self.counts["research_done"]:
            self.advance()
        self.fold()
        self.rocket(2)
        self.improve_home()
        if self.r.gear:
            for uid in ("compartment_size", "carry_stack", "scoop_speed"):
                self.upgrade(uid)
        self.station(3)
        if self.r.minimum:
            # Once the objectives end, the goal card explicitly asks for
            # Lift Strength and five upgrades. Take only the cheapest two remaining.
            for uid in ("lift_strength", "carry_stack", "compactor_pressure"):
                self.upgrade(uid)
            self.fold()
        self.improve_home()
        if self.r.gear:
            for uid in ("compartment_size", "compactor_pressure"):
                self.upgrade(uid)
        self.station(4)
        self.rocket(3)
        self.improve_home()
        if self.r.gear:
            for uid in ("compartment_size", "carry_stack"):
                self.upgrade(uid)
        self.station(5)
        while self.eligible() < ceil(by_id(GOALS)["pct_17"]["target"] * self.r.land):
            self.advance()
        self.fold()
        if not self.tier:
            self.buy("Mk II cleaners", MK_II)
            self.tier = 1
        self.fold()
        while self.eligible() < ceil(GATE * self.r.land):
            self.advance()
            self.fold()
        self.buy("Orbital drive", DRIVE["cost"])
        if self.woken != len(HUBS) - 1 or any(team["scoopie"] < 1 for team in self.fleet):
            raise RuntimeError(f"{self.r.name}: departure without all staffed bases")
        if self.eligible() < ceil(GATE * self.r.land) or min(self.parts, self.money) < 0:
            raise RuntimeError(f"{self.r.name}: cleanup or departure budget incomplete")
        return self


def verify_pacing(times):
    """Check the first hire and survey independently of the time spent paying for Mk V."""
    first = times["Scoopie"]
    gate = times["gate"]
    drive = times["Orbital drive"]
    if not (20 <= first <= 30 and 210 <= gate <= 300 and gate <= drive):
        raise ValueError(f"regular route outside targets: Scoopie {first:.2f}m (20–30), "
                         f"{GATE:.0%} survey {gate:.2f}m (210–300), Mk V purchase {drive:.2f}m "
                         f"({drive - gate:+.2f}m from survey)")


def compare_part_drops(direct, samples):
    def measures(run):
        # First entry in the savings ledger is the Workshop, before saving.
        _, _, _, parts, wait, *_ = run.saving[0]
        return (run.drops.paid if run.drops else 0, run.times["haulbug 1"], floor(parts), wait,
                run.times["Base level 2"], run.times["gate"], run.times["Orbital drive"])

    def row(label, values):
        paid, haul, parts, wait, workshop, gate, drive = values
        print(f"{label:9} {paid:10,d} {haul:7.1f} {parts:10,d} {wait:8.2f} {workshop:10.1f} {gate:7.1f} {drive:7.1f}")

    print(f"\nDirect route with metal and electronics drops after the first hire. {samples} Python seeds starting at 0.")
    print(f"Roll once per {PartDrops.BITE:g} units scooped by hand. Weighted junk mix gives a {PartDrops.chance:.3%} chance per roll.")
    print("Rolls are independent and use configured rarity payouts. Opening and base salvage rules stay fixed.")
    print("Drop Parts cover the full route, excluding digging and crew pickups.")
    print("Wallet shows whole Parts when saving for the Workshop starts. Wait ends when both costs are covered.")
    print("Times are active minutes. Each column uses its own nearest-rank percentiles.")
    print("          Drop Parts    Haul     Wallet     Wait   Workshop    Gate    Mk V")
    row("No drops", measures(Run(direct).play()))

    def percentiles(route, measure):
        trials = [measure(Run(route, drop_seed=i).play()) for i in range(samples)]
        columns = [sorted(values) for values in zip(*trials)]
        for p in (10, 50, 90):
            yield f"p{p}", [column[ceil(samples * p / 100) - 1] for column in columns]

    for label, values in percentiles(direct, measures):
        row(label, values)

    def delivery(run):
        table = run.times["Bot Fabricator"]
        first = run.times["First delivery"]
        return (table, run.times["First automatic payment"], first, first - table,
                run.times["gate"], run.times["Orbital drive"])

    print("\nGantry Works. Buy the table at its price or wait for the first protected order budget.")
    print("Budget     Drops       Table  Payment  Delivery    Wait    Gate    Mk V")
    for funded in (False, True):
        route = replace(direct, fabricator=FAB["unlock_site"], fund_first_order=funded)
        budget = "Funded" if funded else "Table"
        for label, values in [("No drops", delivery(Run(route).play())), *percentiles(route, delivery)]:
            table, payment, first, wait, gate, drive = values
            print(f"{budget:10} {label:9} {table:7.1f} {payment:8.1f} {first:9.1f} {wait:7.1f} {gate:7.1f} {drive:7.1f}")


STYLES = {
    "typical": {"browse": 3},
    "looks rarely": {"browse": 5},
    "never browses": {},
    "spends freely": {"browse": 2, "share": 0.4},
    "fast, focused": {"aim": 8, "boost": 0.8, "explore": 5, "active": 0.8, "browse": 3},
    "slow explorer": {"aim": 16, "boost": 0.2, "explore": 10, "active": 0.52, "browse": 3},
    "low salvage": {"parts": 0.65, "browse": 3},
}


def show_gaps(direct, trace=False):
    """Quiet time is the wait between two ledger rows. Rows are purchases, arrivals and map goals."""
    for name, changes in STYLES.items():
        run = Run(replace(direct, name=name, **changes)).play()
        gaps = [(b[0] - a[0], a[0], a[1], b[1]) for a, b in zip(run.log, run.log[1:])]
        quiet = [g for g in gaps if g[0] > 6]
        print(f"\n{name}: drive at {run.times['Orbital drive']:.1f}m, longest gap {max(gaps)[0]:.1f}m, "
              f"{len(quiet)} over 6m, {len(run.log)} rows")
        if trace:
            for t, event, pct, money, parts in run.log:
                print(f"  {t:5.1f}m {event:26} {pct:5.2f}% {floor(money):9,} cubes {floor(parts):5,} Parts")
        for wait, start, a, b in quiet:
            print(f"  {start:5.1f} to {start + wait:5.1f}m  {wait:4.1f}m  {a} to {b}")


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--trace", action="store_true", help="show the direct ledger and compare Workshop and drive costs")
    parser.add_argument("--gaps", action="store_true",
                        help="list every quiet stretch over 6 minutes from the first robot to the drive for several play styles")
    parser.add_argument("--data", type=Path, help="read another data folder, to compare prices with the same model")
    parser.add_argument("--cells", type=int, default=LAND, help="qualifying land cells from SiteManager.planet_counts().y")
    parser.add_argument("--part-drop-runs", type=int, metavar="N",
                        help="compare N seeded routes with and without the Fabricator using extra Parts from manual metal and electronics pickups")
    parser.add_argument("--verify-opening", type=Path, metavar="GUT_LOG",
                        help="check the opening anchors and regular 15%% projection")
    parser.add_argument("--pre-reward", type=Path, nargs="+", metavar="WALK_LOG",
                        help="reprice only old full walks recorded before the first Perfect paid at power")
    args = parser.parse_args()
    if args.cells < 1000:
        parser.error("--cells must describe the land around all Verdance yards")
    if args.part_drop_runs is not None and args.part_drop_runs < 1:
        parser.error("--part-drop-runs must be positive")
    try:
        if args.verify_opening:
            verify_openings(args.verify_opening)
        for path in args.pre_reward or []:
            replay_pre_reward(path)
    except (OSError, ValueError) as error:
        parser.error(str(error))
    direct = Route(land=args.cells)
    # Short 1× input walks take the nearest piles and know where the bench
    # is. Apply the same travel assumptions to both first purchases.
    short = dict(aim=2, explore=1, travel=20, boost=0.8, active=0.9, early_haul=True, fleet_tips=True)
    routes = {"direct": {}, "one arm": {"fabricator": FAB["unlock_site"]},
              "funded arm": {"fabricator": FAB["unlock_site"], "fund_first_order": True},
              "Juno at bench": {"builder_tip": True, "early_haul": True, "fleet_tips": True},
              "arm at Signal": {"fabricator": "signal_heights"},
              "one arm + tips": {"fabricator": FAB["unlock_site"], "early_haul": True, "fleet_tips": True},
              "no perk": {"opening": "standard"}, "carry first": {"opening": "carry_stack"},
              "chest first": {"opening": "chest_first"}, "speed first": {"opening": "scoop_speed_first"},
              "held chest": {"opening": "chest_held"}, "held scoop": {"opening": "scoop_speed_held"},
              "held all sold": {"opening": "scoop_speed_sold_held"},
              "short chest": dict(short, opening="chest_first"), "short speed": dict(short, opening="scoop_speed_first"),
              "bridge first": {"repair_first": True}, "no banks": {"bridge": 0},
              "half banks": {"bridge": 8, "west": 16, "east": 5}, "near bridge": {"east_overlap": 1},
              "required only": {"gear": False, "minimum": True, "crew": 1, "opening": "standard"},
              "crew first": {"manual_first": 0},
              "two manual": {"manual_first": 2},
              "four manual": {"manual_first": 4},
              "old minimum": {"manual_first": 4, "gear": False, "minimum": True, "crew": 1, "opening": "standard"},
              "old workshop": {"manual_first": 4, "gear": False},
              "no more gear": {"gear": False}, "no boost": {"boost": 0}, "boost": {"boost": 0.85},
              "low salvage": {"parts": 0.65}, "extra salvage": {"parts": 1.25}, "one cleaner": {"crew": 1}, "three per yard": {"crew": 3},
              "early haulers": {"early_haul": True}, "fleet tips": {"early_haul": True, "fleet_tips": True},
              "generator": {"opening": "detour"},
              "nearby start": {"first_travel": 20}, "five lockers": {"extras": True},
              "slow hauling": {"sales": 0.55}, "larger map": {"land": 10000},
              "focused": {"aim": 8, "boost": 0.8, "explore": 5, "active": 0.8},
              "exploring": {"aim": 16, "boost": 0.2, "explore": 10, "active": 0.52, "extras": True}}
    print(f"Estimated active minutes. {direct.land:,} eligible land cells, {ceil(GATE * direct.land):,} at {GATE:.0%}.")
    print(f"West {direct.bridge} to open repairs, then {direct.west} west and {direct.east} east. East overlap {EAST_SHARE:.0%}.")
    print("Direct buys Bale Pressure after two sales. Chest first and speed first press the first block in place.")
    if args.trace:
        print("Opening              dumps  at Juno   made  sold    trips     work     first hire balance")
        for name, a in OPENINGS.items():
            print(f"{name:21} {a.dumps:4} {a.juno:8} {a.loads-a.dumps:6} {a.sold:5} {a.trips(name):8} {a.work:7}s "
                  f"{a.cubes:9.1f} cubes {a.parts:3} Parts")
    if args.gaps:
        show_gaps(direct, args.trace)
        return
    print("Route           first  haul   ready bridge  east  banks  yard2  yard3  yard4  yard5  yard6  gate  depart   Parts-only  cash-only  longest gap")
    for name, changes in routes.items():
        run = Run(replace(direct, name=name, **changes)).play()
        if args.verify_opening and name == "direct" and args.cells == LAND:
            try:
                verify_pacing(run.times)
            except ValueError as error:
                parser.error(str(error))
        checkpoints = ["Scoopie", "haulbug 1", "bridge ready", "Bridge", "East ready", "Both banks"] + [h["name"] for h in HUBS[1:]] + ["gate", "Orbital drive"]
        print(f"{name:15}", *(f"{run.times.get(c, 0):5.1f}" for c in checkpoints),
              f"   {run.parts_wait:6.1f}     {run.cash_wait:6.1f}      {run.longest[0]:4.1f} {run.longest[1]}")
        if run.r.builder_tip and "Bot Fabricator" not in run.times:
            print("  No spare funds during a story bench visit")
        if "Bot Fabricator" in run.times:
            table = run.times["Bot Fabricator"]
            paid = run.times.get("First automatic payment")
            delivered = run.times.get("First delivery")
            if delivered is None:
                print(f"  Table at {table:.1f}m, no delivery before departure")
            else:
                print(f"  Table at {table:.1f}m, paid at {paid:.1f}m, first delivery at {delivered:.1f}m "
                      f"({delivered - table:.1f}m after purchase), built {run.made}")
        if args.trace and name in ("direct", "one arm", "funded arm", "Juno at bench"):
            for t, event, pct, money, parts in run.log:
                print(f"  {t:5.1f}m {event:26} {pct:5.2f}% {floor(money):9,} cubes {floor(parts):5,} Parts")
            print(f"  After first hire: {run.manual:.0f} manual clears, {run.kept:.0f} by keepers, "
                  f"{run.manual_sold:,.0f} manual and {run.sold:,.0f} robot sales, "
                  f"{run.spent:,} cubes and {run.spent_parts:,} Parts spent.")
        if args.trace and name in ("direct", "one arm", "one arm + tips", "no more gear", "required only"):
            lag = run.times["Orbital drive"] - run.times["gate"]
            print(f"  {GATE:.0%} survey to Mk V purchase: {lag:.2f}m including checkout")
            for purchase, start, cash, parts, wait, loads, manual, crew in run.saving:
                item = "Workshop" if purchase == "Base level 2" else "Mk V"
                print(f"  {item} at {start:.1f}m | cubes {floor(cash):,} | Parts {floor(parts):,}"
                      f" | {wait:.2f}m to afford | {loads:.0f} loads | sales {manual:,.0f} manual, {crew:,.0f} crew")
    if args.part_drop_runs:
        compare_part_drops(direct, args.part_drop_runs)


if __name__ == "__main__":
    main()
