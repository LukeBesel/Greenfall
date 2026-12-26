class_name OchreLastHaul
extends Node3D
## The last order: the end of Ochre's story (docs/planets/OCHRE.md "The last order"). With Sam's lamps
## lit, the old haul truck OH-7 calls. One order is left in his book, load 42, and he can't roll any
## more. Lumi loads his little brother OH-3 at Slag Dunes and Spring Terraces and leads him along the
## lit roads by the Flats and Mirror Field to the truck stop, where load 42 becomes a garden.
##
## OH-3 drives by himself while Lumi is anywhere near. Stones and gates lie on his road: whoever goes
## ahead and clears them keeps him rolling. Now and then a crate falls off behind him. Nothing is timed.
##
## The card's steps are in route.json with "trail": "haul" and "part": call | load | drive | garden.
## OchreLampLine owns this node and hands those steps on. Every step counts in GameState.stats[key].
## Saved: GameState.flags[STATE] = {"at": metres, "done": [snags], "off": metres of a fallen crate or
## -1, "load_glass"/"load_green"/"garden": "0110.."}.

const STATE: String = "ochre_haul"
const DONE: String = "ochre_load_42"            # the garden stands, the last scene was shown
const FIRST_STEP: String = "ochre_haul_call"
const ROADS: Array = [["ochre_road_2_6"], ["ochre_road_7_2"], ["ochre_road_4_7"], ["ochre_road_5_4", "ochre_road_0_5"]]
const STOPS: Array[int] = [6, 2, 7, 4, 5]      # the bases he calls at
const DRIVES: Array[String] = ["ochre_haul_1", "ochre_haul_2", "ochre_haul_3", "ochre_haul_4"]
const TENTHS: int = 10                          # a drive counts in tenths of its way
const LOADS: Dictionary = {"load_glass": 0, "load_green": 1}  # what is loaded, and at which stop
const PIECES: int = 6
const SPEED: float = 10.0
const SPEED_LED: float = 13.0                   # with Lumi well ahead of him
const NEAR_M: float = 320.0                     # further off than this he waits for Lumi
const SNAG_EVERY: float = 210.0
const SNAG_KINDS: Array[String] = ["stone", "gate", "stone", "crate"]
const STOP_SHORT: float = 11.0                  # his nose is 6 m before his middle
const USE_M: float = 3.4
const CLEAR_M: float = 7.0                      # half his length, and a step
const CAB := Vector3(-6.4, 0.0, -10.3)           # before OH-7's cab, in the truck stop's own frame (hubs.gd truck_stop)
const OH7 := Vector3(-19.0, 0.0, -18.0)
const OH7_YAW: float = -0.55

var line: OchreLampLine
var truck: Node3D

var _path := PackedVector3Array()   # unit directions
var _along := PackedFloat32Array()  # metres from the start
var _stop_m: Array[float] = []      # where each of STOPS is on the path (his halt)
var _leave_m: Array[float] = []     # where he waits to be loaded: the start of the next road
var _snags: Array[Dictionary] = []  # {"m", "kind"}
var _snag_nodes: Dictionary = {}    # index -> Node3D
var _state: Dictionary = {}
var _speed: float = 0.0
var _t: float = 0.0
var _dust_t: float = 0.0
var _horn_t: float = 0.0
var _things: Dictionary = {}        # "part:index" -> Node3D, the crates, pots and beds to press E at
var _cargo: Array[Node3D] = []
var _cab: Node3D
var _fallen: Node3D
var _busy: bool = false
var _film_in: float = -1.0          # seconds until the last scene (-1: none is due)


func setup(p_line: OchreLampLine) -> void:
	line = p_line
	name = "OchreLastHaul"
	_state = GameState.flags.get(STATE, {})
	for k: String in ["load_glass", "load_green", "garden"]:
		_state[k] = str(_state.get(k, "")).rpad(PIECES, "0")
	# A save gives whole numbers back as 3.0, and a list that holds 3.0 does not have(3).
	_state["done"] = (_state.get("done", []) as Array).map(func(i: Variant) -> int: return int(i))
	_recount()
	_state["off"] = float(_state.get("off", -1.0))
	_plan()
	_state["at"] = float(_state.get("at", 0.0))
	if _path.is_empty():
		_skip_roads()


## A piece counts when it lands on his bed. A game closed while it flew had it loaded but not counted,
## and with nothing left to load the card stood still for good.
func _recount() -> void:
	for k: String in LOADS:
		if str(_state[k]).contains("1"):
			GameState.stats["ochre_" + k] = maxi(int(GameState.stats.get("ochre_" + k, 0)), str(_state[k]).count("1"))


## Whether the story has come this far. Before it nothing of this is seen.
func open() -> bool:
	return bool(GameState.flags.get(OchreLampLine.DONE, false))


# --- The way ------------------------------------------------------------------------------------

func _plan() -> void:
	var pts := PackedVector3Array()
	var stops: Array[int] = [0]
	var leaves: Array[int] = [0]
	for leg: int in ROADS.size():
		var road: PackedVector3Array = _leg(leg)
		if road.is_empty():
			_path = PackedVector3Array()
			return
		if leg > 0:
			pts.append_array(_round(STOPS[leg], pts[pts.size() - 1], road[0]))
			leaves.append(pts.size())
		pts.append_array(road)
		stops.append(pts.size() - 1)
	leaves.append(pts.size() - 1)
	_path = pts
	_along.resize(pts.size())
	for i: int in range(1, pts.size()):
		_along[i] = _along[i - 1] + pts[i - 1].angle_to(pts[i]) * line.land.terrain.R
	for i: int in stops.size():
		_stop_m.append(_along[stops[i]])
		_leave_m.append(_along[leaves[i]])
	for leg: int in ROADS.size():
		var m: float = _leave_m[leg] + 110.0
		while m < _stop_m[leg + 1] - 90.0:
			_snags.append({"m": m, "kind": SNAG_KINDS[_snags.size() % SNAG_KINDS.size()]})
			m += SNAG_EVERY


## One drive's road from the base it leaves to the base it reaches. The road from Mirror Field runs
## into the one from the depot: from there on he follows that one.
func _leg(leg: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	if ROADS[leg].any(func(key: String) -> bool: return line._road_of({"key": key}) < 0):
		return out
	var from: Vector3 = line.land.hub_dirs[STOPS[leg]]
	var to: Vector3 = line.land.hub_dirs[STOPS[leg + 1]]
	for key: String in ROADS[leg]:
		var r: int = line._road_of({"key": key})
		var road: PackedVector3Array = (line.land.roads[r] as PackedVector3Array).duplicate()
		if out.is_empty():
			if road[road.size() - 1].angle_to(from) < road[0].angle_to(from):
				road.reverse()
			out = road
			continue
		if road[0].angle_to(to) < road[road.size() - 1].angle_to(to):
			road.reverse()
		var at: int = 0
		for i: int in road.size():
			if road[i].angle_to(out[out.size() - 1]) < road[at].angle_to(out[out.size() - 1]):
				at = i
		out.append_array(road.slice(at + 1))
	return out


## Round a base's pad from the end of one road to the start of the next, the short way.
func _round(site: int, a: Vector3, b: Vector3) -> PackedVector3Array:
	var up: Vector3 = line.land.hub_dirs[site]
	var fa: Vector3 = (a - up * a.dot(up))
	var fb: Vector3 = (b - up * b.dot(up))
	var turn: float = fa.normalized().signed_angle_to(fb.normalized(), up)
	var out := PackedVector3Array()
	var n: int = int(absf(turn) * fa.length() * line.land.terrain.R / OchreHinter.SEG_M)
	for i: int in range(1, n):
		var k: float = float(i) / n
		var r: float = lerpf(fa.length(), fb.length(), k)
		out.append((up + fa.normalized().rotated(up, turn * k) * r).normalized())
	return out


func _dir_at(m: float) -> Vector3:
	var hi: int = clampi(_along.bsearch(m), 1, _path.size() - 1)
	var span: float = maxf(_along[hi] - _along[hi - 1], 0.001)
	return _path[hi - 1].slerp(_path[hi], clampf((m - _along[hi - 1]) / span, 0.0, 1.0))


## A place on the road, +Z the way he drives.
func _frame_at(m: float) -> Transform3D:
	var a: Vector3 = _dir_at(minf(m + 3.0, _along[_along.size() - 1]))
	var b: Vector3 = _dir_at(maxf(m - 3.0, 0.0))
	var pa: Vector3 = line.land.mesh_ground(a)
	var pb: Vector3 = line.land.mesh_ground(b)
	var up: Vector3 = _dir_at(m)
	var z: Vector3 = (pa - pb).normalized()
	var x: Vector3 = up.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z).orthonormalized(), (pa + pb) * 0.5 + up * 0.08)


## `m` metres along his road, `off` metres (x to his left, y ahead) beside it, on the ground.
func _beside(m: float, off: Vector2) -> Transform3D:
	var f: Transform3D = _frame_at(m)
	var up: Vector3 = f.origin.normalized()
	var dir: Vector3 = (f.origin + f.basis.x * off.x + f.basis.z * off.y).normalized()
	return Transform3D(Basis(f.basis.z.slide(up).normalized().cross(up) * -1.0, up, f.basis.z.slide(up).normalized()).orthonormalized(), line.land.mesh_ground(dir))


## The truck stop's own frame (null while nobody is near enough for it to stand).
func _stop_frame() -> Variant:
	var sites: OrbitSites = OrbitSites.of(line.get_parent())
	var p: SitePrefab = sites.sm.prefab(5) if sites != null and sites.sm != null else null
	return p.global_transform if p != null and p.is_built and p.is_inside_tree() else null


func _on_stop(local: Vector3) -> Variant:
	var f: Variant = _stop_frame()
	if f == null:
		return null
	var dir: Vector3 = ((f as Transform3D) * local).normalized()
	return Transform3D((f as Transform3D).basis.orthonormalized(), line.land.terrain.ground(dir))


## The six beds stand in a bow before OH-7's bumper; the middle stays free for the lizard.
static func bed_at(i: int) -> Vector3:
	var side: float = [-9.5, -6.5, -3.5, 3.5, 6.5, 9.5][i]
	return OH7 + Basis(Vector3.UP, OH7_YAW) * Vector3(15.0 - absf(side) * 0.12, 0.0, side)  # clear of the rocket on its pad


# --- What the card counts ------------------------------------------------------------------------

func _save() -> void:
	GameState.flags[STATE] = _state


## Roads of an older save's ground lead elsewhere: there he has brought the load already.
func _skip_roads() -> void:
	for k: String in LOADS:
		GameState.stats["ochre_" + k] = PIECES
	for k: String in DRIVES:
		GameState.stats[k] = TENTHS


func _drive() -> int:
	for leg: int in DRIVES.size():
		if int(GameState.stats.get(DRIVES[leg], 0)) < TENTHS:
			return leg
	return DRIVES.size()


## How far he may go now: to the end of the drive the card asks for, or round to where he is loaded.
func _limit() -> float:
	var def: Dictionary = _step()
	if str(def.get("part")) == "drive":
		return _stop_m[DRIVES.find(str(def["key"])) + 1]
	return _leave_m[_drive()] if _drive() < DRIVES.size() else _leave_m[STOPS.size() - 1]


func _step() -> Dictionary:
	var steps: Objectives = line.get_parent().get("objectives") as Objectives
	if steps == null or steps.step >= steps.chain.size():
		return {}
	var def: Dictionary = steps.chain[steps.step]
	return def if str(def.get("trail")) == "haul" else {}


func _count_drive() -> void:
	var leg: int = _drive()
	if leg >= DRIVES.size():
		return
	var len_m: float = _stop_m[leg + 1] - _leave_m[leg]
	var k: float = (float(_state["at"]) - _leave_m[leg]) / len_m
	var there: bool = float(_state["at"]) > _stop_m[leg + 1] - 14.0  # Lumi may be standing on his last metres
	var n: int = TENTHS if there else clampi(int(k * TENTHS), 0, TENTHS - 1)
	if n > int(GameState.stats.get(DRIVES[leg], 0)):
		GameState.stats[DRIVES[leg]] = n
		_save()
		if n == TENTHS:
			Audio.play("fanfare", 1.0, -10.0)


# --- OH-3 ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if line == null or not open() or not is_instance_valid(line.land.focus):
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		_tend()
	if truck != null:
		_roll(delta)
	if _film_in >= 0.0:
		_film_in -= delta
		if _film_in < 0.0:
			if _may_film():
				_farewell()
			else:
				_film_in = 0.3


func _build_truck() -> void:
	truck = Node3D.new()
	truck.name = "OH3"
	add_child(truck)
	OchreHaulTruck.mount(truck, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO), "Truck")
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.0, 4.0, 11.4)
	shape.shape = box
	shape.position = Vector3(0, 2.2, 0)
	body.add_child(shape)
	truck.add_child(body)
	for x: float in [-1.9, 1.9]:
		var lamp := SpotLight3D.new()
		lamp.light_color = OchreLampLine.WARM.lerp(Color.WHITE, 0.4)
		lamp.light_energy = 4.0
		lamp.spot_range = 34.0
		lamp.spot_angle = 26.0
		lamp.shadow_enabled = false
		lamp.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.12), Vector3(x, 2.4, 6.2))
		truck.add_child(lamp)
	for i: int in PIECES * 2:
		var piece: Node3D = _piece("glass" if i < PIECES else "pot", i)
		piece.position = _bed_place(i)
		truck.add_child(piece)
		_cargo.append(piece)
	truck.global_transform = _frame_at(float(_state["at"]))
	_show_cargo()


func _bed_place(i: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3(-1.5 + 1.5 * (i % 3), 3.35, 1.4 - 1.35 * (i / 3))


func _show_cargo() -> void:
	var planted: int = str(_state["garden"]).count("1")
	for i: int in _cargo.size():
		var load_: String = str(_state["load_glass" if i < PIECES else "load_green"])
		_cargo[i].visible = load_[i % PIECES] == "1" and i % PIECES >= planted and not (float(_state["off"]) >= 0.0 and i == 0)


func _roll(delta: float) -> void:
	var at: float = _state["at"]
	var lumi: Vector3 = line.land.focus.global_position
	var to_lumi: Vector3 = lumi - truck.global_position
	var ahead: float = to_lumi.dot(truck.global_basis.z)
	var want: float = 0.0
	var stop_at: float = _limit()
	var next: int = _next_snag()
	if next >= 0:
		stop_at = minf(stop_at, float(_snags[next]["m"]) - STOP_SHORT)
	if float(_state["off"]) < 0.0 and to_lumi.length() < NEAR_M and at < stop_at - 0.05:
		want = lerpf(SPEED, SPEED_LED, clampf((ahead - 20.0) / 40.0, 0.0, 1.0))
		want = minf(want, 0.6 + (stop_at - at) * 0.9)
		if ahead > 0.0 and ahead < 11.0 and absf(to_lumi.dot(truck.global_basis.x)) < 3.4:
			want = 0.0  # Lumi stands before his wheels
	_speed = move_toward(_speed, want, delta * (4.0 if want > _speed else 9.0))
	if _speed < 0.02:
		return
	var before: float = at
	at = minf(at + _speed * delta, stop_at)
	_state["at"] = at
	for i: int in _snags.size():  # a bump: a crate goes over the tailgate
		if _snags[i]["kind"] == "crate" and float(_snags[i]["m"]) > before and float(_snags[i]["m"]) <= at and not (_state["done"] as Array).has(i):
			(_state["done"] as Array).append(i)
			_state["off"] = maxf(at - 13.0, 0.0)
			EventBus.toast.emit(tr("A crate fell off the truck."), "info")
			Audio.play("clank", 0.8, -6.0)
			_show_cargo()
			_save()
	truck.global_transform = _frame_at(at)
	truck.global_position += truck.global_basis.y * sin(at * 1.7) * 0.03 * clampf(_speed / SPEED, 0.0, 1.0)
	_count_drive()
	bring_rocket()
	_dust_t -= delta
	if _dust_t <= 0.0 and to_lumi.length() < 120.0:
		_dust_t = 0.35
		Vfx.burst("dust", truck.to_global(Vector3(randf_range(-2.0, 2.0), 0.3, -5.0)), Color(0.75, 0.5, 0.34, 0.6), 0.9)


## The stone or gate he comes to next (crates fall, they don't lie in the way).
func _next_snag() -> int:
	for i: int in _snags.size():
		if _snags[i]["kind"] != "crate" and float(_snags[i]["m"]) > float(_state["at"]) and not (_state["done"] as Array).has(i):
			return i
	return -1


# --- Things to press E at --------------------------------------------------------------------------

## Four things a second: what should stand near Lumi, stands.
func _tend() -> void:
	var def: Dictionary = _step()
	var over: bool = bool(GameState.flags.get(DONE, false))
	if not _path.is_empty() and truck == null and (over or not def.is_empty()):
		_build_truck()
	var use: Interactables = line.get_parent().get("interactables") as Interactables
	if use == null:
		return
	if _cab == null and str(def.get("part")) == "call" and _on_stop(CAB) != null:
		_cab = _anchor(use, _on_stop(CAB), func() -> String: return tr("%s   answer OH-7") % "E", _answer)
	if truck != null:
		_tend_snags(use)
		_tend_fallen(use)
	for part: String in LOADS:
		if not _path.is_empty() and str(def.get("part")) == "load" and str(def["key"]) == "ochre_" + part and _speed < 0.02:
			for i: int in PIECES:
				if str(_state[part])[i] == "0" and not _things.has("%s:%d" % [part, i]):
					var side: float = -7.0 if i % 2 == 0 else 7.0
					@warning_ignore("integer_division")
					var xf: Transform3D = _beside(_leave_m[int(LOADS[part])], Vector2(side, -5.5 + 5.0 * (i / 2)))
					var words := func() -> String: return (tr("%s   load the crate") if part == "load_glass" else tr("%s   load the plant")) % "E"
					var thing: Node3D = _anchor(use, xf, words, _load_piece.bind(part, i))
					thing.add_child(_piece("glass" if part == "load_glass" else "pot", i))
					_things["%s:%d" % [part, i]] = thing
	if str(def.get("part")) == "garden" and not str(_state["garden"]).contains("0") and _things.has("garden:5") and not over and not _busy:
		_end_soon()  # the game was closed during the last scene
	if str(def.get("part")) == "garden" or str(_state["garden"]).contains("1") or over:
		_tend_garden(use, str(def.get("part")) == "garden")


## `words` is asked for each time it is shown: the thing outlives a change of the language.
func _anchor(use: Interactables, xf: Transform3D, words: Callable, on_use: Callable) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_transform = xf
	# Free, like the bin: a bale beside the stone took E, up and down again, and OH-3 stood for good.
	use.mark_build(use.register(n, USE_M, words, on_use, func() -> bool: return not _busy), true)
	return n


func _drop(n: Node3D) -> void:
	var use: Interactables = line.get_parent().get("interactables") as Interactables
	if use != null:
		use.unregister(n)


func _answer() -> void:
	GameState.stats["ochre_haul_call"] = 1
	Audio.play("beep", 0.6, -5.0)
	Vfx.burst("sparkle", _cab.global_position + _cab.global_basis.y * 2.0, OchreLampLine.WARM, 1.0)
	_drop(_cab)
	_save()


func _tend_snags(use: Interactables) -> void:
	var lumi: Vector3 = line.land.focus.global_position
	for i: int in _snags.size():
		if _snags[i]["kind"] == "crate":
			continue
		var cleared: bool = (_state["done"] as Array).has(i)
		var near: bool = (_dir_at(float(_snags[i]["m"])) * line.land.terrain.R).distance_to(lumi) < 420.0
		if not near and _snag_nodes.has(i):
			_drop(_snag_nodes[i])
			(_snag_nodes[i] as Node3D).queue_free()
			_snag_nodes.erase(i)
		elif near and not _snag_nodes.has(i):
			var stone: bool = _snags[i]["kind"] == "stone"
			var n: Node3D
			if cleared:
				n = Node3D.new()
				add_child(n)
				n.global_transform = _frame_at(float(_snags[i]["m"]))
			else:
				var words := func() -> String: return (tr("%s   roll the stone aside") if stone else tr("%s   open the gate")) % "E"
				n = _anchor(use, _frame_at(float(_snags[i]["m"])), words, _clear_snag.bind(i))
			n.add_child(_stone(i) if stone else _gate())
			_snag_nodes[i] = n
			if cleared:
				_set_snag(i, 1.0)


func _clear_snag(i: int) -> void:
	if (_state["done"] as Array).has(i):
		return
	(_state["done"] as Array).append(i)
	_drop(_snag_nodes[i])
	_save()
	Audio.play("clank" if _snags[i]["kind"] == "gate" else "thud", 0.7, -5.0)
	(_snag_nodes[i] as Node3D).create_tween().tween_method(func(k: float) -> void: _set_snag(i, k), 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE)


## 0: in the way, 1: out of it.
func _set_snag(i: int, k: float) -> void:
	if not _snag_nodes.has(i):
		return
	var it: Node3D = (_snag_nodes[i] as Node3D).get_child(0)
	if _snags[i]["kind"] == "stone":
		var side: float = 1.0 if i % 2 == 0 else -1.0
		it.position = Vector3(side * 6.2 * k, 0.75, 0.0)
		it.rotation = Vector3(0.3, float(i), -side * 4.4 * k)
	else:
		(it.get_node("Pole") as Node3D).rotation.z = deg_to_rad(80.0) * k


func _tend_fallen(use: Interactables) -> void:
	if float(_state["off"]) >= 0.0 and _fallen == null and truck != null:
		_fallen = _anchor(use, _beside(float(_state["off"]), Vector2(1.6, 0.0)), func() -> String: return tr("%s   put the crate back") % "E", _put_back)
		var box: Node3D = _piece("glass", 0)
		box.rotation.y = 0.7
		_fallen.add_child(box)


func _put_back() -> void:
	if _fallen == null:
		return
	var gone: Node3D = _fallen
	_drop(gone)
	_toss(gone, 0, func() -> void:
		_fallen = null
		_state["off"] = -1.0
		_show_cargo()
		_save())


func _load_piece(part: String, i: int) -> void:
	if str(_state[part])[i] == "1":
		return
	var bits: String = _state[part]
	bits[i] = "1"
	_state[part] = bits
	var thing: Node3D = _things["%s:%d" % [part, i]]
	_things.erase("%s:%d" % [part, i])
	_drop(thing)
	_save()
	_toss(thing, i + (0 if part == "load_glass" else PIECES), func() -> void:
		GameState.stats["ochre_" + part] = str(_state[part]).count("1")
		_show_cargo())


## Up in a bow onto the truck's bed.
func _toss(thing: Node3D, place: int, then: Callable) -> void:
	var a: Transform3D = thing.global_transform
	var tw: Tween = thing.create_tween()
	tw.tween_method(func(k: float) -> void:
		var b: Transform3D = truck.global_transform * Transform3D(Basis(), _bed_place(place))
		thing.global_transform = a.interpolate_with(b, k)
		thing.global_position += a.basis.y * sin(k * PI) * 3.0, 0.0, 1.0, 0.8)
	tw.tween_callback(func() -> void:
		Audio.play("thud", 1.2, -8.0)
		thing.queue_free()
		then.call())


# --- The garden -----------------------------------------------------------------------------------

func _tend_garden(use: Interactables, asked: bool) -> void:
	if _on_stop(CAB) == null:
		return
	for i: int in PIECES:
		if _things.has("garden:%d" % i):
			continue
		var planted: bool = str(_state["garden"])[i] == "1"
		if not planted and not asked:
			continue
		var xf: Transform3D = _on_stop(bed_at(i))
		var bed: Node3D
		if planted:
			bed = Node3D.new()
			add_child(bed)
			bed.global_transform = xf
		else:
			bed = _anchor(use, xf, func() -> String: return tr("%s   plant it here") % "E", _plant.bind(i))
		bed.add_child(_bed(i))
		(bed.get_child(0).get_node("Plant") as Node3D).scale = Vector3.ONE * (1.0 if planted else 0.001)
		(bed.get_child(0).get_node("Plant") as Node3D).visible = planted
		_things["garden:%d" % i] = bed


func _plant(i: int) -> void:
	if str(_state["garden"])[i] == "1":
		return
	var bits: String = _state["garden"]
	bits[i] = "1"
	_state["garden"] = bits
	var bed: Node3D = _things["garden:%d" % i]
	_drop(bed)
	var plant: Node3D = bed.get_child(0).get_node("Plant")
	plant.visible = true
	plant.create_tween().tween_property(plant, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.play("chime", 0.8 + 0.08 * bits.count("1"), -7.0)
	Vfx.burst("sparkle", bed.global_position + bed.global_basis.y * 0.8, Color(0.7, 1.0, 0.6), 0.9)
	_show_cargo()
	_save()
	if bits.count("1") == PIECES:
		_end_soon()
	else:
		GameState.stats["ochre_garden"] = bits.count("1")


## The last plant stands a moment before the last scene.
func _end_soon() -> void:
	_busy = true
	_film_in = 1.6


## Not under an open screen: behind the pause menu the scene played out unseen, and the film's end then
## left the HUD hidden for good. Nor under Juno's robots page, which any_screen_open() does not count.
## Nor behind the loading screen: the world runs there already, and after a game closed in the scene its
## beginning went by unseen. Not away from the garden either.
func _may_film() -> bool:
	var world: Node = line.get_parent()
	if Loader.active or StoryScene.juno_open(world):
		return false
	var orbit: SliceOrbit = world.get("orbit") as SliceOrbit
	if orbit != null and (orbit.any_screen_open() or (orbit.sites != null and orbit.sites.hop != null and orbit.sites.hop.flying)):
		return false
	var oh7: Variant = _on_stop(OH7)
	return oh7 != null and (oh7 as Transform3D).origin.distance_to(line.land.focus.global_position) < 200.0 and not StoryScene.busy(world)


## The evening at the truck stop: OH-7, his garden and the lit road behind. The step is done when it ends.
func _farewell() -> void:
	var world: Node = line.get_parent()
	var lines: Array = PlanetFiles.read("ochre", "story.json").get("load_42", [])
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	StoryScene.stand_still(world)  # he may be on the run again since the last plant
	film.cam.far = 7000.0
	film.fade_to(1.0, 0.6)
	await film.hold(0.7)
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var frozen: bool = sky.frozen if sky != null else false
	if sky != null:
		sky.time_of_day = OchreLampSwitch.DUSK
		sky.spin = sky.phase_for(OchreLampSwitch.DUSK, (_things["garden:0"] as Node3D).global_position)
		sky.frozen = true
	var sites: OrbitSites = OrbitSites.of(world)
	var ship: Node3D = sites.hop.parked() if sites != null else null
	var unseen: Dictionary = {}  # mesh -> its layers: the parked rocket stands right before the garden
	if ship != null:  # its "visible" is set again every half second (OrbitSites._sync_rocket)
		for g: Node in ship.find_children("*", "GeometryInstance3D", true, false):
			unseen[g] = (g as GeometryInstance3D).layers
			LiveLayers.put(g as GeometryInstance3D, 0)
	_frame_garden(film.cam)
	await film.hold(0.6)
	film.fade_to(0.0, 1.2)
	await film.hold(1.8)
	Audio.play("beep", 0.55, -4.0)
	for i: int in lines.size():
		film.wren(tr(str(lines[i])))
		if await film.hold(5.0):
			break
	GameState.flags[DONE] = true
	GameState.stats["ochre_garden"] = PIECES
	if sky != null:
		sky.frozen = frozen
	for g: Variant in unseen:
		if is_instance_valid(g):
			LiveLayers.put(g as GeometryInstance3D, int(unseen[g]))
	EventBus.toast.emit(tr("Load 42: delivered."), "reward")
	Audio.play("fanfare", 1.0, -8.0)
	await film.end()
	_busy = false


## Low before the garden, OH-7 behind it, slowly drawing back (Reduced motion: one still, half way).
func _frame_garden(cam: Camera3D) -> void:
	var f: Transform3D = _stop_frame()
	var b := Basis(Vector3.UP, OH7_YAW)
	var up: Vector3 = f.basis.y.normalized()
	var a: Vector3 = f * (OH7 + b * Vector3(27.0, 3.2, 10.0))
	var z: Vector3 = f * (OH7 + b * Vector3(38.0, 6.5, 15.0))
	var at: Vector3 = f * (OH7 + b * Vector3(6.0, 4.0, 0.0))
	cam.fov = 52.0
	if Settings.reduced_motion:
		cam.look_at_from_position(a.lerp(z, 0.5), at, up)
		return
	cam.look_at_from_position(a, at, up)
	cam.create_tween().tween_method(func(k: float) -> void:
		cam.look_at_from_position(a.lerp(z, k), at, up), 0.0, 1.0, 20.0).set_trans(Tween.TRANS_SINE)


# --- What the things look like ----------------------------------------------------------------------

func _mesh_node(m: Mesh, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	if mat != null:
		mi.material_override = mat
	return mi


func _kit(seed_v: int, build: Callable) -> MeshInstance3D:
	var b := KitMesh.Builder.new(4200 + seed_v, OchreSites.KIT_PALETTE, "repaired")
	build.call(b)
	return KitMesh.instance(b, "repaired", false)


## A crate of Glass bricks, or a young plant in its pot. Its foot is the origin.
func _piece(kind: String, i: int) -> Node3D:
	var n := Node3D.new()
	if kind == "glass":
		n.add_child(_kit(1, func(b: KitMesh.Builder) -> void: KitProps.crate(b, KitMesh.xf(Vector3.ZERO), Vector3(1.15, 0.75, 1.0))))
		for k: int in 3:
			var brick := BoxMesh.new()
			brick.size = Vector3(0.3, 0.16, 0.8)
			var mi: MeshInstance3D = _mesh_node(brick, _glass())
			mi.position = Vector3(-0.34 + 0.34 * k, 0.82, 0.0)
			n.add_child(mi)
		return n
	n.add_child(_kit(2, func(b: KitMesh.Builder) -> void: b.cyl("paint:#a4532f", 0.42, 0.6, KitMesh.xf(Vector3(0, 0.3, 0)), 0.04, 14)))
	var plant: Node3D = _green(i % PIECES, 0.55)
	plant.position.y = 0.55
	n.add_child(plant)
	return n


func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.72, 0.4)
	m.roughness = 0.12
	m.emission_enabled = true
	m.emission = Color(1.0, 0.6, 0.25)
	m.emission_energy_multiplier = 0.25
	return m


func _green(i: int, s: float) -> Node3D:
	var mesh: ArrayMesh
	match i:
		0, 5: mesh = OchreProps.palm(1 + i)
		1: mesh = OchreProps.agave(1)
		2: mesh = OchreProps.aloe(1)
		3: mesh = OchreProps.aloe(2)
		_: mesh = OchreProps.agave(2)
	var mi: MeshInstance3D = _mesh_node(mesh)
	mi.scale = Vector3.ONE * s * (0.35 if i in [0, 5] else 1.5)
	mi.rotation.y = i * 1.3
	return mi


## A round bed: a ring of Glass bricks, dark earth, and the plant ("Plant") once it is set.
func _bed(i: int) -> Node3D:
	var n := Node3D.new()
	var earth: MeshInstance3D = _kit(3, func(b: KitMesh.Builder) -> void: b.cyl("paint:#4a2c1d", 1.05, 0.3, KitMesh.xf(Vector3(0, 0.08, 0)), 0.05, 18))
	n.add_child(earth)
	var brick := BoxMesh.new()
	brick.size = Vector3(0.62, 0.42, 0.24)
	var glass: StandardMaterial3D = _glass()
	for k: int in 11:
		var mi: MeshInstance3D = _mesh_node(brick, glass)
		var a: float = TAU * k / 11.0
		mi.transform = Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 1.12, 0.14, cos(a) * 1.12))
		n.add_child(mi)
	var plant := Node3D.new()
	plant.name = "Plant"
	plant.position.y = 0.2
	plant.add_child(_green(i, 1.9 if i in [0, 5] else 1.25))
	n.add_child(plant)
	return n


func _stone(i: int) -> Node3D:
	var mi: MeshInstance3D = _mesh_node(OchreProps.boulder(1 + i % 3), OchreHinterProps.rock_mat())
	mi.scale = Vector3.ONE * 1.7
	mi.position = Vector3(0, 0.75, 0)
	mi.rotation = Vector3(0.3, float(i), 0.0)
	return mi


## A mine gate: two posts and a striped pole across the road, its counterweight on the left.
func _gate() -> Node3D:
	var n := Node3D.new()
	n.add_child(_kit(5, func(b: KitMesh.Builder) -> void:
		for x: float in [-3.5, 3.5]:
			b.box("dark_steel", Vector3(0.34, 1.5, 0.34), KitMesh.xf(Vector3(x, 0.6, 0.0)), 0.03)))
	var pole: MeshInstance3D = _kit(6, func(b: KitMesh.Builder) -> void:
		b.box("hazard", Vector3(7.2, 0.2, 0.12), KitMesh.xf(Vector3(3.5, 0, 0)), 0.02)
		b.box("dark_steel", Vector3(0.7, 0.5, 0.3), KitMesh.xf(Vector3(-0.5, 0, 0)), 0.04))
	pole.name = "Pole"
	pole.position = Vector3(-3.5, 1.25, 0.24)
	n.add_child(pole)
	return n


# --- What the card asks (OchreLampLine hands "trail": "haul" steps on) -----------------------------

func trail_site(def: Dictionary) -> int:
	var sites: OrbitSites = OrbitSites.of(line.get_parent())
	if sites == null or not sites.rocket_unlocked():
		return -1
	var pos: Vector3 = line.land.focus.global_position
	var to: int = int(def.get("from", 5))
	if str(def.get("part")) in ["load", "drive"] and not _path.is_empty():
		var at: Vector3 = _dir_at(float(_state["at"])) * line.land.terrain.R
		if at.distance_to(pos) < 700.0:
			return -1
		for s: int in STOPS:  # he may be half way: the base nearest to him
			if line._to_base(at, s) < line._to_base(at, to) - 150.0:
				to = s
	return -1 if line._to_base(pos, to) < 320.0 else to


## Where to go, and whether E is wanted there.
func _mark(def: Dictionary) -> Array:
	if _path.is_empty() and str(def.get("part")) in ["load", "drive"]:
		return [null, false]  # no such roads (_skip_roads): the card still shows each of these steps for a moment
	match str(def.get("part")):
		"call":
			return [_cab.global_position, true] if is_instance_valid(_cab) else [_pad(5), false]
		"garden":
			return _nearest("garden") if _on_stop(CAB) != null else [_pad(5), false]
		"load":
			var crate: Array = _nearest(str(def["key"]).trim_prefix("ochre_"))
			return crate if crate[0] != null else [_frame_at(_leave_m[_drive()]).origin, false]
	if is_instance_valid(_fallen):
		return [_fallen.global_position, true]
	var at: float = _state["at"]
	var next: int = _next_snag()
	if next >= 0 and float(_snags[next]["m"]) < minf(at + 260.0, _limit()):
		return [_frame_at(float(_snags[next]["m"])).origin, true]
	return [_beside(minf(ceilf((at + 40.0) / 60.0) * 60.0, _limit()), Vector2(6.0, 0.0)).origin, false]  # out of his way


func _pad(site: int) -> Vector3:
	return line.land.terrain.ground(line.land.hub_dirs[site])


func _nearest(part: String) -> Array:
	var pos: Vector3 = line.land.focus.global_position
	var best: Variant = null
	for i: int in PIECES:
		var key: String = "%s:%d" % [part, i]
		if _things.has(key) and str(_state[part])[i] == "0":
			var p: Vector3 = (_things[key] as Node3D).global_position
			if best == null or p.distance_to(pos) < (best as Vector3).distance_to(pos):
				best = p
	return [best, best != null]


func trail_target(def: Dictionary) -> Variant:
	return _mark(def)[0]


## For the test player: whether E is wanted at the marker.
func trail_press(def: Dictionary) -> bool:
	return bool(_mark(def)[1])


## For PuzzleHelp (by OchreLampLine). Only the drives: the call, the loading and the garden are a few
## presses side by side, and the garden's film needs Lumi there.
func can_skip_drive(def: Dictionary) -> bool:
	return str(def.get("part")) == "drive" and open() and not _path.is_empty() and truck != null \
		and _drive() < DRIVES.size() and DRIVES[_drive()] == str(def.get("key"))


## OH-3 stands at the end of the drive, from wherever he and Lumi are: what lay on his road is out of
## the way, a crate that fell is back on his bed, and the rocket goes ahead as it does past the middle.
func skip_drive(def: Dictionary) -> void:
	if not can_skip_drive(def):
		return
	var leg: int = _drive()
	var goal: float = _stop_m[leg + 1]
	for i: int in _snags.size():
		if float(_snags[i]["m"]) > goal or (_state["done"] as Array).has(i):
			continue
		if _snag_nodes.has(i):
			_clear_snag(i)
		else:
			(_state["done"] as Array).append(i)
	if is_instance_valid(_fallen):
		_drop(_fallen)
		_fallen.queue_free()
	_fallen = null
	_state["off"] = -1.0
	_speed = 0.0
	if (_dir_at(goal) * line.land.terrain.R).distance_to(line.land.focus.global_position) < CLEAR_M:
		goal -= STOP_SHORT + 2.0  # Lumi stands there: he halts before him, near enough to count (_count_drive)
	_state["at"] = maxf(goal, float(_state["at"]))
	truck.global_transform = _frame_at(float(_state["at"]))
	_show_cargo()
	_save()
	_count_drive()
	line.rocket_to(STOPS[leg + 1])


## Past the middle of a drive the rocket goes on to the base ahead.
func bring_rocket() -> void:
	var leg: int = _drive()
	if leg < DRIVES.size() and int(GameState.stats.get(DRIVES[leg], 0)) >= 5:
		line.rocket_to(STOPS[leg + 1])
