class_name HaulLuck
extends RefCounted
## The first Haul Bug's Parts come from luck: 3 of 23 opening walks waited 4 to 10 minutes for them
## (23 Dec 2026). While its card is short of Parts, bad luck has a floor: `first_s` after the card
## first came up short, the next metal or electronics Lumi scoops holds a find of at least `least`,
## and again every `again_s` until the price is covered. A lucky player never meets it.
## Knobs: data/parts.json "haul_luck". Numbers: tools/haul_luck_sim.gd.

const SINCE := "haul_short_at"  # flags: play time from which the wait is counted; kept in the save

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.parts.get("haul_luck", {"first_s": 130.0, "again_s": 50.0, "least": 2})
	return _cfg


## Whether the card asks for the first Haul Bug and only its Parts, or its Parts too, are missing.
static func short_of_parts(world: Node) -> bool:
	if world == null or not Research.robot_unlocked("haulbug"):
		return false
	var fleet := world.get("fleet") as Fleet
	var ob := world.get("objectives") as Objectives
	if fleet == null or ob == null or fleet.count("haulbug") > 0 or GameState.can_afford("parts", fleet.build_parts("haulbug")):
		return false
	var task := ob.current()
	return task.get("id") in ["hex10", "haul"] and not task.has("_bay_order")


## Called for each piece that could hold a find. True when this one must.
static func owed(short: bool, now: float) -> bool:
	if not short:
		GameState.flags.erase(SINCE)
		return false
	if not GameState.flags.has(SINCE):
		GameState.flags[SINCE] = now
	return now - float(GameState.flags[SINCE]) >= float(cfg()["first_s"])


static func paid(now: float) -> void:
	GameState.flags[SINCE] = now - float(cfg()["first_s"]) + float(cfg()["again_s"])


## The rarity a find has at least when it is owed.
static func least() -> int:
	return int(cfg()["least"])
