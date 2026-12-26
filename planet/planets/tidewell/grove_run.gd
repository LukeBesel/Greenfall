extends Node3D
## The walking forest: after the last mail the mail boat gets a second use. A tray of young mangroves
## waits on North Quay's landing. Lumi sails them to five islets that no crew can reach, clears a
## hex for each, plants it, and finds what Mr. Haddow left there on his flight from the noise. Once
## an islet is planted its trees grow up and their roots keep it and the sea round it clean. From the
## third islet on they also help on the next one: a mangrove he plants clears the next marked hexes
## (grove_run.json "roots"), on the last islet all of them.
##
## The boat, its lanes and the quay's landing are the mail round's (mail_run.gd, which passes the
## card's questions on: route.json "trail": "mail", "part": "grove"). Numbers: grove_run.json.
## Saved: GameState.flags["tw_grove"] {islets: [{cells, moor, spots: [[x, y, z, hex]]}], done:
## ["islet:spot"]}; the last spot of an islet is its find. The card counts GameState.stats
## tw_grove_load, tw_grove_1 to 5 and tw_grove_quay.

const Props := preload("res://planet/planets/tidewell/grove_props.gd")
const MailRun := preload("res://planet/planets/tidewell/mail_run.gd")
const MailProps := preload("res://planet/planets/tidewell/mail_props.gd")
const Words := preload("res://planet/planets/tidewell/grove_words.gd")
const SeaWay := preload("res://planet/planets/tidewell/sea_way.gd")
const PATH: String = "res://planet/planets/tidewell/grove_run.json"
const STATE: String = "tw_grove"
const LOAD_STEP: String = "tw_grove_load"
const QUAY_STEP: String = "tw_grove_quay"
const ANSWERED: String = "tw_harbour_answered"
const POLL_S: float = 0.3
const ROOTS_S: float = 0.7       # between two hexes the roots clear for him
const LOST_M: float = 180.0      # so far off its way the boat gets a new one

var cfg: Dictionary = {}
var ready_: bool = false
var mail: Node3D                 # mail_run.gd
var _state: Dictionary = {}
var _leaves: float = 0.0  # how near a planted islet is, 0 to 1
var _things: Dictionary = {}     # "islet:spot", "quay" -> Node3D
var _way: SeaWay
var _way_to: int = -2            # the islet the way leads to; islets().size(): the quay
var _looking: bool = false
var _floats: MultiMeshInstance3D
var _wait: float = 0.0
var _root_t: float = 0.0
var _laying: bool = false


func _init() -> void:
	name = "GroveRun"
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))


## By an islet that is planted, its leaves are heard.
func _air(delta: float) -> void:
	var want: float = 0.0
	var here: Vector3 = mail.boat.lumi.global_position
	for i: int in mini(islet_now(), count()):
		var at: Vector3 = mail.lane.grid.centers[int(_state["islets"][i]["cells"][0])]
		want = maxf(want, 1.0 - smoothstep(12.0, 45.0, at.angle_to(here) * here.length()))
	_leaves = move_toward(_leaves, want, delta * 0.5)
	Audio.loop("tw_grove_air", _leaves)


func _exit_tree() -> void:
	Audio.loop("tw_grove_air", 0.0)


func _process(delta: float) -> void:
	if ready_:
		_air(delta)
		_root_t -= delta
		if _root_t <= 0.0:
			_root_t = float(cfg["root_s"])
			_roots()
	_wait -= delta
	if _wait > 0.0 or _laying:
		return
	_wait = POLL_S
	if GameState.flags.get(ANSWERED, false) and not GameState.flags.has(STATE):
		_skip()  # an older save whose story is over: the mail round is not laid out either
		return
	if mail != null and mail.left_out:
		_skip()
		return
	if mail == null or not mail.ready_:
		return
	if not ready_:
		if GameState.flags.has(STATE) or mail.steps_to(LOAD_STEP) <= 0:
			_lay_out()
		return
	_tend()


# --- The story ------------------------------------------------------------------------------------

func count() -> int:
	return (cfg["islets"] as Array).size()


static func key_of(i: int) -> String:
	return "tw_grove_%d" % (i + 1)


## The mangroves of an islet, and its find.
func spots_of(i: int) -> int:
	return int(cfg["islets"][i]["plants"]) + 1


func loaded() -> bool:
	return int(GameState.stats.get(LOAD_STEP, 0)) > 0


## The islet the round is on, count() once all are planted.
func islet_now() -> int:
	for i: int in count():
		if int(GameState.stats.get(key_of(i), 0)) < spots_of(i):
			return i
	return count()


func over() -> bool:
	return int(GameState.stats.get(QUAY_STEP, 0)) > 0


## Whether the boat belongs to this round now (the mail round then lets it wait at the quay). A save
## from before the song may have this round half done while the card is back at an earlier chapter.
func active() -> bool:
	return ready_ and not over() and mail.steps_to(LOAD_STEP) <= 0


## See mail_run.gd, parts.
func boat_stop() -> int:
	return int(cfg["quay"]) if active() else -1


func _done(i: int, k: int) -> bool:
	return (_state["done"] as Array).has("%d:%d" % [i, k])


func _count(i: int) -> void:
	var n: int = 0
	for k: int in _spots(i).size():
		n += 1 if _done(i, k) else 0
	# An islet with less room than planned asks for less, one laid out in an older save for all it has.
	GameState.stats[key_of(i)] = maxi(n + spots_of(i) - (_spots(i) as Array).size(), 0)
	GameState.flags[STATE] = _state


func _skip() -> void:
	GameState.stats[LOAD_STEP] = 1
	for i: int in count():
		GameState.stats[key_of(i)] = spots_of(i)
	GameState.stats[QUAY_STEP] = 1
	MailRun.pass_by(get_parent())
	set_process(false)


# --- The islets -----------------------------------------------------------------------------------

func _lay_out() -> void:
	_laying = true
	_state = GameState.flags.get(STATE, {})
	if not _state.has("islets"):
		var found: Array = []
		for e: Dictionary in cfg["islets"]:
			var a: Array = e["near"]
			var one: Dictionary = _islet(Vector3(a[0], a[1], a[2]).normalized(), int(e["plants"]))
			if one.is_empty():
				push_warning("[tw-grove] no islet near %s; the walking forest is left out" % [a])
				_skip()
				return
			found.append(one)
			await get_tree().process_frame
		_state = {"islets": found, "done": []}
	for i: int in count():
		for k: String in ["cells", "moor"]:  # a loaded save has them as floats
			var v: Variant = _state["islets"][i][k]
			_state["islets"][i][k] = (v as Array).map(func(c: Variant) -> int: return int(c)) if v is Array else int(v)
		_count(i)
	GameState.flags[STATE] = _state
	ready_ = true
	_laying = false
	_dress_boat()


## The land nearest to a direction, its mooring and its spots.
func _islet(dir: Vector3, plants: int) -> Dictionary:
	var lane: RefCounted = mail.lane
	var grid: SphereGrid = lane.grid
	var start: int = -1
	var best: float = INF
	for c: int in grid.cells_within(dir, 220.0):
		if lane.cells.state[c] != lane.WATER and grid.centers[c].angle_to(dir) < best:
			best = grid.centers[c].angle_to(dir)
			start = c
	if start < 0:
		return {}
	var land: Array[int] = [start]
	var seen: Dictionary = {start: true}
	var i: int = 0
	while i < land.size() and land.size() <= int(cfg["most_cells"]):
		for n: int in grid.neighbors(land[i]):
			if not seen.has(n) and lane.cells.state[n] != lane.WATER:
				seen[n] = true
				land.append(n)
		i += 1
	if land.size() < int(cfg["least_cells"]) or land.size() > int(cfg["most_cells"]):
		return {}
	var mid := Vector3.ZERO
	for c: int in land:
		mid += grid.centers[c]
	mid = mid.normalized()
	var moor: PackedInt32Array = lane.moorings(mid, float(cfg["moor_m"]), 1)
	if moor.is_empty():
		return {}
	return {"cells": land, "moor": moor[0], "spots": _pick(land, moor[0], mid, plants)}


## The mangroves go to the shore, spread round the islet from the mooring on; the find lies inland.
func _pick(land: Array[int], moor: int, mid: Vector3, plants: int) -> Array:
	var grid: SphereGrid = mail.lane.grid
	var free: Array[int] = []
	for c: int in land:
		if _roomy(c):
			free.append(c)
	if free.is_empty():
		free = land.duplicate()
	free.sort_custom(func(a: int, b: int) -> bool: return grid.centers[a].angle_to(mid) < grid.centers[b].angle_to(mid))
	var inland: int = free[0]
	var shore: Array[int] = free.filter(func(c: int) -> bool: return c != inland and _by_water(c))
	if shore.size() < plants:
		shore = free.filter(func(c: int) -> bool: return c != inland)
	var out: Array = []
	var took: Array[int] = [moor]
	while out.size() < plants and not shore.is_empty():
		var best: int = -1
		var best_m: float = -INF
		for c: int in shore:
			var m: float = INF
			for t: int in took:
				m = minf(m, grid.distance_m(c, t))
			if out.is_empty():
				m = -m  # the first one is the nearest to the boat
			if m > best_m:
				best_m = m
				best = c
		if out.is_empty():
			took.clear()
		took.append(best)
		shore.erase(best)
		out.append(_spot_in(best))
	out.append(_spot_in(inland))
	return out


func _roomy(c: int) -> bool:
	var lane: RefCounted = mail.lane
	if lane.solids.is_valid():
		for s: Array in lane.solids.call(lane.grid.centers[c], 40.0):
			if lane.grid.centers[c].angle_to(s[0]) * lane.radius < float(s[1]) + 5.0:
				return false
	return true


func _by_water(c: int) -> bool:
	for n: int in mail.lane.grid.neighbors(c):
		if mail.lane.cells.state[n] == mail.lane.WATER:
			return true
	return false


func _spot_in(c: int) -> Array:
	var grid: SphereGrid = mail.lane.grid
	var at: Vector3 = grid.centers[c]
	var out := Vector3.ZERO
	for n: int in grid.neighbors(c):
		if mail.lane.cells.state[n] == mail.lane.WATER:
			out += (grid.centers[n] - at).normalized()
	at = (at + out.normalized() * 2.5 / mail.lane.radius).normalized()
	return [at.x, at.y, at.z, c]


func _spots(i: int) -> Array:
	return _state["islets"][i]["spots"]


func _spot_at(i: int, k: int) -> Vector3:
	var v: Array = _spots(i)[k]
	return _terrain().ground(Vector3(v[0], v[1], v[2]))


func _spot_hex(i: int, k: int) -> int:
	return int(_spots(i)[k][3])


func _terrain() -> SphereTerrain:
	return (_orbit().get("globe") as OrbitPlanet).terrain


func _orbit() -> Node:
	return (get_parent().get("orbit") as Node)


func _moor_at(i: int) -> Vector3:
	if i >= count():
		return mail.dock_xf(int(cfg["quay"])).origin
	var dir: Vector3 = mail.lane.grid.centers[int(_state["islets"][i]["moor"])]
	return dir * mail.boat_sea(dir)


## Whether a place is on the islet or in the shallows round it.
func _by_islet(i: int, p: Vector3) -> bool:
	if i >= count():
		return false
	for k: int in _spots(i).size():
		if _spot_at(i, k).distance_to(p) < float(cfg["ashore_m"]):
			return true
	return false


# --- What stands there ----------------------------------------------------------------------------

func _tend() -> void:
	var lumi: Vector3 = mail.boat.lumi.global_position
	var see: float = float(cfg["see_m"])
	var now: int = islet_now()
	for i: int in count():
		var near: bool = (i <= now) and loaded() and _moor_at(i).distance_to(lumi) < see
		for k: int in _spots(i).size():
			var id: String = "%d:%d" % [i, k]
			if near and not _things.has(id):
				_put(id, i, k)
			elif not near and _things.has(id):
				_drop(id)
	var quay: bool = mail.landing_xf(int(cfg["quay"])).origin.distance_to(lumi) < see
	if quay and not _things.has("quay"):
		_put_quay()
	elif not quay and _things.has("quay"):
		_drop("quay")
	_tend_way()


func _drop(id: String) -> void:
	var n: Node3D = _things[id]
	(get_parent().get("interactables") as Interactables).unregister(n)
	n.queue_free()
	_things.erase(id)


func _put(id: String, i: int, k: int) -> void:
	var n := Node3D.new()
	add_child(n)
	var at: Vector3 = _spot_at(i, k)
	var up: Vector3 = at.normalized()
	n.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, (at - _moor_at(i)).slide(up).normalized()), at)
	_things[id] = n
	_dress(n, i, k)
	if _done(i, k):
		return
	var plant: bool = k < _spots(i).size() - 1
	# Asked for each time it is shown: the spot outlives a change of the language.
	var words := func() -> String: return (tr("%s   plant the mangrove") if plant else str(Words.of(_find(i))["do"])) % "E"
	var use: Interactables = get_parent().get("interactables") as Interactables
	use.mark_build(use.register(n, float(cfg["use_m"]), words, _use.bind(i, k),
		func() -> bool: return not mail.boat.aboard and _clean(i, k) and i == islet_now()), true)  # E before a bale lying there


func _find(i: int) -> String:
	return str(cfg["islets"][i]["find"])


func _dress(n: Node3D, i: int, k: int) -> void:
	for old: Node in n.get_children():
		old.queue_free()
	var done: bool = _done(i, k)
	if k == _spots(i).size() - 1:
		n.add_child(Props.find(_find(i), done))
	elif i < islet_now():
		n.add_child(Props.stand(i * 7 + k))
	else:
		n.add_child(Props.spot(i * 7 + k, done))


func _clean(i: int, k: int) -> bool:
	var field: HexField = get_parent().get("field") as HexField
	return field == null or field.is_clean(_spot_hex(i, k))


func _use(i: int, k: int) -> void:
	if _done(i, k) or not _clean(i, k):
		return
	var n: Node3D = _things["%d:%d" % [i, k]]
	(get_parent().get("interactables") as Interactables).unregister(n)
	(_state["done"] as Array).append("%d:%d" % [i, k])
	var find: bool = k == _spots(i).size() - 1
	if find and _find(i) == "turtle":
		_free_turtle(n, i)
	_dress(n, i, k)
	_count(i)
	Vfx.burst("dust", n.global_position + n.global_basis.y * 0.4, FxPalette.dust(0.4), 0.8)
	if find:
		_found(i)
	else:
		Audio.play("tw_grove_plant")
		_rise(n, 0.2, 0.7)
		_help(i, k)
	if islet_now() > i:
		_grow_up(i)


## The marked hexes still to clear, the nearest to spot k first, each next to the one before it.
func _ahead(i: int, k: int) -> Array[int]:
	var left: Array[int] = []
	for o: int in _spots(i).size():
		if not _done(i, o) and not _clean(i, o):
			left.append(o)
	var out: Array[int] = []
	var at: Vector3 = _spot_dir(i, k)
	while not left.is_empty():
		var best: int = left[0]
		for o: int in left:
			if _spot_dir(i, o).distance_squared_to(at) < _spot_dir(i, best).distance_squared_to(at):
				best = o
		left.erase(best)
		out.append(best)
		at = _spot_dir(i, best)
	return out


func _spot_dir(i: int, k: int) -> Vector3:
	var v: Array = _spots(i)[k]
	return Vector3(v[0], v[1], v[2]).normalized()


## The roots run on from the mangrove he just planted and clear the next marked hexes for him.
func _help(i: int, k: int) -> void:
	var most: int = int(cfg["islets"][i].get("roots", 0))
	if most <= 0 or _full():
		return
	var ahead: Array = _ahead(i, k).slice(0, most)
	if ahead.is_empty():
		return  # nothing left to clear
	var t: Tween = create_tween()
	for o: int in ahead:
		t.tween_interval(ROOTS_S)
		t.tween_callback(_clear_spot.bind(i, o))


func _clear_spot(i: int, k: int) -> void:
	if _clean(i, k):
		return
	_wash(_spot_hex(i, k))
	var at: Vector3 = _spot_at(i, k)
	Vfx.burst("soil", at + at.normalized() * 0.3, FxPalette.dust(0.4), 1.2)
	Audio.play_at("tw_grove_plant", at, 0.8, -4.0)


func _rise(n: Node3D, from: float, time: float) -> void:
	var look: Node3D = n.get_child(n.get_child_count() - 1) as Node3D
	look.scale = Vector3.ONE * from
	look.create_tween().tween_property(look, "scale", Vector3.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The islet is planted: its young trees shoot up into a stand each, one after another.
func _grow_up(i: int) -> void:
	EventBus.toast.emit(Words.done(_find(i)), "story")
	Audio.play("tw_grove_grow")
	for k: int in _spots(i).size() - 1:
		var id: String = "%d:%d" % [i, k]
		if _things.has(id):
			_dress(_things[id], i, k)
			_rise(_things[id], 0.25, 2.2 + 0.4 * k)


func _found(i: int) -> void:
	match _find(i):
		"chair", "sign": Audio.play("tw_grove_find_wood")
		"kettle": Audio.play("tw_grove_find_tin")
		"turtle": Audio.play("tw_grove_turtle")
		_: Audio.play("tw_grove_hat")
	var viewer: DocumentView = get_parent().get("doc_view") as DocumentView
	if viewer == null:
		return
	_orbit().call("set_input", false)
	var note: Dictionary = Words.of(_find(i))
	viewer.show_doc({"kind": "letter", "header": "A   L E T T E R", "title": note["title"], "body": note["body"]})


## She walks to the boat's side of the islet and swims off.
func _free_turtle(n: Node3D, i: int) -> void:
	var her: Node3D = n.find_child("Turtle", true, false) as Node3D
	if her == null:
		return
	her.reparent(self)
	var from: Vector3 = her.global_position
	var to: Vector3 = _moor_at(i)
	var size: Vector3 = her.scale
	var walk: Tween = her.create_tween()
	walk.tween_method(func(f: float) -> void:
		var dir: Vector3 = from.normalized().slerp(to.normalized(), f)
		var ahead: Vector3 = (to - from).slide(dir).normalized()
		var sea: float = mail.boat_sea(dir)
		her.global_transform = Transform3D(SphereMath.basis_from_up_fwd(dir, ahead.rotated(dir, 0.09 * sin(f * 90.0))).scaled_local(size), dir * maxf(_terrain().ground(dir).length(), sea - 0.1))
		, 0.0, 1.0, maxf(from.distance_to(to) / 2.4, 4.0))
	walk.tween_property(her, "scale", size * 0.05, 1.5)
	walk.tween_callback(her.queue_free)


func _put_quay() -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_transform = mail.landing_xf(int(cfg["quay"]))
	_things["quay"] = n
	_dress_quay()
	var use: Interactables = get_parent().get("interactables") as Interactables
	use.mark_build(use.register(n, float(cfg["quay_m"]), _quay_words, _use_quay, func() -> bool: return _quay_words() != ""), true)


func _dress_quay() -> void:
	var n: Node3D = _things["quay"]
	for old: Node in n.get_children():
		old.queue_free()
	n.add_child(Props.trays(loaded()))
	if islet_now() >= count():
		n.add_child(Props.hook(over()))


func _quay_words() -> String:
	if not loaded():
		return tr("%s   load the young mangroves") % "E"
	return tr("%s   hang up Mr. Haddow's hat") % "E" if islet_now() >= count() and not over() else ""


func _use_quay() -> void:
	if not loaded():
		GameState.stats[LOAD_STEP] = 1
		Audio.play("tw_grove_load")
		_dress_boat()
	elif islet_now() >= count() and not over():
		GameState.stats[QUAY_STEP] = 1
		Audio.play("tw_grove_hat")
		EventBus.toast.emit(tr("Mr. Haddow's hat hangs on the quay. A gull is already looking at it."), "story")
		_dress_boat()
		if mail.boat.aboard:  # on foot already: it would throw him off the next time he takes the wheel
			mail.go_ashore()
	_dress_quay()


func _dress_boat() -> void:
	mail.boat.plants = loaded() and islet_now() < count()


## The roots of a planted islet hold back what the sea brings: one hex at a time it comes clean,
## first the islet's own, then the water round it.
func _roots() -> void:
	if _full():
		return
	var cells: SphereCells = mail.lane.cells
	for i: int in mini(islet_now(), count()):
		for c: int in _state["islets"][i]["cells"]:
			if cells.is_dirty(c):
				_wash(c)
				return
			for n: int in mail.lane.grid.neighbors(c):
				if mail.lane.open(n) and cells.junk[n] > SphereCells.CLEAN_LEFT:
					_wash(n)
					return


## The planet is as clean as anything but Lumi may make it.
func _full() -> bool:
	var here: int = Homeward.current_planet()
	return Homeward.clean_share(here) >= Homeward.cap_for(here) - Homeward.SHARE_EPS


func _wash(c: int) -> void:
	_orbit().get("crews").call("work_cell", c, 0.0)
	_orbit().call("on_hex_clean", c, true)


# --- The way over the sea ---------------------------------------------------------------------------

func _tend_way() -> void:
	if not mail.boat.aboard or not loaded() or not active():
		if _floats != null:
			_floats.visible = false
		return
	var to: int = islet_now()
	var p: Vector3 = mail.boat.lumi.global_position
	if _floats != null:
		_floats.visible = true
	if not _looking and (_way == null or _way_to != to or _way.off_m(p) > LOST_M):
		_look(to, p)


func _look(to: int, p: Vector3) -> void:
	_looking = true
	var lane: RefCounted = mail.lane
	var end: int = lane.grid.cell_at_exact(_moor_at(to))
	var cells: PackedInt32Array = await lane.find(lane.grid.cell_at_exact(p), end, get_tree())
	_looking = false
	_way_to = to
	if cells.size() < 2:
		_way = null
		return
	_way = SeaWay.new(lane.grid, Array(cells), lane.radius)
	_lay_floats()


func _lay_floats() -> void:
	if _floats != null:
		_floats.queue_free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = MailProps.float_mesh()
	var every: float = float(cfg["float_every_m"])
	mm.instance_count = int(_way.length_m() / every)
	for i: int in mm.instance_count:
		var m: float = (i + 0.5) * every
		var up: Vector3 = _way.at(m)
		var on: Vector3 = (_way.at(m + 6.0) - _way.at(m - 6.0)).slide(up).normalized()
		up = (up + on.cross(up) * (3.4 if i % 2 == 0 else -3.4) / _way.radius).normalized()
		mm.set_instance_transform(i, Transform3D(SphereMath.basis_from_up_fwd(up, on.slide(up).normalized()), up * mail.boat_sea(up)))
	_floats = MultiMeshInstance3D.new()
	_floats.multimesh = mm
	_floats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_floats)


# --- For the card and the test player ---------------------------------------------------------------

## The base to fly to: the quay, when neither the boat nor the islet is near.
func trail_site() -> int:
	var sites: OrbitSites = OrbitSites.of(get_parent())
	if not ready_ or mail.boat.aboard or sites == null or not sites.rocket_unlocked():
		return -1
	var p: Vector3 = mail.boat.lumi.global_position
	var quay: int = int(mail.cfg["stops"][int(cfg["quay"])])
	if _by_islet(islet_now(), p) or (mail.hubs[quay] * mail.lane.radius).distance_to(p) < 340.0:
		return -1
	if loaded() and mail.boat.global_position.distance_to(p) < mail.BACK_M:
		return -1
	return quay


func trail_target() -> Variant:
	if not ready_:
		return null
	if trail_site() >= 0:
		var sites: OrbitSites = OrbitSites.of(get_parent())
		return sites.rocket_spot.global_position if sites.rocket_spot.visible else null
	var p: Vector3 = mail.boat.lumi.global_position
	var now: int = islet_now()
	if not loaded() or now >= count() and (mail.boat.aboard or _moor_at(now).distance_to(p) < 60.0):
		return _moor_at(count())
	if mail.boat.aboard:
		return _moor_at(now)
	if _by_islet(now, p):
		var k: int = next_spot(now)
		if k >= 0:
			return _spot_at(now, k)
	return mail.boat.global_position


## The nearest mangrove still to plant; the find comes last.
func next_spot(i: int) -> int:
	var p: Vector3 = mail.boat.lumi.global_position
	var best: int = -1
	var best_m: float = INF
	var last: int = _spots(i).size() - 1
	for k: int in last:
		var m: float = _spot_at(i, k).distance_to(p)
		if not _done(i, k) and m < best_m:
			best_m = m
			best = k
	return best if best >= 0 else (-1 if _done(i, last) else last)


## The hex to clean first where the marker stands, -1 for none.
func trail_hex() -> int:
	var now: int = islet_now()
	if not ready_ or mail.boat.aboard or now >= count() or not loaded() or not _by_islet(now, mail.boat.lumi.global_position):
		return -1
	var k: int = next_spot(now)
	return _spot_hex(now, k) if k >= 0 and not _clean(now, k) else -1


func trail_way() -> Variant:
	var to: Variant = trail_target()
	if not to is Vector3 or not mail.boat.aboard:
		return to
	var p: Vector3 = mail.boat.lumi.global_position
	if p.distance_to(to) < 40.0:
		return to
	if _way == null or _way_to != islet_now():
		return p
	return _way.at(_way.nearest_m(p) + 28.0) * p.length()
