extends "res://planet/sites/road_folk.gd"
## What wants a lift on the later planets (data/planets/<id>/road_folk.json): two old things each, left
## standing by a road near one base, on a crate, with a cardboard sign that names the base they long for.
## They are things, not people, and never say a word: Lumi and Juno do the talking. E takes one along in
## Lumi's chest, like Verdance's gnome, and it gets off in the yard of its base by itself. Like him they
## pay nothing and nobody asks for them.
## Their looks are planet/planets/<id>/road_folk_props.gd: make(id, home) and move(id, thing, t, home, calm).
## The place by the road is looked for once, when Lumi first comes near the base it waits at: on dry open
## ground he can walk to, off the road's lane and off every race course, on a road's hex where there is one. It is
## kept in the save.
## While one rides along it is only a number in the save, so no water, slag or crash can take it.
## GameState.flags.road_lifts: {id: {s (0 waits, 1 along, 2 home), met, at ([x, y, z], the way to its place)}}.
## Dev: --orbit-planet=<id> --road-folk=ID stands Lumi 9 m before that one; with --road-folk-home it rides
## along already and he stands on its base's pad.

const OWN: String = "road_lifts"
const FILE: String = "road_folk.json"
const LOOKS: String = "res://planet/planets/%s/road_folk_props.gd"
## What stays by the road once its thing is gone.
const STAND: String = "_crate"
## Lumi this near to a base: the things that wait there look for their places.
const SEEK_M: float = 200.0
## No nearer to the pad than this (its yard and town), no farther than out_m + SPREAD_M.
const MIN_M: float = 60.0
const SPREAD_M: float = 45.0
const HEXES_A_LOOK: int = 24
const PLACES_A_LOOK: int = 2
## Metres kept from anything else E is for, and from the ground a race course needs.
const ROOM_M: float = 5.0
## How far from a hex's middle a place may lie.
const BESIDE_M: Array[float] = [0.0, 3.5, 5.0, 6.5]
## Quarter seconds an arrival waits for the base's yard to be laid out.
const PATIENCE: int = 40

var planet: String = ""
var folk: Dictionary = {}
var looks: GDScript
var sm: SiteManager
## id -> {road, open: hexes still to look at, on_road: which of the two}.
var _todo: Dictionary = {}
var _sure: Dictionary = {}  # id -> its kept place was looked at again in this world
var _waited: int = 0
var _lumi_at := Vector3.INF
var _dev_there: bool = false


static func join(so: SliceOrbit) -> void:
	if not so.globe or not so.w or so.has_node("RoadFolk") or so.sites == null or so.sites.sm == null:
		return
	var pid: String = so.sites.sm.planet_id
	if PlanetFiles.path_of(pid, FILE) == "":
		return
	var node := new()
	node.name = "RoadFolk"
	node.orbit = so
	node.registry = so.w.get("interactables")
	node.sm = so.sites.sm
	node.setup(pid, so.globe.terrain)
	so.add_child(node)
	node.set_process(true)


func setup(pid: String, t: SphereTerrain) -> void:
	planet = pid
	terrain = t
	folk = PlanetFiles.read(pid, FILE)["folk"]
	looks = load(LOOKS % pid)


static func kept(id: String) -> Dictionary:
	if not GameState.flags.get(OWN) is Dictionary:
		GameState.flags[OWN] = {}
	var all: Dictionary = GameState.flags[OWN]
	if not all.get(id) is Dictionary:
		all[id] = {"s": 0, "met": false}
	return all[id]


# --- Coming and going -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	var lumi := _lumi()
	if lumi == null or orbit.w.get("building"):
		return
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.25
		if DevHooks.has("road-folk") and not _dev_done and not Loader.active:
			_dev(lumi)
		_look(lumi, orbit.sites.hop != null and orbit.sites.hop.flying)
		_talk()
	var now := Time.get_ticks_msec()
	for id: String in live.keys():
		var e: Dictionary = live[id]
		var n: Node3D = e["node"]
		n.visible = now >= int(e["shown_from"]) and (orbit.cam == null or orbit.cam.view == "follow")
		if n.visible:
			step(id, e, lumi, Vector2.ZERO, delta)


## Puts down whatever comes within place_m and takes away whatever is well past it.
func _look(lumi: Node3D, flying: bool = false) -> void:
	_lumi_at = lumi.global_position
	var near: float = float(cfg()["place_m"])
	for own: String in folk:
		if not _on_globe(own):
			continue
		if not flying:
			_seek(own)
		for id: String in [own, own + STAND]:
			if live.has(id):
				var n: Node3D = live[id]["node"]
				var d := _lumi_at.distance_to(n.global_position)
				if d > near + 25.0 or _out_of_place(id):
					_free(id)
				elif not live[id].has("solid") and d > 2.6:
					live[id]["solid"] = true
					_make_solid(id, n)
			elif not flying and _lumi_at.distance_to(_where(id)) < near:
				_place(id)


## An old, smaller globe may lack one of its two bases: then it does not wait at all.
func _on_globe(id: String) -> bool:
	return maxi(int(folk[id]["from"]), int(folk[id]["to"])) < _bases()


## It rides along by now, or the yard round it is being built anew.
func _out_of_place(id: String) -> bool:
	if id.ends_with(STAND) or live[id].has("leaving"):
		return false
	var s: int = int(kept(id)["s"])
	return s == 1 or s == 2 and int(live[id].get("town", 0)) != _town(int(folk[id]["to"]))


func _where(id: String) -> Vector3:
	var own := id.trim_suffix(STAND)
	var s: int = int(kept(own)["s"])
	if (id == own) != (s == 0):  # the thing itself once it has left, or its crate before that
		if id != own:
			return Vector3.INF
		var i: int = int(folk[own]["to"])
		var pad := _yard(i)
		if pad == Transform3D.IDENTITY or _lumi_at.distance_to(pad.origin) > (24.0 if s == 1 else 70.0) or not _laid_out(i):
			return Vector3.INF
		return pad.origin
	var at := _kept_dir(own)
	return terrain.ground(at) if at != Vector3.ZERO else Vector3.INF


func _place(id: String) -> void:
	var own := id.trim_suffix(STAND)
	var s: int = int(kept(own)["s"])
	var e: Dictionary = {"shown_from": Time.get_ticks_msec() + READY_MS}
	var n: Node3D
	if id == own:
		n = _thing(own, s != 0)
	else:
		n = Props.crate()
		n.scale = Vector3.ONE * Props.BIG
	n.name = id.capitalize()
	n.visible = false
	add_child(n)
	e["node"] = n
	live[id] = e
	if id == own and s != 0:
		_come_home(own, e)
		return
	var up := _kept_dir(own)
	_make_room(terrain.ground(up))
	_face(n, terrain.ground(up), _base_dir(int(folk[own]["from"])) * terrain.R)  # toward whoever comes from the base
	if id == own and registry:
		var entry := registry.register(n, 2.8, tr(str(folk[own]["prompt"])), take.bind(own), func() -> bool: return n.visible and int(kept(own)["s"]) == 0)
		entry["low"] = true


## The thing itself. Waiting: up on a crate, so it is seen over the trash, with its sign beside it.
func _thing(id: String, home_: bool) -> Node3D:
	var n := Node3D.new()
	n.scale = Vector3.ONE * Props.BIG
	var body: Node3D = looks.call("make", id, home_)
	body.name = "Thing"
	n.add_child(body)
	if home_:
		return n
	var box := Props.crate()
	box.name = "Crate"
	n.add_child(box)
	body.position.y = Props.CRATE_M
	var card := Props.card(HubPlan.hub_name(planet, int(folk[id]["to"])))
	card.position.x = 0.64
	n.add_child(card)
	return n


## Stands `n` upright at `at` with its face (+Z) toward the point `to`.
static func _face(n: Node3D, at: Vector3, to: Vector3) -> void:
	var up := at.normalized()
	var z := (to - at).slide(up).normalized()
	if z.is_zero_approx():
		z = SphereGrid.frame(up).z
	n.global_transform = Transform3D(Basis(up.cross(z), up, z) * Basis.from_scale(n.scale), at)


func _make_solid(id: String, n: Node3D) -> void:
	var size := Vector3(0.8, 1.5, 0.6)
	if id.ends_with(STAND):
		size.y = 0.44
	elif int(kept(id)["s"]) == 2:
		size = Vector3(0.7, 1.1, 0.7)
	PropColliders.add_box(PropColliders.body(n, "RoadFolkBody"), n.global_transform.orthonormalized().translated_local(Vector3(0, size.y * 0.5, 0)), size)


# --- Its place by the road ------------------------------------------------------------------------

func _kept_dir(id: String) -> Vector3:
	var at: Variant = kept(id).get("at")
	return Vector3(at[0], at[1], at[2]).normalized() if at is Array and (at as Array).size() == 3 else Vector3.ZERO


## Looks for the place, a few hexes at a time: first along the roads, then on any open ground.
func _seek(id: String) -> void:
	var s := kept(id)
	if int(s["s"]) != 0:
		return
	var from: int = int(folk[id]["from"])
	if _lumi_at.distance_to(terrain.ground(_base_dir(from))) > SEEK_M:
		_todo.erase(id)
		return
	if _yard(from) == Transform3D.IDENTITY:
		return  # nobody knows yet where its walls are
	if s.has("at"):
		if not _sure.has(id):
			_sure[id] = true
			if _ground_fault(_kept_dir(id)):  # an old save's ground, or a lake or a house since then
				s.erase("at")
		return
	if not _todo.has(id):
		_todo[id] = {"road": _hexes(id), "open": [], "on_road": true}
	var todo: Dictionary = _todo[id]
	var places: int = 0
	for k: int in HEXES_A_LOOK:
		var rows: Array = todo["road"] if todo["on_road"] else todo["open"]
		if rows.is_empty():
			if not todo["on_road"]:
				return  # nowhere: again when Lumi comes back
			todo["on_road"] = false
			continue
		var c: int = rows.pop_front()
		if todo["on_road"] and not _is_road(c):
			(todo["open"] as Array).append(c)
			continue
		var at := _beside(c)
		if at != Vector3.ZERO:
			s["at"] = [at.x, at.y, at.z]
			_sure[id] = true
			_todo.erase(id)
			return
		places += 1
		if places >= PLACES_A_LOOK:
			return


## The hexes round its base, the best first: about out_m from the pad, toward the base it longs for.
func _hexes(id: String) -> Array:
	var from := _base_dir(int(folk[id]["from"]))
	var ahead := (_base_dir(int(folk[id]["to"])) - from).slide(from).normalized()
	var out_m: float = float(folk[id]["out_m"])
	var rows: Array = []
	for c: int in terrain.grid.cells_within(from, out_m + SPREAD_M):
		var dir: Vector3 = terrain.grid.centers[c]
		var m: float = from.angle_to(dir) * terrain.R
		if m >= MIN_M:
			rows.append([absf(m - out_m) + 20.0 * (1.0 - ahead.dot((dir - from).slide(from).normalized())), c])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return rows.map(func(r: Array) -> int: return r[1])


## A free place in hex c, ZERO when there is none.
func _beside(c: int) -> Vector3:
	var up: Vector3 = terrain.grid.centers[c]
	var f: Basis = SphereGrid.frame(up)
	var race: bool = _on_course(up, ROOM_M + BESIDE_M[BESIDE_M.size() - 1])  # asks the whole course: place by place only near one
	for r: float in BESIDE_M:
		for k: int in (1 if r == 0.0 else 8):
			var a: float = TAU * k / 8.0
			var p: Vector3 = (up * terrain.R + (f.x * cos(a) + f.z * sin(a)) * r).normalized()
			if not (race and _on_course(p, ROOM_M)) and _is_free(p):
				return Vector3.ZERO if _cut_off(p) else p
	return Vector3.ZERO


func _is_free(p: Vector3) -> bool:
	var reach := _reach()
	if reach.keep_out and reach.keep_out.blocks(p) or _on_road(p) or reach.why(p) != "":  # a road's lane, a yard, a wall, water, a slope
		return false
	if reach.space and reach._own_h(p, TargetReach.SKY_M) > 0.3:  # a base's drifts and dunes lie over the globe's ground: not under one
		return false
	var at := terrain.ground(p)
	return not (registry and registry.crowds(at, ROOM_M)) and reach.reach(at) == ""


func _ground_fault(p: Vector3) -> bool:
	return _reach().why_ground(p) != "" or _on_course(p, ROOM_M - 1.0)


## No heap and no wreck where it stands (as at the bases' own jobs).
func _make_room(at: Vector3) -> void:
	if orbit == null or not orbit.w.get("field") is SphereField:
		return
	var view: Object = orbit.w.get("view")
	for c: int in (orbit.w.get("field") as SphereField).clear_piles_near(at, 2.2):
		if view and view.has_method("piles_changed"):
			view.call("piles_changed", c)


# --- What the world says (tests put their own here) -----------------------------------------------

func _bases() -> int:
	return sm.sites.size()


func _base_dir(i: int) -> Vector3:
	return (sm.sites[i]["dir"] as Vector3).normalized()


## The pad of base i, IDENTITY while its buildings are not there.
func _yard(i: int) -> Transform3D:
	var town := sm.prefab(i)
	return sm.pad_xf(i) if town and town.is_built and town.is_inside_tree() else Transform3D.IDENTITY


## Which build of base i stands there: another one after each repair.
func _town(i: int) -> int:
	var town := sm.prefab(i)
	return town.content.get_instance_id() if town and town.is_built and is_instance_valid(town.content) else 0


## Whether the yard's machines have their places (FarYard looks for them after a landing).
func _laid_out(i: int) -> bool:
	var yard := FarYard.of(orbit.w)
	if i > 0 and yard and not yard.layouts.has(i) and _waited < PATIENCE:
		_waited += 1
		return false
	_waited = 0
	return true


func _reach() -> TargetReach:
	return TargetReach.for_world(orbit.w, true, self)


func _is_road(c: int) -> bool:
	var land := orbit.sites.outskirts
	if is_instance_valid(land) and land.has_method("ensure_decided"):
		land.call("ensure_decided", c)
	return orbit.sites.is_track_cell(c)


## On a road or its verge, for land that says so itself (the keep-out has the lanes of the others).
func _on_road(p: Vector3) -> bool:
	var land := orbit.sites.outskirts
	return is_instance_valid(land) and land.has_method("on_road") and bool(land.call("on_road", p))


## Within `room` metres of the ground a race on land needs (planet/races/races.gd says so for the junk's cars too).
func _on_course(p: Vector3, room: float) -> bool:
	return TrashPileView.keep_free.is_valid() and bool(TrashPileView.keep_free.call(p, room))


## An islet no base stands on.
func _cut_off(p: Vector3) -> bool:
	return orbit.sites.stranded_land(terrain.ground(p)) > 0


## What stands or will be built in the yard of base i: [world point, room].
func _yard_things(i: int, pad: Transform3D) -> Array:
	var out: Array = [[pad.origin, 5.0]]
	var town := sm.prefab(i)
	for nm: String in town.anchor_names():
		if nm != "rocket_pad":
			out.append([town.global_transform * town.anchor_local(nm).origin, SiteReach.foot(nm) + 1.0])
	var yard := FarYard.of(orbit.w)
	var lay: Dictionary = yard.layouts.get(i, {}) if yard else {}
	for nm: String in FarYard.LAYOUT_KEYS:
		if lay.has(nm):
			out.append([town.global_transform * (lay[nm] as Transform3D).origin, FarYard.spot_r(nm) + 1.0])
	return out


# --- Along and home -------------------------------------------------------------------------------

## E beside it: it hops into Lumi's chest and rides along.
func take(id: String) -> void:
	var s := kept(id)
	if int(s["s"]) != 0 or not live.has(id):
		return
	s["s"] = 1
	var n: Node3D = live[id]["node"]
	var lumi := _lumi()
	live[id]["leaving"] = true
	var box: Node3D = n.get_node("Crate")  # it stays where it is
	box.reparent(self)
	live[id + STAND] = {"node": box, "shown_from": 0}
	Audio.play_at("pop", n.global_position, 1.1, -5.0)
	_say(folk[id]["take"], lumi if lumi else n)
	if lumi == null or not n.is_inside_tree():
		_free(id)
		return
	_into_chest(id, n, lumi)


## Its place in the yard it longed for, clear of every machine, facing the pad.
func _come_home(id: String, e: Dictionary) -> void:
	var i: int = int(folk[id]["to"])
	var pad := _yard(i)
	var n: Node3D = e["node"]
	e["town"] = _town(i)
	_face(n, _home_point(i, pad), pad.origin)
	if int(kept(id)["s"]) == 1:
		kept(id)["s"] = 2
		_say(folk[id]["home"], n, 90.0)
		Audio.play_at("pop", n.global_position, 0.9, -5.0)


const LEVEL_M: float = 0.4


## Beside the pad, on what the pad stands on: these yards lie on decks and drifts of their own, over water some of them.
## Level with the pad if there is room: the first clear spot by the Ore Barge was in the sea, between hull and pier.
func _home_point(i: int, pad: Transform3D) -> Vector3:
	var reach := _reach()
	var found: Dictionary = {}
	var free := func(p: Vector3, step_m: float) -> bool:
		var at: Vector3 = reach.set_down(p)
		var off := at - p
		var up := p.normalized()
		if absf((at - pad.origin).dot(pad.origin.normalized())) > step_m:
			return false
		if off.slide(up).length() > 1.0 or absf(off.dot(up)) > 1.6 or registry and registry.crowds(at, 2.5):
			return false
		found["at"] = at
		return true
	var mid := terrain.ground(_base_dir(i))
	if mid.distance_to(pad.origin) < 3.0:
		mid = pad * Vector3(9, 0, 0)
	var things := _yard_things(i, pad)
	var spot := home_spot(pad, mid, things, free.bind(LEVEL_M))
	if not found.has("at"):
		spot = home_spot(pad, mid, things, free.bind(INF))
	return found["at"] if found.has("at") else reach.set_down(spot)


## One frame of whatever is near and shown.
func step(id: String, e: Dictionary, lumi: Node3D, _at: Vector2, delta: float) -> void:
	if id.ends_with(STAND) or e.has("leaving"):
		return
	var n: Node3D = e["node"]
	var thing: Node3D = n.get_node("Thing")
	var s := kept(id)
	var d: float = lumi.global_position.distance_to(n.global_position)
	if d < MEET_M and not bool(s["met"]):
		s["met"] = true
		_say(folk[id]["say"], n)
	if d < 12.0 and not e.has("hopped"):
		e["hopped"] = true
		_hop(thing, 2)
	elif d > 20.0:
		e.erase("hopped")
	e["t"] = fmod(float(e.get("t", 0.0)) + delta, 600.0)
	looks.call("move", id, thing, float(e["t"]), int(s["s"]) == 2, Settings.reduced_motion)


# --- Dev ------------------------------------------------------------------------------------------

func _dev(lumi: Patch) -> void:
	var tut := orbit.w.get("tutorial") as Tutorial
	if tut and not tut.done():
		tut.skip()
	var id := DevHooks.get_s("road-folk", "")
	if not folk.has(id):
		id = str(folk.keys()[0])
	var home_ := DevHooks.has("road-folk-home")
	if not _dev_there:
		_dev_there = true
		if home_:
			kept(id).merge({"s": 1, "met": true}, true)
		var pad: Transform3D = sm.pad_xf(int(folk[id]["to" if home_ else "from"]))
		_stand_lumi(lumi, pad.origin + pad.origin.normalized() * 2.0, pad.basis.z)
	if home_:
		_dev_done = int(kept(id)["s"]) == 2
	elif kept(id).has("at"):
		_dev_done = true
		var at := terrain.ground(_kept_dir(id))
		var up := at.normalized()
		var back := (_base_dir(int(folk[id]["from"])) * terrain.R - at).slide(up).normalized()
		_stand_lumi(lumi, terrain.ground((at + back * 9.0).normalized()) + up * 0.3, -back)
	if _dev_done:
		print("[road-folk] Lumi stands by the %s; %s; on a road's hex: %s; %.0f m from the pad" % [id, str(kept(id)), _is_road(terrain.grid.cell_at(_kept_dir(id))), _kept_dir(id).angle_to(_base_dir(int(folk[id]["from"]))) * terrain.R])


func _stand_lumi(lumi: Patch, at: Vector3, look: Vector3) -> void:
	var up := at.normalized()
	var f := look.slide(up).normalized()
	lumi.velocity = Vector3.ZERO
	lumi.global_transform = Transform3D(Basis(f.cross(up), up, -f), at)
	if orbit.cam:
		orbit.cam.reset_frame(f)
