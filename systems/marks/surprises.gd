class_name Surprises
extends RefCounted
## One small surprise at a time. Marks of the "Clean N%" steps, odd finds, streets that wake, parcels, animals
## and each planet's own small things begin by themselves, and none of them knew of the others. What wants to
## begin one asks first:  Surprises.on(world) == ""
##
## A new kind joins with two lines, and from then on all the others wait for it:
##     add_to_group(Surprises.GROUP)
##     func surprise_on() -> bool    # true from its first second to its last, and soon false again
## The older kinds are not in the group: on() looks at what they keep themselves. They wait for the group
## through Banter.hands_free(), WorldEvents, WorldParcels, TownEvenings and Rime's fun.gd.
## A line of its own, said while it is on: Banter.line_of(me, {"id", "beats"}).
##
## A race (planet/races/) is no surprise, but none may begin during one. Not asked here: films, screens,
## flights, lessons and talk (CleanMarks.quiet(), Banter.hands_free()).

const GROUP: StringName = &"surprise"
## An animal of a kind Lumi has never met walks in within this of him: he should see it.
const ANIMAL_M: float = 60.0


## One of the group is on. `but`: the one that asks for itself.
static func holds(world: Node, but: Node = null) -> bool:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return false
	for n: Node in world.get_tree().get_nodes_in_group(GROUP):
		if n != but and not n.is_queued_for_deletion() and bool(n.call("surprise_on")):
			return true
	return false


## What is on now, "" when nothing is.
static func on(world: Node) -> String:
	if not is_instance_valid(world):
		return ""
	if holds(world):
		return "surprise"
	if Races.running(world):
		return "race"
	var events := world.get("events") as WorldEvents
	if events != null and not events.active.is_empty():  # a visitor for a photo, a robot with the hiccups, rain
		return "event"
	var odd := world.get_node_or_null("OddFinds") as OddFinds
	if odd != null and is_instance_valid(odd.held):
		return "odd find"
	if _street():
		return "street"
	if _parcel(world):
		return "parcel"
	var frame := world.get_node_or_null("HubFrame") as HubFrame
	var party := frame.node("TownEvenings") as TownEvenings if frame != null else null
	if party != null and party.dance_t >= 0.0:
		return "party"
	var so := world.get("orbit") as SliceOrbit
	var ducks := so.get_node_or_null("DuckConvoy") as DuckConvoy if so != null else null
	if ducks != null and not ducks.parade.is_empty():
		return "ducks"
	if _animal(world.get("fauna") as Fauna):
		return "animal"
	if world.is_inside_tree():
		for n: Node in world.get_tree().get_nodes_in_group("planet_fun"):  # Rime's passing pieces (fun.gd)
			var passing: Variant = n.get("passing")
			if passing is String and passing != "":
				return "planet"
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null:
		if sites.purpose != null and sites.purpose.title_node() != null:  # a base has just woken
			return "waking"
		var beetle: Node = sites.get_node_or_null("ScrapBeetles")
		if beetle != null and int(beetle.get("cell")) >= 0 and int(beetle.get("mood")) > 0:  # it walks at him
			return "beetle"
	return ""


## Bellford's street plays one of its scenes (street_wakes.gd). What it leaves behind is no surprise any more.
static func _street() -> bool:
	if not is_instance_valid(Bellford.inst):
		return false
	var wakes := Bellford.inst.get_node_or_null("StreetWakes") as StreetWakes
	return wakes != null and wakes.scenes.values().any(func(s: StreetScene) -> bool: return s.playing)


## A parcel's own scene. Its question stops the game, which any screen check sees.
static func _parcel(world: Node) -> bool:
	var p := WorldParcels.here
	return is_instance_valid(p) and p.world == world \
		and p._works.values().any(func(w: ParcelWork) -> bool: return w.busy)


## The first animal of its kind is walking in near Lumi (fauna_arrival.gd).
static func _animal(fa: Fauna) -> bool:
	if fa == null:
		return false
	for a: Fauna.Animal in fa.animals:
		var walk: Variant = a.get_meta("arrive") if a.has_meta("arrive") else null
		if walk is FaunaArrival.Walk and (walk as FaunaArrival.Walk).first and fa._dist_xz(a.pos) < ANIMAL_M:
			return true
	return false
