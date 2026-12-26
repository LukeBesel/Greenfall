extends "res://planet/planets/rime/jobs/rime_job.gd"
## Weather Hut: let three weather balloons go and follow them. By the shed Lumi fills one, ties a weather
## box under it and lets it go. It drifts round the base with a long ribbon hanging down, never further
## ahead than he can see: when he stops it circles and waits. The first meets a gust, the second gets its
## ribbon caught on two old snow poles (free it, then walk round the pole), the third carries a lamp and
## stops at a bench with a view. At the end the box comes down on a parachute with the paper of its last
## flight. Afterwards one balloon stays up over the hut.
##
## state(): paths (the way of each flight, points on the ground), flight, stage (balloons_rules.gd),
## s (metres flown), stops (stops of this flight that are behind it).

const Rules := preload("res://planet/planets/rime/jobs/balloons_rules.gd")
const Props := preload("res://planet/planets/rime/jobs/balloons_props.gd")

const YARD := Vector2(-13.5, 1.75)  # the launch stand, in the base's own metres
const GAS := Vector3(-2.1, 0, -0.2)  # the rest from the stand: z to the pad
const TABLE := Vector3(3.1, 0, 0.4)
const STREAMERS := Vector3(1.5, 0, -2.6)
const WAITS_AT_M: float = 2.55  # the neck over the stand, filled and on its line
const BASE_M: float = 43.5  # inside: the base's own snow
const SEE_M: float = 60.0
const GAP_M: float = 2.0
const BOX_Y: float = -0.98
const RIBBON_Y: float = -1.3
const END_M: float = 0.9  # the ribbon's end over the snow
const HUT := Vector3(-5.0, 3.6, -19.5)
const TETHER_M: float = 10.0
const LINGER_S: float = 6.0
const VIEW_PITCH: float = -0.12  # the follow camera's own is steeper: the balloon would be over the picture

var _st: Dictionary = {}  # state(), looked up once
var _k: int = -1  # the flight that is on
var _yard: Node3D
var _wheel: Node3D
var _boxes: Array[Node3D] = []
var _vanes: Array[ShaderMaterial] = []
var _poles: Array[Node3D] = []
var _bench: Node3D

var _path := PackedVector3Array()  # this flight's, a point about every GAP_M
var _length: float = 0.0
var _stops: Array = []
var _balloon: Node3D
var _skin: ShaderMaterial
var _hang: Node3D  # the box under it, swinging
var _ribbon: ShaderMaterial
var _coil: MeshInstance3D
var _tail: MeshInstance3D
var _carried: Node3D
var _fallen: Node3D
var _chute: Node3D
var _tether: Node3D
var _tether_line: ShaderMaterial

var _fill: float = 0.0
var _swelling: bool = false
var _s: float = 0.0
var _pos := Vector3.ZERO  # the neck's place, eased
var _foot := Vector3.ZERO  # the ribbon's end, eased behind it
var _high: float = 0.0
var _turn: float = 0.0
var _circle: float = 0.0
var _gust: float = 0.0
var _gusted: bool = false
var _bob: float = 0.0
var _bell_wait: float = 0.0
var _wound: Dictionary = {}
var _round_at: float = INF
var _hinted: bool = false
var _linger: float = 0.0
var _fall: float = -1.0
var _fall_h: float = 0.0
var _landed: bool = false
var _t: float = 0.0
var _pitch: float = INF  # the camera's before a flight
var _own_view: bool = false  # the player turned the view: it is left alone


# --- The ways ------------------------------------------------------------------------------------------

func plan() -> Array:
	if all_done():
		var p: Vector3 = pad()
		return [[p.x, p.y, p.z, 0], [p.x, p.y, p.z, 0], [p.x, p.y, p.z, 0]]
	var reach: TargetReach = null if on_stage() else TargetReach.for_field(world.get("field") as SphereField)
	var posts: Outposts = null if on_stage() else world.get("outposts") as Outposts
	var used: Array[int] = []
	var paths: Array = []
	var ends: Array = []
	for k: int in int(step["count"]):
		var span: Array = _flight(k)["length"]
		var best: Array = []
		var best_cost: float = INF
		for t: int in 48:
			var way: int = t % 4
			var points: Array = _way(way, float(span[0]) if t % 8 < 4 else float(span[1]), 54.0 + 8.0 * (floori(t / 8.0) % 3), t)
			var cost: float = (60.0 if way in used else 0.0) + _cost(points, reach, posts)
			if cost < best_cost:
				var last: Vector3 = _vec(points[-1])
				if reach == null or reach.reach(last) == "":
					best = points
					best_cost = cost
			if not on_stage():
				if not await _base_frame():
					return []
		if best.is_empty():
			push_warning("[balloons] flight %d has no way" % k)
			best = _way(k % 4, float(span[0]), 54.0, k)
		print("[balloons] flight %d: cost %.0f" % [k, best_cost])
		used.append(_way_of(best))
		paths.append(best)
		var end: Vector3 = _vec(best[-1])
		var hex: int = 0 if on_stage() else (world.get("field") as SphereField).grid.cell_at(end.normalized())
		ends.append([end.x, end.y, end.z, hex])
	state()["paths"] = paths
	return ends


## Points on the ground from the stand out of the yard (way 0, 1: the lane west, 2, 3: the lane south),
## then round the base, one way or the other, `r` metres from its middle.
func _way(way: int, metres: float, r: float, seed_: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + seed_
	var flat: Array[Vector2] = [YARD]
	flat.append_array([Vector2(-17.0, -8.5), Vector2(-27.0, -15.5), Vector2(-38.0, -22.0)] if way < 2 else [Vector2(-11.2, 10.5), Vector2(-5.0, 23.0), Vector2(-1.0, 38.0)])
	var gone: float = 0.0
	for i: int in flat.size() - 1:
		gone += flat[i].distance_to(flat[i + 1])
	var ang: float = flat[-1].angle()
	var turn: float = 1.0 if way % 2 == 0 else -1.0
	while gone < metres:
		var go: float = minf(17.0, maxf(metres - gone, 6.0))
		var rr: float = r + rng.randf_range(-5.0, 5.0)
		ang += turn * go / r
		var next: Vector2 = Vector2.from_angle(ang) * lerpf(flat[-1].length(), rr, 0.7)
		gone += maxf(flat[-1].distance_to(next), 1.0)
		flat.append(next)
	var out: Array = []
	for f: Vector2 in flat:
		var p: Vector3 = _surface(base().to_global(Vector3(f.x, 0, f.y)))
		out.append([p.x, p.y, p.z])
	return out


func _way_of(points: Array) -> int:
	var a: Vector3 = base().to_local(_vec(points[3]))
	var b: Vector3 = base().to_local(_vec(points[5]))
	return (0 if a.x < -20.0 else 2) + (0 if Vector2(a.x, a.z).cross(Vector2(b.x, b.z)) > 0.0 else 1)


## What is wrong with a way: water, walls, steep ground, outposts.
func _cost(points: Array, reach: TargetReach, posts: Outposts) -> float:
	if reach == null:
		return 0.0
	var line: PackedVector3Array = Rules.smooth(_vecs(points), 3.0)
	var mid: Vector3 = base().global_position
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var cost: float = 0.0
	var before: float = 0.0
	for p: Vector3 in line:
		if p.distance_to(mid) < 30.0:
			continue  # the lanes are free
		var up: Vector3 = p.normalized()
		var g: Vector3 = _surface(p)
		if before > 0.0:
			cost += maxf(absf(g.length() - before) - 0.9, 0.0) * 6.0
		before = g.length()
		var why: String = reach.why_ground(up)
		if why != "":
			cost += 12.0 if why == "steep" else 45.0
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(g + up * 14.0, g + up * 0.6, PhysLayers.SOLID))
		if not hit.is_empty():
			cost += 25.0
		if posts != null:
			for s: Dictionary in posts.spots:
				if (world.get("field") as SphereField).hex_center(int(s["hex"])).distance_to(p) < 7.0:
					cost += 20.0
	return cost


static func _vec(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])


static func _vecs(points: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for v: Array in points:
		out.append(_vec(v))
	return out


## The snow there: the base's own patch, or the planet's.
func _surface(at: Vector3) -> Vector3:
	var b: RimeHubSite = base()
	var l: Vector3 = b.to_local(at)
	return base_point(l.x, l.z) if Vector2(l.x, l.z).length() < BASE_M else ground(at)


func _flight(k: int) -> Dictionary:
	return (step["flights"] as Array)[k]


func _line_of(k: int) -> PackedVector3Array:
	var out: PackedVector3Array = Rules.smooth(_vecs((state()["paths"] as Array)[k]), GAP_M)
	for i: int in out.size():
		out[i] = _surface(out[i])
	return out


# --- What stands there --------------------------------------------------------------------------------

func lay_out() -> void:
	_t = 40.0
	_st = state()
	_find_now()
	_yard = Node3D.new()
	_yard.name = "LaunchYard"
	add_child(_yard)
	_yard.global_transform = stand(base_point(YARD.x, YARD.y))
	_yard.add_child(Props.stand())
	var gas: Node3D = _put(Props.gas(Vector3(GAS.x, 0, GAS.z)), GAS)
	gas.rotation.y = PI  # the hose is on the stand's side
	_wheel = gas.get_node("Wheel") as Node3D
	var table: Node3D = _put(Props.table(), TABLE)
	var poles: Node3D = _put(Props.streamers(), STREAMERS)
	for k: int in 3:
		_vanes.append((poles.get_node("Streamer%d" % k) as MeshInstance3D).material_override as ShaderMaterial)
		var box: Node3D = Props.box(str(_flight(k)["skin"]) == "lamp")
		table.add_child(box)
		box.position = Props.shelf(k) + Vector3(0, 0.24 if str(_flight(k)["skin"]) == "lamp" else 0.0, 0)
		_boxes.append(box)
	make_room(_yard.global_position, 5.5)
	_usable_at(_yard, GAS + Vector3(0, 0, 1.0), 2.0, "fill", _open_gas)
	_usable_at(_yard, TABLE + Vector3(0, 0, 0.9), 2.0, "box", _take_box)
	_usable_at(_yard, Vector3(0, 0, 1.9), 2.2, "tie", _tie)
	_usable_at(_yard, STREAMERS + Vector3(0, 0, 0.9), 2.2, "wind", _see_wind)
	_usable_at(_yard, Vector3(0, 0, 1.9), 2.2, "go", _let_go)
	_dress_ways()
	if all_done():
		_dress_boxes("")
		_raise_tether(false)
		return
	_begin()
	_sweep()
	if DevHooks.has("balloons-walk"):  # dev: Lumi plays it with the real keys (with --rime-jobs)
		add_child((load("res://planet/planets/rime/jobs/balloons_walk.gd") as GDScript).new())


func _put(n: Node3D, at: Vector3) -> Node3D:
	_yard.add_child(n)
	n.position = _level(at)
	return n


## On the snow at a place of the yard.
func _level(at: Vector3) -> Vector3:
	return _yard.to_local(_surface(_yard.to_global(at)))


func _usable_at(parent: Node3D, at: Vector3, reach: float, stage: String, on_use: Callable) -> void:
	var n := Node3D.new()
	n.name = "Use_" + stage
	parent.add_child(n)
	n.position = _level(at) if parent == _yard else at
	usable(n, reach, _says_prompt.bind(stage), on_use, _can.bind(stage))


func _says_prompt(stage: String) -> String:
	return tr(str((step["acts"] as Dictionary)[stage]["prompt"]))


## What stands along the ways for good: two snow poles and a bench.
func _dress_ways() -> void:
	if not state().get("paths") is Array:
		return
	for k: int in int(step["count"]):
		var line: PackedVector3Array = _line_of(k)
		var metres: float = Rules.length_of(line)
		for stop: Array in Rules.stops(_flight(k)):
			var at: Vector3 = _on(line, float(stop[0]) * metres)
			make_room(at, 5.0)
			if str(stop[1]) == "look":
				var foot: Vector3 = landmark_foot()
				if foot == Vector3.ZERO:
					return
				_bench = Props.bench()
				add_child(_bench)
				_bench.global_transform = stand(at, foot)
				_usable_at(_bench, Vector3(0, 0, 0.9), 2.4, "look", _look_out)
			else:
				var pole: Node3D = Props.pole(_poles.size())
				add_child(pole)
				pole.global_transform = stand(at, _on(line, float(stop[0]) * metres + 6.0))
				if str(stop[1]) == "snag":
					_usable_at(pole, Vector3.ZERO, 2.6, "snag", _free_ribbon)
				_poles.append(pole)


## No heaps on the ways still to be flown, a few metres each frame.
func _sweep() -> void:
	if on_stage():
		return
	for k: int in int(step["count"]):
		if done(k):
			continue
		var line: PackedVector3Array = _line_of(k)
		for i: int in range(0, line.size(), 2):
			if line[i].distance_to(base().global_position) > 25.0:
				make_room(line[i], 5.0 if i > line.size() - 10 else 3.4)
				if not await _base_frame():
					return


static func _on(line: PackedVector3Array, metres: float) -> Vector3:
	var left: float = maxf(metres, 0.0)
	for i: int in line.size() - 1:
		var d: float = line[i].distance_to(line[i + 1])
		if left <= d:
			return line[i].lerp(line[i + 1], left / maxf(d, 0.01))
		left -= d
	return line[line.size() - 1]


# --- One flight after another ---------------------------------------------------------------------------

func _now() -> int:
	return _k


func _find_now() -> void:
	_k = -1
	for k: int in range(int(step["count"]) - 1, -1, -1):
		if not done(k):
			_k = k


func _stage() -> String:
	return str(_st.get("stage", "fill"))


func _go_to(stage: String) -> void:
	_st["stage"] = stage


func _passed() -> int:
	return int(_st.get("stops", 0))


func _stop_kind() -> String:
	return str(_stops[_passed()][1]) if _passed() < _stops.size() else ""


func _held() -> bool:
	return _passed() < _stops.size() and _s >= float(_stops[_passed()][0]) * _length - 0.01


## Everything of the flight that is on, as state() has it.
func _begin() -> void:
	var k: int = _now()
	if int(_st.get("flight", -1)) != k:
		_st["flight"] = k
		_st["s"] = 0.0
		_st["stops"] = 0
		_go_to("fill")
	_path = _line_of(k)
	_length = Rules.length_of(_path)
	_stops = Rules.stops(_flight(k))
	_s = float(_st.get("s", 0.0))
	_gusted = _s > float(_flight(k).get("gust", 0.0)) * _length
	_wound = {"left": float(step["unwind_turns"]), "wrong": 0.0}
	_round_at = INF
	_hinted = false
	_fall = -1.0
	_landed = false
	_own_view = false
	for n: Node3D in [_balloon, _coil, _tail, _fallen, _carried]:
		if is_instance_valid(n):
			n.queue_free()
	_balloon = null
	_coil = null
	_tail = null
	_fallen = null
	_carried = null
	var stage: String = _stage()
	_dress_boxes(stage)
	_set_vanes()
	if stage == "read":
		_drop_box()
		_fall = 99.0
		return
	_fill = 0.0 if stage == "fill" else 1.0
	_balloon = Node3D.new()
	_balloon.name = "Balloon"
	add_child(_balloon)
	var skin: MeshInstance3D = Props.skin(str(_flight(k)["skin"]), _fill)
	_balloon.add_child(skin)
	_skin = skin.material_override as ShaderMaterial
	_skin.set_shader_parameter("phase", k * 2.1)
	if stage == "tie":
		_carry()
	if stage in ["wind", "go", "fly"]:
		_hang_box()
	if stage == "fly":
		_high = float(_flight(k)["height"])
		_pos = _on(_path, _s) + _on(_path, _s).normalized() * _high
		_foot = _on(_path, _s)
		_unroll()
	else:
		_high = Props.NECK_Y if stage == "fill" else WAITS_AT_M
		_pos = _yard.to_global(Vector3(0, _high, 0))
		_foot = _yard.global_position
		if stage != "fill":
			_unroll()
	_place_balloon()


func _dress_boxes(stage: String) -> void:
	for k: int in _boxes.size():
		_boxes[k].visible = stage in ["", "fill", "box"] or k != _now()


func _hang_box() -> void:
	_hang = Node3D.new()
	_hang.name = "Hang"
	_balloon.add_child(_hang)
	var box: Node3D = Props.box(str(_flight(_now())["skin"]) == "lamp")
	_hang.add_child(box)
	box.position.y = BOX_Y


## The ribbon: on the launch stand it is the line down to the cleat.
func _unroll() -> void:
	var r: MeshInstance3D = Props.ribbon(0.24, 0.45)
	_balloon.add_child(r)
	r.position.y = RIBBON_Y if _stage() != "box" and _stage() != "tie" else 0.0
	_ribbon = r.material_override as ShaderMaterial
	if _stage() != "fly":
		_ribbon.set_shader_parameter("width", 0.05)
		_ribbon.set_shader_parameter("wave", 0.015)


func _carry() -> void:
	_carried = Props.box(str(_flight(_now())["skin"]) == "lamp")
	lumi().add_child(_carried)
	_carried.position = Vector3(0, 1.75, 0)


## The streamers show where this flight goes.
func _set_vanes() -> void:
	var ahead: Vector3 = _on(_path, 34.0) - _path[0]
	var way: Vector3 = (_yard.global_basis.inverse() * ahead).slide(Vector3.UP).normalized()
	for k: int in _vanes.size():
		_vanes[k].set_shader_parameter("to", way * (1.9 - k * 0.25) + Vector3(0, -0.35 - k * 0.05, 0))


func _can(stage: String) -> bool:
	if not due() or _now() < 0 or _swelling:
		return false
	if stage in ["snag", "look"]:
		return _stage() == "fly" and _held() and _stop_kind() == stage and _linger <= 0.0
	if stage == "read":
		return _stage() == "read" and _landed
	return _stage() == stage


# --- What E does ---------------------------------------------------------------------------------------

func _open_gas() -> void:
	if not _can("fill"):
		return
	_swelling = true
	sound("ri_balloons_gas", "steam", 0.8, -9.0)
	sound("ri_balloons_valve", "squeak", 0.8, -10.0)
	_wheel.create_tween().tween_property(_wheel, "rotation:y", TAU * 1.5, 1.6).from(0.0).set_trans(Tween.TRANS_SINE)


func _take_box() -> void:
	if not _can("box"):
		return
	_go_to("tie")
	_carry()
	_dress_boxes("tie")
	sound("ri_balloons_box", "pop", 0.8, -6.0)


func _tie() -> void:
	if not _can("tie"):
		return
	_go_to(Rules.next_stage("tie", _flight(_now())))
	if is_instance_valid(_carried):
		_carried.queue_free()
	_carried = null
	_hang_box()
	(_balloon.get_node("Ribbon") as Node3D).position.y = RIBBON_Y
	_bob = 1.0
	sound("ri_balloons_tie", "thunk", 1.3, -8.0)


func _see_wind() -> void:
	if not _can("wind"):
		return
	_go_to("go")
	sound("ri_balloons_wind", "whoosh", 0.7, -12.0)
	_toward(_on(_path, 34.0), 1.4)


func _let_go() -> void:
	if not _can("go"):
		return
	_go_to("fly")
	_s = 0.0
	_ribbon.set_shader_parameter("width", 0.24)
	_ribbon.set_shader_parameter("wave", 0.45)
	_bob = 1.0
	sound("ri_balloons_go", "whoosh", 0.55, -7.0)
	_wren(0)


func _free_ribbon() -> void:
	if not _can("snag"):
		return
	_loosen()
	sound("ri_balloons_free", "sweep", 1.2, -5.0)


func _loosen() -> void:
	for n: Node3D in [_coil, _tail]:
		if is_instance_valid(n):
			n.queue_free()
	_coil = null
	_tail = null
	_st["stops"] = _passed() + 1
	_bob = 1.0


func _look_out() -> void:
	if not _can("look"):
		return
	_linger = LINGER_S
	sound("ri_balloons_look", "chime", 0.8, -10.0)
	_wren(1)


func _read_box() -> void:
	if not _can("read"):
		return
	var k: int = _now()
	var f: Dictionary = _flight(k)
	read(tr(str(step["page"]["header"])), tr(str(f["title"])), tr(str(f["body"])))
	finish(k)
	_find_now()
	_wren(2, k)
	if is_instance_valid(_fallen):
		_fallen.queue_free()  # box, cloth and cords: nothing stays lying in the snow
	_fallen = null
	if _now() >= 0:
		_begin()
		return
	_dress_boxes("")
	_raise_tether(true)
	_speak(str((step["tether"]["lines"] as Array)[0]))


func _wren(i: int, k: int = -1) -> void:
	_speak(str((_flight(k if k >= 0 else _now())["lines"] as Array)[i]))


func _speak(line: String) -> void:
	if not on_stage():
		StoryArc.speak(world, [tr(line)] as Array[String])


# --- In the air ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _yard == null or lumi() == null:
		return
	delta = minf(delta, 0.1)
	_t += delta
	var at: Vector3 = lumi().global_position
	if is_instance_valid(_tether) and at.distance_to(_tether.global_position) < SEE_M:
		_sway_tether(delta)
	_ease_view(delta)
	if _now() < 0:
		return
	if _swelling:
		_swell(delta)
	if _fall >= 0.0 and not _landed:
		_come_down(delta)
	if _balloon == null or at.distance_to(_pos) > SEE_M:
		return
	_bob = move_toward(_bob, 0.0, delta * 0.5)
	if _stage() == "fly":
		_drift(delta, at)
	elif _stage() != "fill" or _swelling:
		var sway := Vector3(sin(_t * 0.7) * 0.12, _high + sin(_t * 1.1) * 0.05 + sin(_bob * PI) * 0.25, cos(_t * 0.55) * 0.12)
		_pos = _yard.to_global(sway if _fill > 0.7 else Vector3(0, _high, 0))
		_foot = _yard.to_global(Vector3(0, 0.5, 1.3))
	_place_balloon()


func _swell(delta: float) -> void:
	_fill = minf(_fill + delta / float(step["fill_s"]), 1.0)
	_skin.set_shader_parameter("fill", _fill)
	_high = lerpf(Props.NECK_Y, WAITS_AT_M, smoothstep(0.75, 1.0, _fill))
	if _fill >= 1.0:
		_swelling = false
		_go_to("box")
		_unroll()
		_bob = 1.0
		sound("ri_balloons_full", "bloop", 0.6, -8.0)


func _drift(delta: float, at: Vector3) -> void:
	var f: Dictionary = _flight(_now())
	var here: Vector3 = _on(_path, _s)
	var up: Vector3 = here.normalized()
	var behind: float = (at - here).slide(up).length()
	var pace: float = Rules.pace(behind, step)
	var held: bool = _held()
	if _linger > 0.0:
		_linger -= delta
		_show_view(delta)
		if _linger <= 0.0 or behind > 9.0:
			_linger = 0.0
			_st["stops"] = _passed() + 1
	elif held:
		if _stop_kind() in ["snag", "coil"]:
			_hold_ribbon(at)
	else:
		var gust_s: float = float(f.get("gust", 9.0)) * _length
		if not _gusted and _s > gust_s and behind < float(step["follow_m"]):
			_gusted = true
			_gust = 6.0
			_wren(1)
			sound("ri_balloons_gust", "whoosh", 0.6, -5.0)
			Vfx.burst("puff", here + up * 0.4, Color(0.92, 0.96, 1.0, 0.7), 1.6)
		if _gust > 0.0:
			pace *= 0.25
		_s += pace * delta
		if _passed() < _stops.size():
			_s = minf(_s, float(_stops[_passed()][0]) * _length)
		if _held():
			_arrive_at_stop()
	_gust = maxf(_gust - delta, 0.0)
	_st["s"] = _s
	# Where it wants to be: over the way, circling when it waits, wide and fast in the gust.
	here = _on(_path, _s)
	up = here.normalized()
	var idle: float = 1.0 if held or pace < float(step["speed"]) * 0.4 else 0.0
	var wide: float = float(step["wait_circle_m"]) * idle + 5.0 * smoothstep(0.0, 1.5, _gust)
	_circle = lerpf(_circle, wide, 1.0 - exp(-1.2 * delta))
	_turn += delta * (0.55 + 1.7 * smoothstep(0.0, 1.5, _gust))
	var frame: Basis = SphereGrid.frame(up)
	var to: Vector3 = here + (frame.x * cos(_turn) + frame.z * sin(_turn)) * _circle
	var high: float = float(f["height"])
	if f.has("dip"):  # low over the snow for a while
		high -= 4.0 * (1.0 - smoothstep(0.0, 0.13, absf(_s / _length - float(f["dip"]))))
	if held and _stop_kind() in ["snag", "coil"]:
		var ahead: Vector3 = (_on(_path, _s + 6.0) - here).slide(up).normalized()
		to = here + ahead * (2.6 + 0.5 * sin(_t * 1.6)) + frame.x * sin(_t * 0.8) * 0.5
		high = 7.6 + 0.35 * sin(_t * 1.6)
	_high = move_toward(_high, high, delta * 2.0)
	to += up * (_high + sin(_t * 0.8) * 0.2 + sin(_bob * PI) * 0.7)
	_pos = _pos.lerp(to, 1.0 - exp(-1.5 * delta))
	var end: Vector3 = _pos - up * (_pos - here).dot(up)
	_foot = _foot.lerp(end, 1.0 - exp(-1.0 * delta))
	_bell(delta, at, up)
	if _s >= _length - 0.05 and (_pos - here).slide(up).length() < 4.0:
		_let_box_down()


## Whoever touches the ribbon's end rings its little bell.
func _bell(delta: float, at: Vector3, up: Vector3) -> void:
	_bell_wait -= delta
	if _bell_wait <= 0.0 and not _held() and (at - _foot).slide(up).length() < 1.3:
		_bell_wait = 5.0
		_bob = 1.0
		sound("ri_balloons_bell", "ding", 1.5, -13.0)


func _place_balloon() -> void:
	var up: Vector3 = _pos.normalized()
	var frame: Basis = SphereGrid.frame(up)
	_balloon.global_transform = Transform3D(frame, _pos)
	var lean: Vector3 = Vector3.ZERO
	if _stage() == "fly":  # the ribbon and the box drag behind
		lean = frame.inverse() * (_foot - _pos).slide(up)
		lean = lean.limit_length(4.0) * 0.045
	var skin: Node3D = _balloon.get_child(0) as Node3D
	skin.rotation = Vector3(-lean.z + sin(_t * 0.9) * 0.03 * _fill, _t * 0.05, lean.x + cos(_t * 0.7) * 0.03 * _fill)
	if is_instance_valid(_hang):
		_hang.rotation = Vector3(lean.z * 1.6 + sin(_t * 1.5) * 0.06, _t * 0.12, -lean.x * 1.6 + cos(_t * 1.3) * 0.06)
	if _ribbon == null or _stage() == "fill":
		return
	var from: Vector3 = _balloon.get_node("Ribbon").global_position
	var end: Vector3 = _foot
	if _stage() == "fly":
		end = _foot + up * END_M
		if _held() and is_instance_valid(_coil):
			end = _coil.global_position
	_ribbon.set_shader_parameter("to", frame.inverse() * (end - from))


# --- The poles -----------------------------------------------------------------------------------------

func _arrive_at_stop() -> void:
	if _stop_kind() == "look":
		_bob = 1.0
		return
	sound("ri_balloons_snag", "sweep", 0.7, -6.0)
	_bob = 1.0


func _pole() -> Node3D:
	return _poles[_passed()]


## The ribbon hangs on the pole: once over its bar, or wound round it. Lumi has the loose end in his claw
## as soon as he is near, and going round the pole winds it off.
func _hold_ribbon(at: Vector3) -> void:
	var pole: Node3D = _pole()
	var wound: bool = _stop_kind() == "coil"
	if not is_instance_valid(_coil):
		_coil = Props.ribbon(0.2, 0.0)
		pole.add_child(_coil)
		_coil.position.y = Props.HOOK_Y
		_tail = Props.ribbon(0.24, 0.1)
		pole.add_child(_tail)
	var left: float = float(_wound["left"]) if wound else 0.35
	var drop: float = 0.35 + 1.1 * left / float(step["unwind_turns"]) if wound else 0.2
	var coil: ShaderMaterial = _coil.material_override as ShaderMaterial
	coil.set_shader_parameter("turns", maxf(left, 0.02))
	coil.set_shader_parameter("to", Vector3(0, -drop, 0))
	var a: float = left * TAU
	_tail.position = Vector3(cos(a) * 0.13, Props.HOOK_Y - drop, sin(a) * 0.13)
	var l: Vector3 = pole.to_local(at)
	var near: float = Vector2(l.x, l.z).length()
	var end: Vector3 = Vector3(_tail.position.x * 4.0, 0.15 + 0.1 * sin(_t * 1.4), _tail.position.z * 4.0)
	if wound and near < 5.0:
		end = l + Vector3(0, 0.75, 0)
		var now: float = atan2(l.z, l.x)
		if _round_at != INF and near > 0.3 and absf(angle_difference(_round_at, now)) < 1.2:
			_walked_round(-angle_difference(_round_at, now))
		_round_at = now
	else:
		_round_at = INF
	if is_instance_valid(_tail):
		(_tail.material_override as ShaderMaterial).set_shader_parameter("to", end - _tail.position)


func _walked_round(angle: float) -> void:
	if not due() or _stop_kind() != "coil" or not _held():
		return
	var whole: int = floori(float(_wound["left"]) * 3.0)
	Rules.walk_round(_wound, angle, float(step["unwind_turns"]))
	if floori(float(_wound["left"]) * 3.0) < whole:
		sound("ri_balloons_unwind", "tick", 0.8, -10.0)
	if float(_wound["wrong"]) > 0.7 and not _hinted:
		_hinted = true
		EventBus.toast.emit(tr(str(step["acts"]["coil"]["hint"])), "info")
	if float(_wound["left"]) <= 0.0:
		_loosen()
		sound("ri_balloons_free", "sweep", 1.2, -5.0)
		_wren(1)


# --- Down again ----------------------------------------------------------------------------------------

## The gas goes out, a little parachute opens, and the box comes down on it.
func _let_box_down() -> void:
	_go_to("read")
	_fall_h = _high
	_drop_box()
	_fall = 0.0
	if is_instance_valid(_hang):
		_hang.visible = false
	(_balloon.get_node("Ribbon") as Node3D).visible = false
	sound("ri_balloons_chute", "whoosh", 0.8, -7.0)


func _drop_box() -> void:
	_fallen = Node3D.new()
	_fallen.name = "Landed"
	add_child(_fallen)
	var end: Vector3 = _path[_path.size() - 1]
	_fallen.global_transform = stand(end, _path[_path.size() - 4])
	var box: Node3D = Props.box(str(_flight(_now())["skin"]) == "lamp")
	_fallen.add_child(box)
	box.position.y = _rest_y()
	_chute = Props.chute()
	_fallen.add_child(_chute)
	_lay_chute(1.0)
	_usable_at(_fallen, Vector3.ZERO, 2.4, "read", _read_box)
	make_room(end, 5.0)
	_landed = _fall < 0.0 and _balloon == null


func _rest_y() -> float:
	return 0.44 if str(_flight(_now())["skin"]) == "lamp" else 0.24


## The cloth over the box (0) or lying beside it on the snow (1).
func _lay_chute(k: float) -> void:
	if not is_instance_valid(_fallen):
		return
	var box: Node3D = _fallen.get_child(0) as Node3D
	_chute.position = box.position + Vector3(0.0, lerpf(0.75, 0.2 - box.position.y, k), 0.0)
	_chute.rotation = Vector3(0, 0, -1.53 * k)
	_chute.scale = Vector3(lerpf(1.0, 0.13, k), 1.0, 1.0) if k > 0.0 else Vector3.ONE


func _come_down(delta: float) -> void:
	_fall += delta
	var box: Node3D = _fallen.get_child(0) as Node3D
	var open: float = smoothstep(0.1, 1.1, _fall)
	if is_instance_valid(_balloon):  # the skin goes slack and small over the opening cloth
		_fill = lerpf(1.0, 0.3, open)
		_skin.set_shader_parameter("fill", _fill)
		(_balloon.get_child(0) as Node3D).scale = Vector3.ONE * lerpf(1.0, 0.05, smoothstep(0.4, 1.3, _fall))
		if _fall > 1.3:
			_balloon.queue_free()
			_balloon = null
	var y: float = maxf(_fall_h + BOX_Y - 2.5 * maxf(_fall - 0.5, 0.0), _rest_y())
	var on_snow: bool = y <= _rest_y()
	var swing: float = 0.0 if on_snow else sin(_fall * 1.9) * 0.16
	box.position = Vector3(swing * 2.0, y, 0)
	box.rotation = Vector3(0, _fall * 0.3 if not on_snow else box.rotation.y, swing)
	_lay_chute(0.0)
	_chute.rotation.z = swing
	_chute.scale = Vector3.ONE * lerpf(0.05, 1.0, open)
	if on_snow:
		_landed = true
		box.position = Vector3(0, y, 0)
		_fallen.create_tween().tween_method(_lay_chute, 0.0, 1.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		Vfx.burst("puff", _fallen.global_position + _fallen.global_basis.y * 0.3, Color(0.93, 0.96, 1.0, 0.8), 0.9)
		sound("ri_balloons_land", "thud", 1.4, -12.0)


# --- For good ------------------------------------------------------------------------------------------

## One balloon stays up over the hut, with a lamp in it.
func _raise_tether(new: bool) -> void:
	_tether = Node3D.new()
	_tether.name = "Tethered"
	add_child(_tether)
	var g: Vector3 = base_point(HUT.x, HUT.z)
	_tether.global_transform = stand(g)
	var skin: MeshInstance3D = Props.skin("lamp", 1.0)
	_tether.add_child(skin)
	skin.scale = Vector3.ONE * 1.3
	var line: MeshInstance3D = Props.ribbon(0.05, 0.05)
	_tether.add_child(line)
	_tether_line = line.material_override as ShaderMaterial
	var flag: MeshInstance3D = Props.ribbon(0.26, 0.4)
	flag.name = "Flag"
	skin.add_child(flag)
	(flag.material_override as ShaderMaterial).set_shader_parameter("to", Vector3(1.6, -4.0, 0.6))
	_tether.set_meta("up", 0.0 if new else 1.0)
	_sway_tether(0.0)


func _sway_tether(delta: float) -> void:
	var up: float = minf(float(_tether.get_meta("up")) + delta / 9.0, 1.0)
	_tether.set_meta("up", up)
	var h: float = HUT.y + 0.4 + TETHER_M * smoothstep(0.0, 1.0, up)
	var skin: Node3D = _tether.get_child(0) as Node3D
	skin.position = Vector3(sin(_t * 0.31) * 0.9, h + sin(_t * 0.5) * 0.15, cos(_t * 0.23) * 0.7) if up > 0.3 else Vector3(0, h, 0)
	skin.rotation = Vector3(cos(_t * 0.4) * 0.05, _t * 0.03, sin(_t * 0.35) * 0.06)
	var foot := Vector3(0, HUT.y - 0.3, 0)
	(_tether.get_child(1) as Node3D).position = skin.position
	_tether_line.set_shader_parameter("to", foot - skin.position)


# --- The view ------------------------------------------------------------------------------------------

func _cam() -> SphereCam:
	var orbit: Node = world.get("orbit") as Node
	return orbit.get("cam") as SphereCam if orbit != null else null


## During a flight the camera looks a little higher, as long as the player leaves it alone; it gets its own
## slope back afterwards.
func _ease_view(delta: float) -> void:
	var cam: SphereCam = _cam()
	if cam == null:
		return
	if cam._since_look < 0.3 and _pitch != INF:
		_pitch = INF
		_own_view = true
	var near: bool = _balloon != null and lumi().global_position.distance_to(_pos) < SEE_M
	if _stage() == "fly" and _now() >= 0 and near and not _own_view:
		if _pitch == INF:
			_pitch = cam.pitch
		if cam.pitch < VIEW_PITCH:
			cam.pitch = move_toward(cam.pitch, VIEW_PITCH, delta * 0.12)
	elif _pitch != INF and _fall < 0.0 or _pitch != INF and _landed or _pitch != INF and not near and _fall < 0.0:
		cam.pitch = move_toward(cam.pitch, _pitch, delta * 0.15)
		if is_equal_approx(cam.pitch, _pitch):
			_pitch = INF


func _exit_tree() -> void:
	if _pitch != INF and world != null and _cam() != null:
		_cam().pitch = _pitch
	if is_instance_valid(_carried):
		_carried.queue_free()


## The camera turns softly toward a place, for `share` of the way each second.
func _show_view(delta: float) -> void:
	var cam: SphereCam = _cam()
	if cam == null or _own_view:
		return
	var foot: Vector3 = landmark_foot()
	if foot == Vector3.ZERO:
		return
	var up: Vector3 = lumi().global_position.normalized()
	var want: Vector3 = (foot - lumi().global_position).slide(up)
	cam.add_yaw((-cam.view_frame().z).slide(up).signed_angle_to(want, up) * minf(delta * 1.3, 1.0))


func _toward(place: Vector3, seconds: float) -> void:
	var cam: SphereCam = _cam()
	if cam == null:
		return
	var up: Vector3 = lumi().global_position.normalized()
	var whole: float = (-cam.view_frame().z).slide(up).signed_angle_to((place - lumi().global_position).slide(up), up)
	var last: Array[float] = [0.0]
	create_tween().tween_method(func(k: float) -> void:
		if is_instance_valid(cam):
			cam.add_yaw((k - last[0]) * whole)
			last[0] = k, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)


# --- The card ------------------------------------------------------------------------------------------

func focus() -> Dictionary:
	if _yard == null or _now() < 0:
		return {}
	var stage: String = _stage()
	var pos: Vector3
	match stage:
		"fill":
			pos = _use_pos(_yard, stage)
			if _swelling:
				stage = "swell"
		"box", "tie", "wind", "go":
			pos = _use_pos(_yard, stage)
		"read":
			pos = _fallen.global_position
			stage = "read" if _landed else "fall"
		_:
			pos = _on(_path, _s)
			if _held():
				stage = _stop_kind()
				pos = _use_pos(_bench, stage) if stage == "look" else _pole().global_position
	var text: String = str((step["acts"] as Dictionary)[stage]["text"])
	return {"pos": pos, "text": says(text) if stage == "fill" else tr(text), "act": stage}


func _use_pos(parent: Node3D, stage: String) -> Vector3:
	return (parent.get_node("Use_" + stage) as Node3D).global_position


func use_focus() -> void:
	match str(focus().get("act", "")):
		"fill":
			_open_gas()
		"box":
			_take_box()
		"tie":
			_tie()
		"wind":
			_see_wind()
		"go":
			_let_go()
		"snag":
			_free_ribbon()
		"coil":
			_walked_round(TAU * 0.3)
		"look":
			_look_out()
		"read":
			_read_box()


# --- Pictures ------------------------------------------------------------------------------------------

func _set_shot(k: int, stage: String, s: float, stops: int) -> void:
	_st["done"] = range(k)
	_find_now()
	_st["flight"] = k
	_st["stage"] = stage
	var line: PackedVector3Array = _line_of(k)
	_st["s"] = s * Rules.length_of(line)
	_st["stops"] = stops
	_begin()
	var at: Vector3 = _on(line, s * Rules.length_of(line) - 13.0) if stage == "fly" else _yard.to_global(Vector3(1.4, 0, 2.6))
	if stage == "read":
		at = _fallen.to_global(Vector3(-1.7, 0, 0.6))
	var to: Vector3 = _on(line, s * Rules.length_of(line)) if stage == "fly" else (_fallen.global_position if stage == "read" else _yard.global_position)
	lumi().global_transform = stand(at, to)
	lumi().global_basis = lumi().global_basis.rotated(at.normalized(), PI)


## The follow camera's place behind Lumi, looking at `to`.
func _behind(back: float, high: float) -> Vector3:
	var up: Vector3 = lumi().global_position.normalized()
	return lumi().global_position + lumi().global_basis.z * back + up * high


func stage_shots() -> Array:
	var out: Array = []
	var line: PackedVector3Array = _line_of(0)
	var y: Transform3D = _yard.global_transform
	out.append({"name": "yard", "set": func() -> void: _set_shot(0, "fill", 0.0, 0), "eye": y * Vector3(4.5, 3.6, 8.5), "look": y * Vector3(0, 1.4, 0), "wait": 1.0})
	out.append({"name": "swell", "set": func() -> void:
		_set_shot(0, "fill", 0.0, 0)
		_open_gas()
		await get_tree().create_timer(2.6).timeout, "eye": y * Vector3(3.0, 2.8, 7.5), "look": y * Vector3(0, 2.4, 0), "wait": 0.1})
	out.append({"name": "ready", "set": func() -> void: _set_shot(0, "go", 0.0, 0), "eye": y * Vector3(2.5, 3.4, 9.5), "look": y * Vector3(0.6, 2.2, 0), "wait": 1.0})
	var shot: Callable = func(name_: String, k: int, s: float, stops: int, night: bool) -> void:
		var l: PackedVector3Array = _line_of(k)
		var m: float = Rules.length_of(l)
		var at: Vector3 = _on(l, s * m - 13.0)
		var to: Vector3 = _on(l, s * m)
		var up: Vector3 = at.normalized()
		var back: Vector3 = (at - to).slide(up).normalized()
		out.append({"name": name_, "set": func() -> void: _set_shot(k, "fly", s, stops), "eye": at + back * 7.5 + up * 2.6, "look": to + up * 4.5, "wait": 1.4, "night": night})
	shot.call("fly", 0, 0.5, 0, false)
	shot.call("snag", 1, 0.36, 0, false)
	shot.call("coil", 1, 0.7, 1, false)
	shot.call("look", 2, 0.6, 0, false)
	var last: PackedVector3Array = _line_of(0)
	var e: Transform3D = stand(last[last.size() - 1], last[last.size() - 4])
	out.append({"name": "landed", "set": func() -> void: _set_shot(0, "read", 1.0, 0), "eye": e * Vector3(2.6, 2.2, 5.0), "look": e * Vector3(0, 0.5, 0), "wait": 1.0})
	out.append({"name": "chute", "set": func() -> void:
		_set_shot(0, "fly", 1.0, 0)
		await get_tree().create_timer(3.2).timeout, "eye": e * Vector3(1.0, 3.0, 12.0), "look": e * Vector3(0, 4.6, 0), "wait": 0.1})
	shot.call("lamp", 2, 0.6, 0, true)
	var p: Vector3 = _poles[1].global_position
	out.append({"name": "wound", "set": func() -> void: _set_shot(1, "fly", 0.7, 1), "eye": _poles[1].global_transform * Vector3(2.6, 2.4, 4.2), "look": p + p.normalized() * 1.9, "wait": 1.6})
	out.append({"name": "bench", "set": func() -> void: _set_shot(2, "fly", 0.6, 0), "eye": _bench.global_transform * Vector3(-3.4, 2.6, -5.5), "look": _bench.global_transform * Vector3(0.4, 1.6, 4.0), "wait": 1.0})
	var hut: Vector3 = base_point(HUT.x, HUT.z)
	out.append({"name": "done", "night": true, "set": func() -> void:
		_st["done"] = range(3)
		if is_instance_valid(_fallen):
			_fallen.queue_free()
		if is_instance_valid(_balloon):
			_balloon.queue_free()
		_raise_tether(false), "eye": base_point(4.0, 8.0) + hut.normalized() * 3.5, "look": hut + hut.normalized() * 8.0, "wait": 1.0})
	return out
