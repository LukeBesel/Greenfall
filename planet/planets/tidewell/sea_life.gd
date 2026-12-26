extends Node3D
## The animals of Tidewell's sea. Fauna (fauna/fauna.gd) lives round a base only; this one goes with
## Lumi over the whole sea, so there is something to see from the mail boat too. Off a clean shore
## there are schools of reef fish, sea turtles that come up to breathe and now and then an eagle ray;
## farther out a pod of dolphins that likes boats, pelicans in a row low over the water, and once Kelp
## Shallows is awake terns that hover, drop into the sea and rise again (two gulls until then). When
## the song under the water is over, its two whales pass far out from time to time. A gull sits on the
## sign Mr. Haddow put up against gulls. On the long sail to Turtle Islet the boat overtakes sea turtles, a few
## more each time, all on their way to the one that lies in a net there ("trek": metres left to the islet).
##
## Names, Codex pages and photos: data/planets/tidewell/fauna.json ("where": "own"). Numbers:
## sea_life.json. Nothing here is saved, except what has been seen (the same lists as Fauna's).
## Everything is a plain point on the globe, drawn in one MultiMesh for each model; no colliders.
## Dev: --tw-sea-now (hardly any waiting between two of a kind), --fauna-planet=0.5 (so much of it is clean).

const Whale := preload("res://planet/planets/tidewell/whale.gd")
const Props := preload("res://planet/planets/tidewell/song_props.gd")
const SHADER := preload("res://art/shaders/fauna.gdshader")
const SEA_SHADER := preload("res://art/shaders/fauna_sea.gdshader")
const PATH: String = "res://planet/planets/tidewell/sea_life.json"
const TERNS_FROM: int = 8        # Kelp Shallows: its site
const LOOK_S: float = 1.5        # seconds between two looks at the water round Lumi
const DEEP: Dictionary = {"reef_fish": 0.13, "sea_turtle": 0.2, "eagle_ray": 0.16, "dolphin": 0.55}
const DAY_ONLY: Array[String] = ["tern", "gull", "pelican"]
const IN_WATER: Array[String] = ["reef_fish", "sea_turtle", "eagle_ray"]
const FLYING: Array[String] = ["tern", "gull", "pelican"]
const SIZE: Dictionary = {"pelican": 1.1, "gull": 1.0, "tern": 1.15, "sea_turtle": 1.0, "dolphin": 1.0, "eagle_ray": 1.0, "reef_fish": 1.0}
const SEEN_M: Dictionary = {"reef_fish": 14.0, "sea_turtle": 24.0, "eagle_ray": 18.0, "dolphin": 60.0, "pelican": 60.0, "tern": 40.0, "gull": 45.0}
const BODY_M: Dictionary = {"reef_fish": 0.5, "sea_turtle": 1.2, "eagle_ray": 1.5, "dolphin": 2.2, "pelican": 1.6, "tern": 0.6, "gull": 0.9}
const LEAP_S: float = 1.15       # a dolphin's time in the air
const LEAP_M: float = 0.95


class One:
	extends RefCounted
	var id: String = ""
	var up := Vector3.UP          # where: a direction from the globe's middle
	var fwd := Vector3.FORWARD    # its heading, along the water
	var h: float = 0.0            # metres over the sea's surface
	var sea: float = 0.0          # the surface there, from the globe's middle
	var sea_t: float = 0.0
	var speed: float = 0.0
	var roll: float = 0.0
	var pitch: float = 0.0        # nose up
	var phase: float = 0.0
	var gait: float = 0.0
	var head: float = 0.0
	var head_yaw: float = 0.0
	var tail: float = 0.0
	var coat: int = 0
	var size: float = 1.0
	var fade: float = 0.0
	var gone: bool = false        # fading out for good
	var t: float = 0.0
	var clock: float = 0.0
	var what: String = ""
	var goal := Vector3.ZERO      # a direction from the globe's middle
	var k: int = 0                # its place in the group
	var side := Vector2.ZERO      # ... in metres: right, ahead
	var fish: Array = []          # a school: [right, down, back, phase]


var cfg: Dictionary = {}
var world: Node
var grove: Node3D
var props: Array[Node] = []      # what Tidewell's jobs stand on the ground (hooks.gd)
var ones: Array[One] = []

var _globe: Node
var _field: SphereField
var _sea: FaunaSea
var _rng := RandomNumberGenerator.new()
var _wait: Dictionary = {}       # kind -> seconds until the next group
var _look_t: float = 0.0
var _wet := PackedInt32Array()   # sea and lagoon cells round Lumi
var _shallow := PackedInt32Array()  # ... clean ones close to land
var _lumi := Vector3.ZERO
var _lumi_was := Vector3.INF
var _lumi_v := Vector3.ZERO
var _night: float = 0.0
var _planet: float = 0.0
var _batches: Dictionary = {}    # model -> MultiMesh
var _counts: Dictionary = {}
var _seen: Dictionary = {}
var _sight_t: float = 1.0
var _whales: Array[Node3D] = []
var _whale_t: float = 60.0
var _whale_age: float = 0.0
var _whale_blow: Array[float] = [0.0, 0.0]
var _sign: Node3D
var _sign_turn: float = 0.0
var _t: float = 0.0
var _photo: Node
var _props_key: int = 0
var _trek_way: RefCounted        # sea_way.gd: the grove's way to Turtle Islet, while he sails it
var _trek_met: Array[int] = []   # groups of turtles he has caught up with on this sail
var _trek_line: Dictionary = {}  # what Juno and Lumi still have to say about them


func _init() -> void:
	name = "SeaLife"
	add_to_group("sea_life")
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_rng.randomize()
	var now: bool = DevHooks.has("tw-sea-now")
	for id: String in DEEP.keys() + FLYING:
		_wait[id] = 0.5 if now else _rng.randf_range(2.0, float(cfg[id]["every_s"][1]) * 0.6)
	if now:
		_whale_t = 1.0


func _ready() -> void:
	world = get_parent()


## Counts of what is out there, for dev tools and tests.
func census() -> Dictionary:
	var out: Dictionary = {}
	for o: One in ones:
		out[o.id] = int(out.get(o.id, 0)) + 1
	if not _whales.is_empty():
		out["whale"] = _whales.size()
	if _sign != null:
		out["sign_gull"] = 1
	return out


## The nearest one of a kind, as a point in the world (INF: none).
func nearest(id: String) -> Vector3:
	var best := Vector3.INF
	for o: One in ones:
		if o.id == id and (best == Vector3.INF or _at(o).distance_to(_lumi) < best.distance_to(_lumi)):
			best = _at(o)
	if id == "whale" and not _whales.is_empty():
		best = _whales[0].global_position
	if id == "sign_gull" and _sign != null:
		best = _sign.global_position
	return best


func _process(delta: float) -> void:
	_t += delta
	if not _find_world():
		return
	delta = minf(delta, 0.1)
	_lumi = (world.get("patch") as Node3D).global_position
	if _lumi_was != Vector3.INF and delta > 0.0:
		var v: Vector3 = (_lumi - _lumi_was) / delta
		if v.length() > 60.0:  # he was put somewhere else
			ones.clear()
			_look_t = 0.0
			v = Vector3.ZERO
		_lumi_v = _lumi_v.lerp(v, minf(delta * 4.0, 1.0))
	_lumi_was = _lumi
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = LOOK_S
		_look()
	_tend_whales(delta)
	_tend_trek()
	if ones.is_empty() and _sign == null and _wet.is_empty():
		if not _counts.is_empty():
			_draw()
		return
	if not _wet.is_empty():
		_come(delta)
	for o: One in ones:
		_move(o, delta)
	for i: int in range(ones.size() - 1, -1, -1):
		var o: One = ones[i]
		o.fade = move_toward(o.fade, 0.0 if o.gone else 1.0, delta * (0.5 if o.id in FLYING else 0.7))
		if o.gone and o.fade <= 0.0:
			ones.remove_at(i)
	_draw()
	_sight_t -= delta
	if _sight_t <= 0.0:
		_sight_t = 0.5
		_sightings()


func _find_world() -> bool:
	if _field != null:
		return is_instance_valid(_globe) and world.get("patch") != null
	var orbit: Variant = world.get("orbit")
	_globe = orbit.get("globe") if orbit else null
	if _globe == null or _globe.get("field") == null or world.get("patch") == null:
		return false
	_field = _globe.get("field")
	_sea = FaunaSea.of(_field)
	return true


# --- The water round Lumi ---------------------------------------------------------------------------

func _sea_r(dir: Vector3) -> float:
	return (_globe.get("terrain") as SphereTerrain).ground(dir).length() - SphereWater.BELOW_LAND


func _at(o: One) -> Vector3:
	return o.up * (o.sea + o.h)


func _gone_m(o: One) -> float:
	return _at(o).distance_to(_lumi)


func _land_clean(c: int) -> bool:
	return _field.is_clean(c) or _field.hex_hub[c] != 0


## Clean enough to swim in: its own trash is gone, or the shore beside it is mostly clean.
func _fair(c: int) -> bool:
	return _field.is_clean(c) or _sea.shore_clean(c, _field.is_water, _field.grid.neighbors, _land_clean)


## Water, and no floating trash within r metres.
func _open(dir: Vector3, r: float) -> bool:
	var c: int = _field.grid.cell_at(dir)
	if not _field.is_water(c):
		return false
	var p: Vector3 = dir * _field.grid.radius_m
	for s: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var cc: int = c if s == Vector3.ZERO else _field.grid.cell_at_from(p + SphereGrid.frame(dir) * s * r, c)
		if not _field.is_water(cc):
			return false
		if s != Vector3.ZERO and cc == c:
			continue
		for pid: int in _field.hex_pieces[cc]:
			if _field.piece_alive[pid] == 1:
				var d: Vector3 = _field.piece_pos[pid]
				if (d - dir * d.dot(dir)).length() < r:
					return false
	return true


func _look() -> void:
	var sky: Node = world.get("sky_director")
	if sky:
		var tod: float = float(sky.get("time_of_day"))
		_night = maxf(1.0 - smoothstep(0.19, 0.27, tod), smoothstep(0.75, 0.83, tod))
	_planet = maxf(Homeward.clean_share(Homeward.current_planet()), DevHooks.get_f("fauna-planet", 0.0))
	_wet.clear()
	_shallow.clear()
	for c: int in _field.grid.cells_within(_lumi.normalized(), float(cfg["near_m"])):
		if not _field.is_water(c):
			continue
		_wet.append(c)
		if _sea.land_rings(c, _field.is_water, _field.grid.neighbors) <= 2 and _fair(c):
			_shallow.append(c)
	for o: One in ones:
		if not o.gone and (_gone_m(o) > float(cfg["keep_m"]) or (_night > 0.6 and o.id in DAY_ONLY)):
			o.gone = true
	_tend_sign()
	_tell_props()
	if _photo == null and world.get("photo") != null and (world.get("photo") as Node).has_signal("captured"):
		_photo = world.get("photo")
		_photo.connect("captured", _on_photo)


# --- Who comes, and when ----------------------------------------------------------------------------

func _stat(key: String) -> bool:
	return int(GameState.stats.get(key, 0)) >= 1


func _groups(id: String) -> int:
	var n: int = 0
	for o: One in ones:
		n += 1 if o.id == id and o.k == 0 else 0
	return n


func _afloat() -> bool:
	return _lumi_v.length() > 3.0 and _field.is_water(_field.grid.cell_at(_lumi))


func _come(delta: float) -> void:
	for id: String in _wait:
		_wait[id] -= delta
		if float(_wait[id]) > 0.0:
			continue
		var c: Dictionary = cfg[id]
		var every: Array = c["every_s"]
		var most: int = int(c["max"])
		if id == "sea_turtle" and (GameState.flags.has("tw_grove") or _stat("tw_grove_quay")):  # the walking forest
			every = c["every_after_grove_s"]
			most = int(c["max_after_grove"])
		if id == "dolphin" and _afloat():
			every = c["every_boat_s"]
		_wait[id] = _rng.randf_range(float(every[0]), float(every[1])) if not DevHooks.has("tw-sea-now") else 3.0
		if _groups(id) >= most or _planet < float(c["planet"]) or (_night > 0.5 and id in DAY_ONLY):
			continue
		if id == "tern" and not HubPlan.woken(TERNS_FROM):
			continue
		if id == "gull" and HubPlan.woken(TERNS_FROM):
			continue
		if not _bring(id, c):
			_wait[id] = minf(float(_wait[id]), 6.0)


func _bring(id: String, c: Dictionary) -> bool:
	if id in IN_WATER:
		return _bring_swimmer(id, c)
	var n: int = _rng.randi_range(int(c["n"][0]), int(c["n"][1]))
	# Along a line past Lumi: from one side of the view to the other.
	var up: Vector3 = _lumi.normalized()
	var ahead: Vector3 = _view_ahead(up)
	var right: Vector3 = ahead.cross(up).normalized()
	for turn: int in 8:
		var way: Vector3 = ahead.rotated(up, _rng.randf_range(-0.7, 0.7) + (PI if turn >= 6 else 0.0))
		var off: float = _rng.randf_range(16.0, 34.0) if id != "pelican" else _rng.randf_range(20.0, 40.0)
		var s: float = 1.0 if _rng.randf() < 0.5 else -1.0
		var mid: Vector3 = (_lumi + way * off).normalized()
		var from: Vector3 = (_lumi + way * off + right * s * (38.0 if id in ["dolphin", "pelican"] else 14.0)).normalized()
		if not _wet_line(from, mid):
			continue
		for k: int in n:
			var o: One = _new(id, k)
			o.fwd = (mid - from).slide(from).normalized()
			var r: Vector3 = o.fwd.cross(from).normalized()
			match id:
				"dolphin": o.side = Vector2(float(k % 2) * 2.4 + _rng.randf_range(-0.3, 0.3), -1.7 * k)
				"pelican": o.side = Vector2(1.05 * k, -2.5 * k)
				_: o.side = Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0))
			o.up = (from * _field.grid.radius_m + r * o.side.x + o.fwd * o.side.y).normalized()
			o.goal = mid
			o.what = "pass" if id in ["dolphin", "pelican"] else "cruise"
			o.clock = -0.45 * k
			o.t = _rng.randf_range(1.0, 5.0)
			o.h = {"dolphin": -1.2, "pelican": 1.1, "tern": 6.0, "gull": 9.0}[id] + (_rng.randf_range(-0.6, 0.6) if id in ["tern", "gull"] else 0.0)
			o.speed = {"dolphin": 5.0, "pelican": 7.0, "tern": 5.5, "gull": 5.0}[id]
			ones.append(o)
		return true
	return false


func _bring_swimmer(id: String, c: Dictionary) -> bool:
	for turn: int in 6:
		if _shallow.is_empty():
			return false
		var cell: int = _shallow[_rng.randi() % _shallow.size()]
		var dir: Vector3 = _in_cell(cell)
		var d: float = (dir * _field.grid.radius_m).distance_to(_lumi.normalized() * _field.grid.radius_m)
		if d > float(c["out_m"]) or d < 5.0 or not _open(dir, 1.0 if id == "reef_fish" else 1.6):
			continue
		var close: bool = false
		for o: One in ones:
			close = close or (o.id in IN_WATER and o.up.distance_to(dir) * _field.grid.radius_m < 6.0)
		if close:
			continue
		var o: One = _new(id, 0)
		o.up = dir
		o.goal = dir
		o.fwd = SphereGrid.frame(dir) * Vector3(sin(o.phase), 0, cos(o.phase))
		o.h = -float(DEEP[id])
		o.what = "swim"
		o.t = _rng.randf_range(4.0, 12.0)
		if id == "reef_fish":
			for k: int in _rng.randi_range(7, 10):
				o.fish.append([_rng.randf_range(-0.65, 0.65), _rng.randf_range(0.0, 0.07), _rng.randf_range(-0.8, 0.8), _rng.randf() * TAU])
		ones.append(o)
		return true
	return false


func _new(id: String, k: int) -> One:
	var o := One.new()
	o.id = id
	o.k = k
	o.phase = _rng.randf() * TAU
	o.coat = _rng.randi() % 3
	o.size = float(SIZE[id]) * _rng.randf_range(0.92, 1.08)
	return o


func _in_cell(cell: int) -> Vector3:
	var c: Vector3 = _field.grid.centers[cell]
	return (c * _field.grid.radius_m + SphereGrid.frame(c) * Vector3(_rng.randf_range(-7.0, 7.0), 0, _rng.randf_range(-7.0, 7.0))).normalized()


func _view_ahead(up: Vector3) -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var ahead: Vector3 = (-cam.global_basis.z).slide(up) if cam else SphereGrid.frame(up).z
	return ahead.normalized() if ahead.length() > 0.05 else SphereGrid.frame(up).z


## Water all the way from a to b?
func _wet_line(a: Vector3, b: Vector3) -> bool:
	for k: int in 7:
		if not _field.is_water(_field.grid.cell_at(a.slerp(b, k / 6.0))):
			return false
	return true


# --- How they move ----------------------------------------------------------------------------------

func _move(o: One, dt: float) -> void:
	o.sea_t -= dt
	if o.sea_t <= 0.0:
		var r: float = _sea_r(o.up)
		o.sea = r if o.sea == 0.0 else lerpf(o.sea, r, 0.5)
		o.sea_t = 0.25
	o.t -= dt
	match o.id:
		"reef_fish": _school(o, dt)
		"sea_turtle": _turtle(o, dt)
		"eagle_ray": _ray(o, dt)
		"dolphin": _dolphin(o, dt)
		"pelican": _pelican(o, dt)
		"tern": _tern(o, dt)
		"gull": _circle(o, dt)


## Turns toward `to` (a direction from the globe's middle) at `rate` radians a second and goes on.
func _steer(o: One, to: Vector3, rate: float, dt: float) -> void:
	var want: Vector3 = (to - o.up).slide(o.up)
	if want.length() * _field.grid.radius_m > 0.3:
		var a: float = o.fwd.signed_angle_to(want.normalized(), o.up)
		var turn: float = clampf(a, -rate * dt, rate * dt)
		o.fwd = o.fwd.rotated(o.up, turn)
		o.roll = lerpf(o.roll, clampf(turn / maxf(dt, 0.001), -1.0, 1.0), minf(dt * 2.5, 1.0))
	else:
		o.roll = lerpf(o.roll, 0.0, minf(dt * 2.5, 1.0))
	_on(o, dt)


func _on(o: One, dt: float) -> void:
	o.up = (o.up + o.fwd * o.speed * dt / _field.grid.radius_m).normalized()
	o.fwd = o.fwd.slide(o.up).normalized()


## How far a swimmer still has to its goal, in metres; a new goal in clean shallow water when it is there.
func _roam(o: One, r: float) -> void:
	if o.up.distance_to(o.goal) * _field.grid.radius_m > 1.2 and _open((o.up + o.fwd * r * 1.6 / _field.grid.radius_m).normalized(), r):
		return
	for turn: int in 8:
		var way: Vector3 = o.fwd.rotated(o.up, _rng.randf_range(-1.2, 1.2) * (1.0 + turn * 0.35))
		var d: float = _rng.randf_range(4.0, 12.0)
		var to: Vector3 = (o.up + way * d / _field.grid.radius_m).normalized()
		var c: int = _field.grid.cell_at(to)
		if _shallow.has(c) and _open(to, r) and _open(o.up.slerp(to, 0.5), r):
			o.goal = to
			return
	o.fwd = o.fwd.rotated(o.up, 0.6)  # nowhere this way: it turns on the spot
	o.goal = o.up


func _school(o: One, dt: float) -> void:
	var d: float = _gone_m(o)
	if d < 3.6 and o.what != "dart":
		o.what = "dart"
		o.t = 1.2
		var away: Vector3 = (_at(o) - _lumi).slide(o.up).normalized()
		o.goal = (o.up + away * 5.0 / _field.grid.radius_m).normalized()
		if not _open(o.goal, 1.0):
			o.goal = o.up
	if o.what == "dart" and o.t <= 0.0:
		o.what = "swim"
	var dart: bool = o.what == "dart"
	if not dart and o.sea_t == 0.25:
		_roam(o, 1.0)
	o.speed = lerpf(o.speed, 2.8 if dart else 0.45, minf(dt * (6.0 if dart else 1.5), 1.0))
	_steer(o, o.goal, 5.0 if dart else 1.1, dt)
	o.roll = 0.0
	o.phase += dt * (24.0 if dart else 8.0)
	o.gait = 0.9 if dart else 0.4


## Slow strokes under the surface; up for a few breaths with the head out, then down out of sight.
func _turtle(o: One, dt: float) -> void:
	if o.what == "trek":
		_trek(o, dt)
		return
	if o.sea_t == 0.25:
		_roam(o, 1.4)
	match o.what:
		"swim":
			o.h = lerpf(o.h, -float(DEEP["sea_turtle"]), minf(dt * 0.8, 1.0))
			o.head = lerpf(o.head, 0.0, minf(dt * 2.0, 1.0))
			if _gone_m(o) < 4.0:
				o.what = "down"
				o.t = _rng.randf_range(5.0, 9.0)
			elif o.t <= 0.0:
				o.what = "up"
				o.t = _rng.randf_range(4.0, 7.0)
				o.clock = 0.0
		"up":
			o.clock += dt
			o.h = lerpf(o.h, -0.035, minf(dt * 1.2, 1.0))
			o.head = lerpf(o.head, -0.42, minf(dt * 1.6, 1.0))
			if o.clock > 1.4 and o.clock - dt <= 1.4:
				_ring(_ahead_of(o, 0.55), 1.5, 2.6)
				_say(o, -14.0)
			if o.t <= 0.0:
				o.what = "swim"
				o.t = _rng.randf_range(12.0, 26.0)
		"down":
			o.h = lerpf(o.h, -0.55, minf(dt * 0.9, 1.0))
			o.head = lerpf(o.head, 0.2, minf(dt * 2.0, 1.0))
			if o.t <= 0.0:
				o.what = "swim"
				o.t = 4.0
	var slow: float = 0.3 if o.what == "up" else (0.95 if o.what == "down" else 0.5)
	o.speed = lerpf(o.speed, slow, minf(dt, 1.0))
	_steer(o, o.goal, 0.5, dt)
	o.roll *= 0.5
	o.pitch = lerpf(o.pitch, clampf((-0.1 if o.what == "down" else 0.0) + (0.1 if o.what == "up" else 0.0), -0.2, 0.2), minf(dt * 1.5, 1.0))
	o.phase += dt * (1.6 + slow * 2.2)
	o.gait = 0.5


## On its way: steady strokes along the boat's way, a little beside it, with the head out every few seconds.
func _trek(o: One, dt: float) -> void:
	if _trek_way == null:
		o.what = "swim"  # he turned back or is there: they go on as the others do
		o.goal = o.up
		return
	o.clock += dt
	if o.sea_t == 0.25:
		var m: float = float(_trek_way.nearest_m(o.up * _field.grid.radius_m)) + 9.0
		var up: Vector3 = _trek_way.at(m)
		var on: Vector3 = (_trek_way.at(m + 4.0) - _trek_way.at(m - 4.0)).slide(up).normalized()
		o.goal = (up + on.cross(up) * o.side.x / _field.grid.radius_m).normalized()
	var breath: bool = fposmod(o.clock, 9.0) < 3.4
	o.h = lerpf(o.h, -0.035 if breath else -float(DEEP["sea_turtle"]), minf(dt * 1.2, 1.0))
	o.head = lerpf(o.head, -0.42 if breath else 0.0, minf(dt * 1.8, 1.0))
	if fposmod(o.clock, 9.0) >= 1.2 and fposmod(o.clock - dt, 9.0) < 1.2 and _gone_m(o) < 40.0:
		_ring(_ahead_of(o, 0.55 * o.size), 1.5, 2.6)
		_say(o, -14.0)
	o.speed = lerpf(o.speed, float(cfg["trek"]["speed"]), minf(dt, 1.0))
	_steer(o, o.goal, 0.6, dt)
	o.roll *= 0.5
	o.pitch = lerpf(o.pitch, 0.08 if breath else 0.0, minf(dt * 1.5, 1.0))
	o.phase += dt * 4.2
	o.gait = 0.7


func _ray(o: One, dt: float) -> void:
	if o.sea_t == 0.25:
		_roam(o, 1.6)
	o.clock += dt
	if o.clock > 55.0 or _gone_m(o) < 2.6:
		o.h = lerpf(o.h, -0.6, minf(dt * 0.8, 1.0))
		o.gone = o.gone or o.h < -0.5
	o.speed = lerpf(o.speed, 0.95, minf(dt, 1.0))
	_steer(o, o.goal, 0.55, dt)
	o.roll *= 0.55
	o.phase += dt * 2.3
	o.gait = 0.42
	o.tail = 0.1


# --- Dolphins --------------------------------------------------------------------------------------

## Past Lumi in leaps, or beside his boat for as long as it goes on.
func _dolphin(o: One, dt: float) -> void:
	o.clock += dt
	var stay: float = float(cfg["dolphin"]["stay_s"])
	var boat: bool = _afloat() and _gone_m(o) < 70.0 and o.clock < stay * 1.6
	if o.sea_t == 0.25:
		if boat:
			var up: Vector3 = _lumi.normalized()
			var on: Vector3 = _lumi_v.slide(up).normalized()
			var right: Vector3 = on.cross(up).normalized()
			var s: float = 1.0 if o.k % 2 == 0 else -1.0
			o.goal = (_lumi + _lumi_v * 0.25 + right * s * (5.0 + 1.3 * (o.k >> 1)) + on * (6.0 - 2.6 * (o.k >> 1))).normalized()
		else:
			o.goal = (o.up + o.fwd * 12.0 / _field.grid.radius_m).normalized()
			if _gone_m(o) > 36.0 and o.clock < stay - 12.0:  # round again, past the other side of him
				var in_: Vector3 = (_lumi.normalized() - o.up).slide(o.up).normalized()
				o.goal = (_lumi + in_.cross(o.up) * 17.0).normalized()
			if o.clock > stay:
				o.gone = true
		_off_the_shore(o)
	var want: float = 5.2
	if boat:
		var gap: float = (o.goal - o.up).slide(o.up).dot(o.fwd) * _field.grid.radius_m
		want = clampf(_lumi_v.length() + gap * 0.5, 2.5, 19.0)
	o.speed = lerpf(o.speed, want, minf(dt * 1.5, 1.0))
	var air: bool = o.what == "leap"
	if air:
		_on(o, dt)
	else:
		if o.side.y > 0.0:
			want = minf(want, 4.0)  # it turns away from the shore
		_steer(o, o.goal, 0.9 if o.side.y == 0.0 else 1.9, dt)
	if air:
		var u: float = 1.0 - o.t / LEAP_S
		var tall: float = LEAP_M * (0.75 + 0.5 * fposmod(o.phase * 7.0 + o.k * 0.37, 1.0) if o.k > 0 else 1.0)
		o.h = -0.28 + (tall + 0.28) * sin(PI * clampf(u, 0.0, 1.0))
		o.pitch = lerpf(0.62, -0.72, smoothstep(0.0, 1.0, u))
		o.roll = lerpf(o.roll, 0.0, minf(dt * 3.0, 1.0))
		if o.t <= 0.0:
			o.what = "under"
			o.t = _rng.randf_range(1.3, 3.2)
			_ring(_ahead_of(o, 0.7), 2.6, 2.2)
	else:
		# Just under the surface: the back and its fin come up between two leaps, never through floating trash.
		if o.sea_t == 0.25:
			o.side.x = 0.0 if _open((o.up + o.fwd * o.speed * 0.3 / _field.grid.radius_m).normalized(), 0.8) else -0.5
			if not _deep(o.up, 3.0):
				o.side.x = -3.0  # out of sight before the water gets too thin
		o.h = lerpf(o.h, -0.34 + 0.2 * sin(o.clock * 1.9 + o.k) + o.side.x, minf(dt * 3.0, 1.0))
		o.pitch = lerpf(o.pitch, 0.12 * cos(o.clock * 1.9 + o.k), minf(dt * 4.0, 1.0))
		if o.t <= 0.0:
			o.t = 0.6
			var there: Vector3 = (o.up + o.fwd * (o.speed * LEAP_S + 1.0) / _field.grid.radius_m).normalized()
			if o.clock > 0.5 and not o.gone and _deep(there, 4.0) and _open(there, 0.9) and _open(o.up, 0.6):  # it never comes down on trash or on land
				o.what = "leap"
				o.t = LEAP_S
				_ring(_ahead_of(o, 0.7), 1.8, 1.8)
				if o.k == 0:
					_say(o, -10.0)
	o.phase += dt * (4.0 + o.speed * 0.5)
	o.gait = 0.35


## Water here and this many metres round it.
func _deep(dir: Vector3, m: float) -> bool:
	if not _field.is_water(_field.grid.cell_at(dir)):
		return false
	var f: Basis = SphereGrid.frame(dir)
	for k: int in 6:
		var a: float = k * TAU / 6.0
		if not _field.is_water(_field.grid.cell_at((dir + (f.x * cos(a) + f.z * sin(a)) * m / _field.grid.radius_m).normalized())):
			return false
	return true


## Land on the way to its goal: the nearest heading that stays in deep water. o.side.y: 1 while it turns away.
func _off_the_shore(o: One) -> void:
	o.side.y = 0.0
	var to: Vector3 = (o.goal - o.up).slide(o.up).normalized()
	for off: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, 3.1]:
		var way: Vector3 = to.rotated(o.up, off)
		var free: bool = true
		for m: float in [5.0, 10.0, 16.0]:
			free = free and _deep((o.up + way * m / _field.grid.radius_m).normalized(), 5.0)
		if free:
			if off != 0.0:
				o.side.y = 1.0
				o.goal = (o.up + way * 12.0 / _field.grid.radius_m).normalized()
			return
	o.side.y = 1.0


# --- Birds over the sea ----------------------------------------------------------------------------

## In a row, a hand's width over the waves; the wingbeats run down the line from the first.
func _pelican(o: One, dt: float) -> void:
	o.clock += dt
	_steer(o, (o.up + o.fwd * 20.0 / _field.grid.radius_m).normalized(), 0.3, dt)
	if o.sea_t == 0.25 and not _field.is_water(_field.grid.cell_at(o.up + o.fwd * 26.0 / _field.grid.radius_m)):
		o.what = "rise"  # land ahead: up and over it
	var beat: bool = fposmod(o.clock, 7.0) < 2.3 or o.what == "rise"
	o.h = lerpf(o.h, 9.0 if o.what == "rise" else 0.75 + 0.18 * sin(o.clock * 0.8), minf(dt * 0.45, 1.0))
	o.gait = lerpf(o.gait, 0.62 if beat else 0.02, minf(dt * 3.5, 1.0))
	o.phase += dt * (6.5 if beat else 0.8)
	o.pitch = lerpf(o.pitch, 0.18 if o.what == "rise" else 0.0, minf(dt * 1.5, 1.0))
	if o.clock > 26.0:
		o.gone = true


## High over the water in wide rings (gulls).
func _circle(o: One, dt: float) -> void:
	o.clock += dt
	var turn: float = 0.32 if o.k % 2 == 0 else -0.27
	o.fwd = o.fwd.rotated(o.up, turn * dt)
	o.roll = lerpf(o.roll, turn * 1.2, minf(dt, 1.0))
	o.speed = 5.0
	_on(o, dt)
	var beat: bool = fposmod(o.clock + o.phase * 0.1, 8.0) < 2.2
	o.gait = lerpf(o.gait, 0.5 if beat else 0.03, minf(dt * 3.0, 1.0))
	o.phase += dt * (9.0 if beat else 0.5)
	o.h += sin(o.clock * 0.35) * 0.25 * dt
	_keep_by(o)


## Birds that stay: they drift along with Lumi over the sea.
func _keep_by(o: One) -> void:
	if o.sea_t == 0.25 and _gone_m(o) > 46.0:
		var back: Vector3 = (_lumi.normalized() - o.up).slide(o.up).normalized()
		o.fwd = o.fwd.slerp(back, 0.12).slide(o.up).normalized()


## Cruise, hang in the air on quick wings with the head down, drop, and rise again.
func _tern(o: One, dt: float) -> void:
	o.clock += dt
	match o.what:
		"cruise":
			o.speed = lerpf(o.speed, 5.6, minf(dt * 1.5, 1.0))
			o.h = lerpf(o.h, 5.6 + 0.9 * sin(o.clock * 0.5 + o.k), minf(dt * 0.7, 1.0))
			if o.sea_t == 0.25 and (o.up.distance_to(o.goal) * _field.grid.radius_m < 5.0 or _rng.randf() < 0.02):
				o.goal = _over_water()
			_steer(o, o.goal, 1.1, dt)
			o.pitch = lerpf(o.pitch, 0.0, minf(dt * 3.0, 1.0))
			o.head = lerpf(o.head, 0.35, minf(dt * 3.0, 1.0))  # it looks at the water all the time
			o.phase += dt * 15.0
			o.gait = lerpf(o.gait, 0.6, minf(dt * 4.0, 1.0))
			if o.t <= 0.0:
				o.t = 0.7
				if _gone_m(o) > 6.0 and _open(o.up, 1.6):
					o.what = "hover"
					o.t = _rng.randf_range(1.6, 3.4)
		"hover":
			o.speed = lerpf(o.speed, 0.15, minf(dt * 2.6, 1.0))
			_on(o, dt)
			o.h += sin(o.clock * 3.0) * 0.12 * dt
			o.roll = lerpf(o.roll, 0.0, minf(dt * 4.0, 1.0))
			o.pitch = lerpf(o.pitch, 0.42, minf(dt * 3.0, 1.0))
			o.head = lerpf(o.head, 1.25, minf(dt * 4.0, 1.0))
			o.phase += dt * 27.0
			o.gait = lerpf(o.gait, 0.85, minf(dt * 5.0, 1.0))
			if o.t <= 0.0:
				if _rng.randf() < 0.65 and _open(o.up, 1.2):
					o.what = "drop"
					o.t = 3.0
					o.speed = 0.9
				else:
					o.what = "cruise"
					o.t = _rng.randf_range(2.0, 6.0)
		"drop":
			var fall: float = clampf((3.0 - o.t) * 7.0, 1.5, 11.0)
			o.h -= fall * dt
			_on(o, dt)
			o.pitch = lerpf(o.pitch, -1.35, minf(dt * 9.0, 1.0))
			o.head = lerpf(o.head, 0.0, minf(dt * 8.0, 1.0))
			o.gait = 0.55
			o.phase = lerp_angle(fposmod(o.phase, TAU), PI * 0.5, minf(dt * 12.0, 1.0))  # both wings held up and back
			if o.h < -0.12:
				_ring(o.up * o.sea, 1.5, 1.7)
				o.what = "wet"
				o.t = _rng.randf_range(0.45, 0.8)
				o.h = -0.9
		"wet":
			if o.t <= 0.0:
				o.what = "rise"
				o.h = -0.05
				o.pitch = 0.7
				o.t = 2.4
				o.speed = 1.6
				_ring(o.up * o.sea, 1.0, 1.4)
				if o.k == 0:
					_say(o, -12.0)
		"rise":
			o.speed = lerpf(o.speed, 4.0, minf(dt * 1.2, 1.0))
			o.h += 2.3 * dt
			_on(o, dt)
			# Halfway up it shakes the water off.
			o.roll = sin(o.clock * 42.0) * 0.35 * clampf(1.0 - absf(o.t - 1.5) * 4.0, 0.0, 1.0)
			o.pitch = lerpf(o.pitch, 0.32, minf(dt * 3.0, 1.0))
			o.phase += dt * 24.0
			o.gait = 0.9
			if o.t <= 0.0:
				o.what = "cruise"
				o.goal = _over_water()
				o.t = _rng.randf_range(4.0, 12.0)
	_keep_by(o)


func _over_water() -> Vector3:
	var up: Vector3 = _lumi.normalized()
	for turn: int in 6:
		var way: Vector3 = _view_ahead(up).rotated(up, _rng.randf_range(-1.1, 1.1) * (1.0 + turn * 0.4))
		var to: Vector3 = (_lumi + way * _rng.randf_range(12.0, 34.0)).normalized()
		if _field.is_water(_field.grid.cell_at(to)):
			return to
	return _field.grid.centers[_wet[_rng.randi() % _wet.size()]] if not _wet.is_empty() else up


# --- The whales of the song -------------------------------------------------------------------------

## The song is over: both are out there, and from time to time they pass far off, breathe, and go down.
func _song_done() -> bool:
	return _stat("tw_song_deep") and (_stat("tw_song_log") or bool(GameState.flags.get("tw_harbour_answered", false)))


func _tend_whales(delta: float) -> void:
	if _whales.is_empty():
		_whale_t -= delta
		if _whale_t > 0.0:
			return
		_whale_t = 5.0
		if _song_done() and not _wet.is_empty() and _bring_whales():
			_whale_t = _rng.randf_range(float(cfg["whales"]["every_s"][0]), float(cfg["whales"]["every_s"][1]))
		return
	_whale_age += delta
	var stay: float = float(cfg["whales"]["stay_s"])
	for k: int in _whales.size():
		var w: Node3D = _whales[k]
		var up: Vector3 = w.global_position.normalized()
		var on: Vector3 = w.global_basis.z.slide(up).normalized()
		_set_whale(w, up * _field.grid.radius_m + on * float(cfg["whales"]["speed"]) * delta, on)
		_whale_blow[k] -= delta
		if _whale_blow[k] <= 0.0 and _whale_age < stay - 6.0:
			_whale_blow[k] = _rng.randf_range(9.0, 14.0)
			w.blow()
	if _whale_age > stay and _whale_age - delta <= stay:
		for w: Node3D in _whales:
			w.dive(1.0)
	if _whale_age > stay + 14.0:
		for w: Node3D in _whales:
			w.queue_free()
		_whales.clear()


func _bring_whales() -> bool:
	var up: Vector3 = _lumi.normalized()
	var ahead: Vector3 = _view_ahead(up)
	var c: Dictionary = cfg["whales"]
	for turn: int in 10:
		var way: Vector3 = ahead.rotated(up, _rng.randf_range(-0.6, 0.6) * (1.0 + turn * 0.4))
		var mid: Vector3 = (_lumi + way * _rng.randf_range(float(c["from_m"][0]), float(c["from_m"][1]))).normalized()
		var on: Vector3 = way.cross(mid).normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
		var there: bool = true
		for m: float in [-60.0, -30.0, 0.0, 30.0, 60.0, 90.0]:
			var cell: int = _field.grid.cell_at((mid * _field.grid.radius_m + on * m).normalized())
			there = there and _field.is_water(cell) and _sea.is_sea(cell, _field.is_water, _field.grid.neighbors) \
				and _sea.land_rings(cell, _field.is_water, _field.grid.neighbors) >= FaunaSea.FAR_RINGS
		if not there:
			continue
		for k: int in 2:
			var w: Node3D = Whale.new()
			add_child(w)
			w.setup(float(c["sizes"][k]))
			_set_whale(w, mid * _field.grid.radius_m + on * (-40.0 - 13.0 * k) + way * 12.0 * k, on)
			w.dive(1.0)
			w.swim(float(c["speed"]))
			w.get_tree().create_timer(1.0 + 2.5 * k).timeout.connect(func() -> void:
				if is_instance_valid(w):
					w.dive(0.1))
			_whales.append(w)
			_whale_blow[k] = 6.0 + 3.5 * k
		_whale_age = 0.0
		return true
	return false


# --- The turtles on their way ------------------------------------------------------------------------

## The way he sails now, if it leads to the islet with the turtle in the net; else null.
func _way_to_her() -> RefCounted:
	if grove == null or not is_instance_valid(grove) or not grove.ready_ or not grove.loaded() or not grove.active() or not grove.mail.boat.aboard:
		return null
	var to: int = grove.islet_now()
	return grove._way if grove._way_to == to and to < grove.count() and grove._find(to) == "turtle" else null


func _tend_trek() -> void:
	_trek_way = _way_to_her()
	if _trek_way == null:
		_trek_met.clear()
		_trek_line = {}
		return
	if not _trek_line.is_empty():
		var banter: Node = world.get_node_or_null("Banter")
		if banter == null or banter.call("aside", _trek_line):
			_trek_line = {}
	var c: Dictionary = cfg["trek"]
	var here: float = _trek_way.nearest_m(_lumi)
	for g: int in (c["left_m"] as Array).size():
		var m: float = float(_trek_way.length_m()) - float(c["left_m"][g])
		if g in _trek_met or m < here + 20.0 or m > here + float(c["see_m"]):
			continue
		_trek_met.append(g)
		_bring_trek(m, int(c["n"][g]))
		if g == 1:
			_trek_line = {"id": "tw_trek", "beats": [{"juno": tr("Turtles. They're going our way.")}]}
		elif g == 5:
			_trek_line = {"id": "tw_trek", "beats": [{"lumi": tr("All of them to the same islet.")}, {"juno": tr("Then somebody there needs them. Or us.")}]}


## n of them round a point of the way: on both sides of the boat's lane, one behind the other.
func _bring_trek(m: float, n: int) -> void:
	var beside: Array = cfg["trek"]["beside_m"]
	for k: int in n:
		var at: float = m - 3.6 * floorf(k * 0.5)
		var up: Vector3 = _trek_way.at(at)
		var on: Vector3 = (_trek_way.at(at + 4.0) - _trek_way.at(at - 4.0)).slide(up).normalized()
		var o: One = _new("sea_turtle", k + 1)  # not counted among those that live here
		o.side.x = _rng.randf_range(float(beside[0]), float(beside[1])) * (1.0 if k % 2 == 0 else -1.0)
		o.up = (up + on.cross(up) * o.side.x / _field.grid.radius_m).normalized()
		if not _field.is_water(_field.grid.cell_at(o.up)):
			continue
		o.fwd = on.slide(o.up).normalized()
		o.goal = o.up
		o.h = -float(DEEP["sea_turtle"])
		o.size *= float(cfg["trek"]["size"])
		o.what = "trek"
		o.clock = _rng.randf_range(0.0, 9.0)
		o.speed = float(cfg["trek"]["speed"])
		ones.append(o)


func _set_whale(w: Node3D, at: Vector3, ahead: Vector3) -> void:
	var up: Vector3 = at.normalized()
	ahead = ahead.slide(up).normalized()
	w.global_transform = Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), up * _sea_r(up))


# --- The gull on the sign ---------------------------------------------------------------------------

func _tend_sign() -> void:
	_sign = null
	if grove == null or not is_instance_valid(grove):
		return
	var things: Dictionary = grove.get("_things")
	if things.is_empty():
		return
	var islets: Array = (grove.get("cfg") as Dictionary).get("islets", [])
	for i: int in islets.size():
		if str(islets[i].get("find", "")) != "sign":
			continue
		var k: int = (grove.call("_spots", i) as Array).size() - 1
		var id: String = "%d:%d" % [i, k]
		if things.has(id) and bool(grove.call("_done", i, k)):  # it stands up again
			_sign = things[id]


# --- What they leave on the water, and their voices ---------------------------------------------------

func _ahead_of(o: One, m: float) -> Vector3:
	return (o.up * o.sea + o.fwd * m).normalized() * o.sea


func _ring(at: Vector3, size_m: float, time_s: float) -> void:
	if at.distance_to(_lumi) > 60.0:
		return
	var up: Vector3 = at.normalized()
	var ring: Node3D = Props.ring(size_m, time_s)
	add_child(ring)
	ring.global_transform = Transform3D(SphereGrid.frame(up), at)
	(ring.get_child(0) as Node3D).position.y = 0.03


## Its own recorded call, when the game has one.
func _say(o: One, db: float) -> void:
	var v: String = str(FaunaRules.def(o.id).get("voice", ""))
	if v != "" and Audio.has_sound(v) and _gone_m(o) < 45.0:
		Audio.play_at(v, _at(o), _rng.randf_range(0.95, 1.05), db)


# --- Drawing ----------------------------------------------------------------------------------------

func _model(o: One) -> String:
	return o.id + "_fly" if o.id in FLYING else o.id


func _draw() -> void:
	_counts.clear()
	for o: One in ones:
		if o.what == "wet" or o.sea == 0.0:
			continue
		var s: float = o.size * smoothstep(0.0, 1.0, o.fade)
		if s <= 0.01:
			continue
		var b := Basis(o.fwd.cross(o.up).normalized(), o.up, -o.fwd)
		if o.id == "reef_fish":
			for f: Array in o.fish:
				var ph: float = f[3]
				var p: Vector3 = _at(o) + b * Vector3(float(f[0]) + sin(_t * 0.9 + ph) * 0.2, -float(f[1]), float(f[2]) + cos(_t * 0.7 + ph * 1.3) * 0.18)
				_put("reef_fish", Transform3D((b * Basis(Vector3.UP, sin(_t * 1.3 + ph) * 0.25)).scaled_local(Vector3.ONE * s * (0.8 + 0.06 * ph)), p),
					Fauna.pack_custom(o.phase + ph, o.gait, 0.0, 0.0, int(ph) % 3, 0.0), o.h - float(f[1]))
			continue
		b = b * Basis(Vector3.RIGHT, o.pitch) * Basis(Vector3.BACK, o.roll)
		_put(_model(o), Transform3D(b.scaled_local(Vector3.ONE * s), _at(o)), Fauna.pack_custom(o.phase, o.gait, o.head_yaw, o.head, o.coat, o.tail), 1.0 if o.id in FLYING else o.h)
	if _sign != null and is_instance_valid(_sign) and _night < 0.7:
		_sign_turn = lerpf(_sign_turn, sin(_t * 0.31) * 0.9 + sin(_t * 0.83) * 0.5, 0.03)
		var there := Transform3D(Basis(Vector3.UP, 2.2), Vector3(0.1, 1.76, 0.07))
		_put("gull", _sign.global_transform * there, Fauna.pack_custom(0.0, 0.0, _sign_turn, -0.1, 0, 0.1))
	for model: String in _batches:
		var mm: MultiMesh = _batches[model].multimesh
		var n: int = int(_counts.get(model, 0))
		if mm.visible_instance_count != n:
			mm.visible_instance_count = n
		if n > 0:
			(_batches[model] as MultiMeshInstance3D).custom_aabb = AABB(_lumi - Vector3.ONE * 130.0, Vector3.ONE * 260.0)


func _put(model: String, xf: Transform3D, custom: Color, h: float = 1.0) -> void:
	var k: int = int(_counts.get(model, 0))
	var mm: MultiMesh = _batch(model).multimesh
	if k >= mm.instance_count:
		return
	mm.set_instance_transform(k, xf)
	mm.set_instance_custom_data(k, custom)
	if h != 1.0:  # a swimmer: the shader wants to know how deep it lies
		mm.set_instance_color(k, Color(1, 1, 1, h))
	_counts[model] = k + 1


func _batch(model: String) -> MultiMeshInstance3D:
	if _batches.has(model):
		return _batches[model]
	var id: String = model.trim_suffix("_fly")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true  # without them the shader reads black (fauna.gd, _batch)
	mm.mesh = FaunaModels.mesh(model)
	mm.instance_count = 32 if id == "reef_fish" else 8
	for i: int in mm.instance_count:
		mm.set_instance_color(i, Color.WHITE)
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.name = "Sea_" + model
	mi.multimesh = mm
	mi.layers = 1 | FaunaRig.LAYER
	var mat := ShaderMaterial.new()
	mat.shader = SHADER if id in FLYING else SEA_SHADER
	var coats: Array = FaunaRules.def(id).get("coats", ["#ffffff"])
	var pal := PackedVector3Array()
	for k: int in 8:
		var c := Color.html(str(coats[k % coats.size()]))
		pal.append(Vector3(c.r, c.g, c.b))
	mat.set_shader_parameter("coats", pal)
	FaunaModels.dress(mat, mm.mesh, model)
	if not (id in FLYING):
		mat.render_priority = 1  # after the sea itself
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mat
	add_child(mi)
	_batches[model] = mi
	return mi


# --- Seen, and photographed --------------------------------------------------------------------------

## Fauna's search for props leaves the globe out, and Tidewell's jobs stand on the globe: their corals
## under nets, letters, seedlings and buoys go in by hand, or a lizard walks about inside a net.
func _tell_props() -> void:
	var fa: Fauna = _fauna()
	if fa == null or not fa._space_done:
		return
	var key: int = hash(fa.space.get_instance_id())
	for r: Node in props:
		key = hash([key, r.get_child_count()])
	if key == _props_key:
		return
	_props_key = key
	for r: Node in props:
		fa.space.scan(r)


func _fauna() -> Fauna:
	return world.get("fauna") as Fauna


func _sightings() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var intro: Variant = world.get("intro")
	if cam == null or Loader.busy() or (intro is Intro and (intro as Intro).busy()):
		return
	for o: One in ones:
		if _seen.has(o.id) or o.gone or o.fade < 0.9 or o.what == "wet" or o.h < -0.6:
			continue
		if _gone_m(o) < float(SEEN_M[o.id]) and cam.is_position_in_frustum(_at(o)):
			_seen[o.id] = true
			_mark(o.id)


## Fauna keeps the lists and tells the player; with no base near there is none, so this does the same.
func _mark(id: String) -> void:
	var fa: Fauna = _fauna()
	if fa != null:
		fa.mark_seen(id)
		return
	if not _keep_in("fauna_seen", id):
		return
	GameState.inc_stat("animals_spotted")
	Codex.unlock("animals:" + id)
	EventBus.toast.emit(tr("New sighting: %s. It's in the Codex now.") % tr(str(FaunaRules.def(id).get("name", id))), "hint")


func _keep_in(list: String, id: String) -> bool:
	if not (GameState.flags.get(list) is Array):
		GameState.flags[list] = []
	if id in GameState.flags[list]:
		return false
	(GameState.flags[list] as Array).append(id)
	return true


func _on_photo(_path: String) -> void:
	var cam: Camera3D = _photo.call("camera") if _photo.has_method("camera") else get_viewport().get_camera_3d()
	if cam == null:
		return
	var got: Array[String] = []
	for o: One in ones:
		if o.id in got or o.gone or o.what == "wet" or o.h < -0.6 or not cam.is_position_in_frustum(_at(o)):
			continue
		var d: float = cam.global_position.distance_to(_at(o))
		if float(BODY_M[o.id]) / maxf(d * 2.0 * tan(deg_to_rad(cam.fov) * 0.5), 0.001) >= 0.04:
			got.append(o.id)
	for id: String in got:
		_photographed(id)


func _photographed(id: String) -> void:
	var fa: Fauna = _fauna()
	if fa != null:
		fa.record_photo(id)
		return
	_mark(id)
	if not _keep_in("fauna_photos", id):
		return
	GameState.inc_stat("animal_photos")
	Collection.grant("pic_" + id, true)
	_photo.call("toast", tr("Photo taken: %s. It's in your Collection.") % tr(str(FaunaRules.def(id).get("name", id))))
