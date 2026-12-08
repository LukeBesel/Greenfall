class_name PlanetRobots
extends RefCounted
## [planets] Robots made for one planet each, and the Keeper that stays behind on a planet the
## player has left. Verdance's crew (Scoopie, Haul Bug, Skimmer...) is built from the Blender
## parts in RobotVisual; these are procedural bodies, one script each under robots/kinds/, in the
## same family: a pale shell, the type's own accent, dark mechanics, a visor with two eyes, a
## glow ring that lights the ground under it.
##
## A body script is a RefCounted with
##   static func build(v: RobotVisual) -> void            builds under v._body for v.look
##   static func animate(v: RobotVisual, speed: float, working: bool, delta: float) -> void
## build() uses RobotVisual's helpers (_mi, _node, _rod, _wheel, _hero-like materials) and fills
## the nodes RobotVisual's generic animate() already moves: _wheels (spin), _head (glance),
## _eye (blink), _arm (work swing), _floaters, _rings. Its own animate() adds the type's signature
## motion (a drum turning, a blade lowering, a grab opening) on top.
##
## Which planet builds which type: data/robots.json "planet". On every other planet the workbench
## leaves the type out, unless robots of it are already in the fleet.

const BODIES: Dictionary = {
	"frost_plow": "res://robots/kinds/frost_plow.gd",
	"sand_sifter": "res://robots/kinds/sand_sifter.gd",
	"dredger": "res://robots/kinds/dredger.gd",
	"scrap_cutter": "res://robots/kinds/scrap_cutter.gd",
	"keeper": "res://robots/kinds/keeper.gd",
}

## Types whose body floats on water (bobs, holds its height): RobotVisual.floats.
const FLOATS: Array[String] = ["dredger"]

## The robot that stays behind. Not a workbench type: progression posts one at each base of a
## planet the player leaves (see docs/ROBOTS_LATER_PLANETS.md).
const KEEPER := "keeper"

static var _cache: Dictionary = {}


## The body script for `type_id`, or null when RobotVisual's own models build it.
static func body(type_id: String) -> Script:
	if not BODIES.has(type_id):
		return null
	if not _cache.has(type_id):
		var path: String = BODIES[type_id]
		_cache[type_id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[type_id]


static func floats(type_id: String) -> bool:
	return type_id in FLOATS


## The planet a type is made for ("" = every planet).
static func planet_of(type_id: String) -> String:
	return str(Economy.robots.get(type_id, {}).get("planet", ""))


## Every workbench type made for `planet_id`.
static func types_for(planet_id: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in Economy.robot_order:
		if planet_of(id) == planet_id:
			out.append(id)
	return out


## The planet the player stands on (Verdance before any globe is up).
static func here() -> String:
	return PlanetCfg.current if PlanetCfg.current != "" else "verdance"


## May the workbench here offer `type_id`? Types without a planet: always. A planet's own type:
## on that planet, or anywhere once robots of it are in the fleet (`owned` > 0).
static func allowed_here(type_id: String, owned: int = 0, planet_id: String = "") -> bool:
	var p: String = planet_of(type_id)
	if p == "" or owned > 0:
		return true
	return p == (planet_id if planet_id != "" else here())
