#!/usr/bin/env python3
"""Check Verdance's opening purchases from JSON, with zero carry-in funds."""
import json
from pathlib import Path


def load(name):
    path = Path(__file__).resolve().parents[1] / "data" / f"{name}.json"
    return json.loads(path.read_text(encoding="utf-8"))


def require(condition, message):
    if not condition:
        raise SystemExit(f"FAIL  {message}")


steps = load("objectives")["objectives"]
by_id = {step["id"]: step for step in steps}
chest = next(u for u in load("upgrades")["upgrades"] if u["id"] == "compartment_size")
require(by_id["compartment"]["key"] == chest["id"], "First credit targets Chest Size I.")
require(chest["tab"] == "patch" and chest.get("min_base_level", 1) <= 1
        and not any(chest.get(k) for k in ("requires", "requires_research", "requires_station")),
        "Chest Size I must be available at the starting bench.")

# Pace.dump_value and the top-up in Pace._finish_dump, for exact full loads.
patch = load("patch")
stats = patch["stats"]
home = load("homeward")["planets"][0]
pace = home.get("far_hub", {}).get("pace", load("hub")["far_hub"]["pace"])
rate = stats["capacity"] * stats["cube_value_mult"] * patch["dump"]["mult"] / pace
for junk in load("junk")["types"]:
    sale = rate * junk["value"]
    require(sale > 0, f"{junk['id']} cannot earn cubes at the bin.")
    credit = max(0, chest["base_cost"] - sale)
    print(f"{junk['id']:12} {sale:7.4f} sale + {credit:7.4f} first credit")

bay = load("workbench")["tiers"][1]
scoopie = next(bot for bot in load("robots")["types"] if bot["id"] == "scoopie")
kit = bay.get("grants", {})
require(kit.get("parts", 0) >= scoopie["parts"],
        "Bot Bay must supply enough Parts for the first Scoopie.")
gap = max(0, scoopie["cost"] - kit.get("cubes", 0))
require(gap == 0, f"First Scoopie still needs {gap:g} cubes after the Bot Bay kit.")
print(f"Bot Bay      {kit['cubes']:g} cubes + {kit['parts']:g} Parts cover the first Scoopie")

garden = next(h for h in load("planets")["verdance"]["hubs"] if h["id"] == "garden_row")
rocket = load("camp")["builds"]["shuttle"]
step = by_id["shuttle"]
require(garden.get("first_rocket") and garden["order"] == step["far_pad"] == 2
        and rocket["far_pad"] and step["sets_flag"] == rocket["requires_flag"]
        and steps.index(step) == steps.index(by_id["hub_wake_2"]) + 1,
        "Garden Row must unlock its launch pad immediately after waking.")
for currency, price in rocket["cost"].items():
    require(currency in ("cubes", "parts"), f"Unexpected rocket cost in {currency}.")
    gift = garden.get("gift", {}).get(currency, 0)
    require(gift >= price, f"Garden Row grants {gift:g} {currency} but the rocket needs {price:g}.")
    print(f"Garden Row   {gift:g} {currency} - {price:g} rocket = {gift - price:g} left")
print("PASS  Opening economy")
