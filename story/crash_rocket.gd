class_name CrashRocket
extends RefCounted
## [flow] The first rocket's failed flight and its wreck (Lucas, 8 Dec; data/crash_rocket.json).
## The rocket built from Bellford's Parts stands on the home pad. Its first flight is the card's
## crash step (data/objectives.json hub_fly_2, "crash": the hub order it comes down at): E at the
## rocket launches it straight at that base (no list), the climb stalls (HubHop.crash) and it comes
## down hard on Garden Row's pad as a wreck (ShipModel.COND_WRECK). The wreck cannot fly. Waking
## Garden Row gives its repair parts (flag rocket_piece_repair); E at the wreck then patches it
## (repair_cost; flag rocket_repaired, COND_PATCHED) and it hops between the towns from then on.
## Every rocket piece found since (flags rocket_piece_<id>) shows fitted on the hull (look()).
## Flags (GameState.flags, saved): rocket_crashed, rocket_repaired.

const PATH: String = "res://data/crash_rocket.json"
const FLAG_CRASHED: String = "rocket_crashed"
const FLAG_REPAIRED: String = "rocket_repaired"

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


## The card's current step when it is the crash flight (has "crash"), else {}.
static func crash_step(world: Node) -> Dictionary:
	var ob: Variant = world.get("objectives") if world else null
	if not (ob is Objectives):
		return {}
	var d: Dictionary = (ob as Objectives).current()
	return d if d.has("crash") else {}


## Whether the next flight is the one that fails: the card asks for it, and it has not happened.
static func pending(world: Node) -> bool:
	return not bool(GameState.flags.get(FLAG_CRASHED, false)) and not crash_step(world).is_empty()


## Whether the rocket is a wreck that cannot fly.
static func wrecked() -> bool:
	return bool(GameState.flags.get(FLAG_CRASHED, false)) and not bool(GameState.flags.get(FLAG_REPAIRED, false))


static func repair_cost() -> Dictionary:
	return (cfg().get("repair_cost", {"parts": 60}) as Dictionary).duplicate()


## Whether Lumi has what the patch needs (the repair parts from Garden Row's wake).
static func parts_found() -> bool:
	return bool(GameState.flags.get(str(cfg().get("needs_flag", "rocket_piece_repair")), false))


## Why the wreck cannot be patched now ("" when it can).
static func repair_blocker() -> String:
	if not wrecked():
		return ""
	if not parts_found():
		return TranslationServer.translate("Wake Garden Row first. Its sheds hold repair parts.")
	if not GameState.can_afford_all(repair_cost()):
		return TranslationServer.translate("Not enough to patch the rocket yet: %s") % Outposts.cost_text(repair_cost())
	return ""


## Patches the wreck. True when it is done now.
static func repair() -> bool:
	if repair_blocker() != "":
		return false
	GameState.spend_all(repair_cost())
	GameState.flags["rocket_repaired"] = true  # FLAG_REPAIRED (by name: the goal audit reads it)
	GameState.inc_stat("rocket_repaired")
	print("[crash] the rocket is patched")
	return true


## The site index the crash flight comes down at (-1 without a hub plan).
static func crash_site(planet_id: String) -> int:
	var order: int = int(cfg().get("crash_order", 2))
	for e: Variant in HubPlan.entries(planet_id):
		if e is Dictionary and int((e as Dictionary).get("order", -1)) == order:
			return int((e as Dictionary).get("site", -1))
	return -1


## The ship's look now: [fitted pieces, condition]. Pieces show as their flags are set (thrusters,
## once built, and every town's piece); the hull is a wreck after the crash, patched after the repair.
static func look() -> Array:
	var fitted := PackedStringArray()
	for id: String in ShipModel.PIECES:
		if bool(GameState.flags.get("rocket_piece_" + id, false)):
			fitted.append(id)
	var cond: int = ShipModel.COND_SOUND
	if wrecked():
		cond = ShipModel.COND_WRECK
	elif bool(GameState.flags.get(FLAG_REPAIRED, false)):
		cond = ShipModel.COND_PATCHED
	return [fitted, cond]


## Puts the look on a ship when it differs (rebuilds it; cheap enough once in a while).
static func dress(ship: ShipModel, tier: int) -> bool:
	if ship == null:
		return false
	var lk: Array = look()
	var fitted: PackedStringArray = lk[0]
	if ship.tier == tier and ship.condition == int(lk[1]) and ship.pieces == fitted:
		return false
	ship.set_look(tier, fitted, int(lk[1]))
	return true
