extends RefCounted
## [F121] The real Verdance globe with its ten yards and both Bellford banks, built the way
## scenes/slice_orbit.gd builds it, without the 3D world. For tests and probes only.
##
## new_game = true: the ground a new game gets (JourneyGround and the Wend at their current
## versions). false: the ground of saves made before the river (both versions 0).

const World := preload("res://systems/fable/f121/real_world.gd")

var globe: OrbitPlanet
var sm: SiteManager
var town: Bellford  # null without a river


static func build(parent: Node, new_game: bool = true, seed_v: int = 4471) -> World:
	var w := World.new()
	w.globe = OrbitPlanet.new()
	w.globe.shore_v = JourneyGround.VERSION if new_game else 0
	w.globe.bellford_v = BellfordRiver.VERSION if new_game else 0
	parent.add_child(w.globe)
	# Not awaited: with no BuildBudget open the survey, the hubs and the cells are placed before
	# the first yield, which is all the accounting reads.
	w.globe.build(seed_v, GlobeSpec.of("verdance"), -1, {}, {}, PackedInt32Array(), Callable())
	w.sm = SiteManager.new()
	w.sm.set_process(false)
	w.globe.add_child(w.sm)
	w.sm.setup(w.globe, "verdance", w.globe.sites, seed_v)
	if not w.globe.bellford.is_empty():
		w.town = Bellford.new()
		w.town.set_process(false)
		w.town.so = SliceOrbit.new()
		w.town.so.globe = w.globe
		w.town.geo = w.globe.bellford
		w.town._split_banks()
	return w


func free_all() -> void:
	if town:
		town.so.free()
		town.free()
	if is_instance_valid(globe):
		globe.free()
