class_name SphereRobotKinds
extends RefCounted
## [orbC] How each robot type moves on a round planet. Every type is a SphereBot (kinematic, on
## SphereSurface.ground, steering through SphereSteer: seek, separation, keep-right avoidance,
## turn, arrive); the profile sets how it carves: speed from the type's stat (data/robots.json,
## research multipliers included, so the flat game's numbers hold), turn rate, footprint, how much
## it leans onto the terrain (wheeled bodies follow the slope, hover bodies stay upright) and how
## far its hover rides.

const PROFILES: Dictionary = {
	# turn rad/s, body radius m, tilt (0 radial .. 1 on the terrain normal), hover m
	"finder": {"turn": 3.6, "body": 0.35, "tilt": 0.8, "hover": 0.0},
	"scoopie": {"turn": 3.6, "body": 0.35, "tilt": 0.8, "hover": 0.0},   # little tracked digger
	"haulbug": {"turn": 2.4, "body": 0.45, "tilt": 0.9, "hover": 0.0},   # wheeled carrier: wide turns
	"seedling": {"turn": 4.2, "body": 0.35, "tilt": 0.6, "hover": 0.0},  # nimble walker
	"drip": {"turn": 3.4, "body": 0.35, "tilt": 0.5, "hover": 0.08},     # hover tank
	"skimmer": {"turn": 2.0, "body": 0.45, "tilt": 0.2, "hover": 0.12},  # floats, drifts round corners
	"multibot": {"turn": 3.0, "body": 0.45, "tilt": 0.7, "hover": 0.0},
	# [planets] One robot per later planet (robots/kinds/, data/robots.json "planet").
	"frost_plow": {"turn": 1.8, "body": 0.6, "tilt": 0.95, "hover": 0.0},   # Rime: low, wide, on tracks; slow, steady turns
	"sand_sifter": {"turn": 2.6, "body": 0.55, "tilt": 0.85, "hover": 0.0}, # Ochre: soft tyres ride the dunes
	"dredger": {"turn": 1.6, "body": 0.6, "tilt": 0.15, "hover": 0.14},     # Tidewell: a float, slow to swing round
	"scrap_cutter": {"turn": 1.5, "body": 0.65, "tilt": 0.95, "hover": 0.0},# Anvil: heavy tracks, the slowest turner
	"keeper": {"turn": 1.2, "body": 0.45, "tilt": 0.3, "hover": 0.0},       # stays at a base the player has left
}


## Robots stand on the height of the land. A lake's surface lies SphereWater.BELOW_LAND under that,
## so a floating one comes down to it: its pontoons draw a few centimetres, its air cushion none.
const AFLOAT: Array[String] = ["skimmer", "dredger"]
const DRAUGHT_M: float = 0.03
const DREDGER_DRAUGHT_M: float = 0.05  # its keel lies 9 cm under its middle: afloat to the bottom paint
const CUSHION_M: float = 0.01
const SETTLE_M_S: float = 0.25


## Moves `bot` toward the height it rides at here; at once when delta is 0.
static func float_on(bot: SphereBot, on_water: bool, delta: float) -> void:
	var lit: bool = bot.visual is RobotVisual and (bot.visual as RobotVisual).hover
	var dredger: bool = bot.visual is RobotVisual and (bot.visual as RobotVisual).type_id == "dredger"
	var to: float = float(PROFILES["dredger"]["hover"]) if dredger else (0.06 if lit else 0.0)
	if on_water:
		to = (CUSHION_M if lit else -(DREDGER_DRAUGHT_M if dredger else DRAUGHT_M)) - SphereWater.BELOW_LAND
	bot.hover = to if delta <= 0.0 else move_toward(bot.hover, to, SETTLE_M_S * delta)


static func profile(type_id: String) -> Dictionary:
	return PROFILES.get(type_id, PROFILES["scoopie"])


## Older saves did not store the job chosen at the Bot Bay. An empty Multibot
## returning from the scale still has a delivery in its log.
static func saved_role(r: Dictionary) -> String:
	var assigned := str(r.get("role", ""))
	if assigned == "" and r.get("type", "") == "multibot":
		var loaded := r.get("carry", []) is Array and not (r.get("carry", []) as Array).is_empty()
		var history: Dictionary = r.get("log", {})
		if loaded or (float(history.get("hauled", 0.0)) > 0.0 and float(history.get("junk", 0.0)) == 0.0):
			assigned = "haul"
	return role_of(str(r.get("type", "")), assigned)


## The jobs a Multibot can have, in the order a press in the Command view steps through them.
const JOBS: Array[String] = ["clean", "haul", "plant", "water"]


static func role_of(type_id: String, assigned: String = "") -> String:
	var r: String = str(Economy.robots.get(type_id, {}).get("role", "clean"))
	if r == "any":
		return assigned if assigned in JOBS else "clean"
	return r


## [g11] The fastest each type drives on screen. Lumi walks 4.6 m/s; with Mk tiers and Drive Motors
## the speed stat of a Haul Bug goes from 3.6 to 14 (Mk IV) and on to 40 m/s, a Scoopie's from 1.6
## to 18: a crew racing about, not a calm one. Past its top a robot drives no faster; a Haul Bug
## carries that much more instead (load_mult, up to LOAD_CAP).
const CALM_TOP: Dictionary = {"haulbug": 6.0}
const CALM_TOP_OTHER: float = 3.4


static func top_speed(type_id: String) -> float:
	return float(CALM_TOP.get(type_id, CALM_TOP_OTHER))


## The speed stat as upgraded (data/robots.json, tiers and research included).
static func stat_speed(type_id: String, tier: int, levels: Variant = null) -> float:
	var v: float = Economy.robot_stat(type_id, "speed", tier, 0.0, levels)
	return v if v > 0.0 else 1.6


## Ground speed in m/s: the type's speed stat for the tier, up to its calm top speed.
static func speed(type_id: String, tier: int, levels: Variant = null) -> float:
	return minf(stat_speed(type_id, tier, levels), top_speed(type_id))


## [audit] Speed past the top speed turns into load only up to this much: uncapped, a maxed Mk IV
## carried 73 bales a trip (more than ten Scoopies press) and more haulers were pointless.
const LOAD_CAP: float = 2.0


## How much more a Haul Bug carries for the speed it has past its top speed (1 below it,
## LOAD_CAP at most).
static func load_mult(type_id: String, tier: int, levels: Variant = null) -> float:
	return clampf(stat_speed(type_id, tier, levels) / top_speed(type_id), 1.0, LOAD_CAP)


## Both the driver and the Bot Bay use whole fork slots after the road speed cap.
## The Bay can quote the next level without applying an upgrade to the live fleet.
static func bale_limit(type_id: String, tier: int, levels: Variant = null) -> int:
	var fork := Economy.robot_stat(type_id, "carry", tier, 0.0, levels)
	return maxi(1, int(fork * load_mult(type_id, tier, levels)))


## Sets a SphereBot up to move like `type_id`.
static func apply(bot: SphereBot, type_id: String, tier: int) -> void:
	var p: Dictionary = profile(type_id)
	bot.speed = speed(type_id, tier)
	bot.turn_rate = float(p["turn"])
	bot.body_radius = float(p["body"])
	bot.tilt = float(p["tilt"])
	if bot.visual == null:
		bot.hover = float(p["hover"])
	bot.stop_m = 0.5
