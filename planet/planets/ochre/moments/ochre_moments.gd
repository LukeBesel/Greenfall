class_name OchreMoments
extends Node3D
## Ochre's side moments (docs/planets/OCHRE.md "Side moments"): small places to play at between the
## bases' work and 100%. They open when all eight bases are awake, or with the next planet. Three of them
## are steps between the lamp roads (gates, organ, mirrors). Each is an OchreMoment in its own script, listed in ALL.
##
## The card can ask for one with a goal in route.json: {"type": "stat", "key": "ochre_m_<id>",
## "trail": "moment", "moment": "<id>", "from": <base>}. OchreLampLine hands those on to here.
## Saved: GameState.flags[STATE] = {id: {..}}, each moment's own dictionary.
## Dev: --ochre-moment=<id> (tools/ochre_moment_preview.gd).

const STATE: String = "ochre_moments"
const OPEN: String = "ochre_moments_open"
const DIR: String = "res://planet/planets/ochre/moments/"
const ALL: Array[String] = ["mirrors", "gates", "organ", "photos", "camps", "bells"]
const BUILD_M: float = 420.0
const FREE_M: float = 620.0
const TICK_S: float = 0.3

var land: OchreHinter
var world: Node
var moments: Dictionary = {}  # id -> OchreMoment

var _t: float = 0.0
var _sites: OrbitSites


func _init() -> void:
	name = "OchreMoments"


func setup(p_land: OchreHinter, p_world: Node) -> void:
	land = p_land
	world = p_world
	for id: String in ALL:
		var path: String = DIR + "ochre_moment_%s.gd" % id
		if not ResourceLoader.exists(path):
			continue
		var m: OchreMoment = (load(path) as GDScript).new()
		m.name = id.capitalize().replace(" ", "")
		m.id = id
		m.all = self
		moments[id] = m
		add_child(m)


## Open once, open for good: a base built over clean ground later does not take the moments away.
static func open() -> bool:
	if GameState.flags.get(OPEN, false):
		return true
	var k: int = Homeward.planet_index("ochre")
	if k > 0 and Homeward.current_planet() == k and (HubPlan.restored_main("ochre") >= HubPlan.main_total("ochre") or Homeward.leave_ready(k)):
		GameState.flags[OPEN] = true
		return true
	return false


func sites() -> OrbitSites:
	if _sites == null or not is_instance_valid(_sites):
		_sites = OrbitSites.of(world)
	return _sites


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or land == null or not land.is_planned() or not is_instance_valid(land.focus) or not land.focus.is_inside_tree():
		return
	_t = TICK_S
	var s: OrbitSites = sites()
	if s == null or s.sm == null:
		return
	var pos: Vector3 = land.focus.global_position
	var on: bool = open()
	for id: String in moments:
		var m: OchreMoment = moments[id]
		if not m.planned:
			m.planned = true
			m.plan()
		if not on:
			continue
		var d: float = m.distance_m(pos)
		if not m.built and d < BUILD_M and m.can_build():
			m.built = true
			m.build()
		elif m.built and d > FREE_M:
			m.clear()
			m.built = false
		if m.built:
			m.tend(pos)


# --- What the card asks (OchreLampLine hands "trail": "moment" goals on) ----------------------------

func of(def: Dictionary) -> OchreMoment:
	return moments.get(str(def.get("moment", "")))


## The base to fly to first (-1: Lumi can walk from where he is).
func trail_site(def: Dictionary) -> int:
	var m: OchreMoment = of(def)
	var s: OrbitSites = sites()
	if m == null or s == null or not s.rocket_unlocked():
		return -1
	var pos: Vector3 = land.focus.global_position
	var at: Variant = m.target()
	if at is Vector3 and (at as Vector3).distance_to(pos) < 700.0:
		return -1
	var to: int = m.base()
	return -1 if land.hub_dirs[to].angle_to(pos.normalized()) * land.terrain.R < 320.0 else to


func trail_target(def: Dictionary) -> Variant:
	var m: OchreMoment = of(def)
	if m == null:
		return null
	var at: Variant = m.target()
	return at if at is Vector3 else land.terrain.ground(land.hub_dirs[m.base()])


func trail_press(def: Dictionary) -> bool:
	var m: OchreMoment = of(def)
	return m != null and m.built and m.wants_press()
