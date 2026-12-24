extends "res://planet/planets/rime/jobs/rime_job.gd"
## Ferry Cut: the ice round the ferry, broken open by jumping. Eight plates lie round her; each takes three
## landings, and its cracks grow from the place Lumi comes down on. Walking does nothing. Thick, milky ice
## only breaks beside open water. When all eight are open the ice that grips the hull lets go by itself, the
## ferry rolls upright and her lantern lights.
## Water is safe: the lake's bed lies right under its surface here and Lumi floats along over it.
## The ice as geometry: channel_rules.gd. One plate: channel_plate.gd. The ferry: channel_ferry.gd.
## state(): hits = {"<plate>": [[x, z] of each landing, metres from the plate's middle]}.

const Rules := preload("res://planet/planets/rime/jobs/channel_rules.gd")
const Plate := preload("res://planet/planets/rime/jobs/channel_plate.gd")
const Ferry := preload("res://planet/planets/rime/jobs/channel_ferry.gd")
const WATER := preload("res://planet/planets/rime/jobs/channel_water.gdshader")
const WATER_Y: float = 0.058
const NEAR_M: float = 60.0
const HINT_AFTER: int = 2      # landings on thick ice that cannot break yet
const STAND_S: float = 3.5     # on a plate without a hop: how to hop
const SPRAY := Color(0.62, 0.78, 0.86, 0.85)
const FROST := Color(0.86, 0.93, 0.97, 0.7)
enum Line { GROAN, WATER, RING, BUOY, FREE }

var _site: RimeHubSite
var _place: Node3D             # the base's own space: everything built here hangs under it
var _plates: Array[Plate] = []
var _touch: Array = []
var _hull: Plate
var _shoved: Node3D
var _water: ShaderMaterial
var _rings := PackedVector4Array()
var _ring_next: int = 0
var _clock: float = 0.0
var _steam: Array[CPUParticles3D] = []
var _finds: Dictionary = {}    # plate -> {node, up, up_v, lean, lean_v, rest_lean, free}
var _ferry: Array[Node3D] = []
var _roll: float = Ferry.HEEL_DEG
var _roll_v: float = 0.0
var _lift: float = 0.0
var _freed: bool = false
var _freeing: bool = false  # her ice is on its way open: two plates that break together ask only once
var _lamp: MeshInstance3D
var _lamp_light: OmniLight3D
var _glow: Tween
var _shut: Array[StaticBody3D] = []  # the base's own bodies that closed the cut
var _later: Array = []         # [seconds left, Callable]
var _ready_: bool = false
var _look: float = 0.0
var _motor: SphereMotor
var _hopped: bool = false
var _was := Vector2.INF
var _wake: float = 0.0
var _stood: float = 0.0
var _said_how: bool = false
var _refused: int = 0
var _checking: bool = false    # dev: --channel-keys is at it
var _checked: bool = false


func plan() -> Array:
	var out: Array = []
	for k: int in Rules.PLATES.size():
		var at: Vector2 = Rules.PLATES[k]["at"]
		var p: Vector3 = base_point(at.x, at.y)
		out.append([p.x, p.y, p.z, -1])
	return out


func lay_out() -> void:
	_ready_ = false
	_site = base()
	if _site == null:
		return
	_put_away()
	make_room(base_point(26.0, -1.0), 15.0)
	make_room(base_point(14.0, -4.0), 4.0)
	_place = Node3D.new()
	_place.name = "Cut"
	add_child(_place)
	_place.global_transform = _site.global_transform
	_ferry = await Ferry.loosen(_site, null if on_stage() else get_tree())
	if not is_instance_valid(_site) or _ferry.is_empty():
		return
	_open_the_cut()
	_build_water()
	_touch = Rules.touching()
	var outlines: Array[PackedVector2Array] = Rules.plates()
	for k: int in outlines.size():
		var plate := Plate.new()
		plate.name = "Plate%d" % k
		_place.add_child(plate)
		plate.setup(outlines[k], Rules.thick(k), k)
		_plates.append(plate)
		if Rules.PLATES[k].has("holds"):
			plate.keep_off = _hold_at(str(Rules.PLATES[k]["holds"]))
		plate.restore(_landings(k), done(k))
		_steam.append(_steam_over(plate, done(k)))
		if Rules.PLATES[k].has("holds"):
			_freeze_in(k, str(Rules.PLATES[k]["holds"]), done(k))
		if not on_stage():
			await get_tree().process_frame
			if not is_instance_valid(_site):
				return
	_grip_the_hull()
	_hang_lamp()
	_freed = all_done()
	if _freed:
		_hull.restore([], true)
		_shoved.visible = false
		_roll = 0.0
		_lift = 0.12
		_light(1.0)
	_pose_ferry()
	_ready_ = true


func _landings(k: int) -> Array:
	return (state().get("hits", {}) as Dictionary).get(str(k), [])


func _put_away() -> void:
	if is_instance_valid(_place):
		_place.free()
	_plates.clear()
	_steam.clear()
	_finds.clear()
	_later.clear()
	_ferry.clear()
	_shut.clear()


func _exit_tree() -> void:
	if _motor != null and _motor.landed.is_connected(_on_landed):
		_motor.landed.disconnect(_on_landed)
		_motor.jumped.disconnect(_on_jumped)
	for body: StaticBody3D in _shut:
		if is_instance_valid(body):
			body.collision_layer = PhysLayers.PROP
	if is_instance_valid(_lamp):
		_lamp.queue_free()


# --- The rules ------------------------------------------------------------------------------------

func _open() -> Array:
	return range(_plates.size()).filter(func(k: int) -> bool: return done(k))


func _can_crack(k: int) -> bool:
	return Rules.can_crack(k, _open(), _touch)


## Lumi has come down from a hop at p (the base's x, z). hard: 1 = a full hop.
func land(p: Vector2, hard: float = 1.0) -> void:
	var k: int = _plate_at(p)
	if k < 0:
		return
	var plate: Plate = _plates[k]
	if plate.broken:
		_splash(p, hard)
		return
	var from: Vector2 = p - plate.at
	plate.press(from, hard)
	if not due() or done(k):
		return
	if not _can_crack(k):
		_refuse(p)
		return
	var all: Dictionary = state().get_or_add("hits", {})
	(all.get_or_add(str(k), []) as Array).append([snappedf(from.x, 0.01), snappedf(from.y, 0.01)])
	var last: bool = plate.crack(from)
	var spot: Vector3 = _at(p, plate.top)
	_say_once(Line.GROAN)
	if plate.hits == 1:
		sound("ri_channel_crack", "groan", 1.25, -7.0)
		Audio.play("crunch", 0.75, -12.0)
		Vfx.burst("dust", spot, FROST, 0.7)
	elif not last:
		sound("ri_channel_spread", "groan", 1.0, -6.0)
		Audio.play("crunch", 0.6, -9.0)
		Vfx.burst("dust", spot, FROST, 0.9)
		Vfx.burst("soil", spot, SPRAY, 0.4)
	else:
		finish(k)
		Audio.play("crunch", 0.5, -7.0)
		_later.append([0.2, _burst_open.bind(k, p)])
	if k != 3 and k != 4 and k != 5:  # the ones beside her: she feels it
		_roll_v += 5.0 * (1.0 if k % 2 else -1.0) * (1.6 if last else 0.7)


func _burst_open(k: int, p: Vector2) -> void:
	var plate: Plate = _plates[k]
	plate.shatter(1.0)
	sound("ri_channel_break", "thud", 0.55, -3.0)
	sound("ri_channel_splash", "sweep", 0.6, -7.0)
	var spot: Vector3 = _at(p, WATER_Y)
	Vfx.burst("soil", spot, SPRAY, 1.5)
	Vfx.burst("puff", spot, FROST, 1.6)
	Vfx.burst("steam", spot, Color(0.9, 0.95, 1.0, 0.4), 0.8)
	for i: int in 3:
		var side: Vector2 = p + Vector2.from_angle(TAU * i / 3.0 + k) * 1.3
		if plate.holds(side):
			Vfx.burst("soil", _at(side, WATER_Y), SPRAY, 0.6)
	EventBus.shake_requested.emit(0.12)
	ripple(p, 1.0)
	_later.append([0.5, ripple.bind(p, 0.6)])
	_steam[k].emitting = true
	_say_once(Line.WATER)
	if _finds.has(k):
		_later.append([0.45, _let_go.bind(k)])
	if all_done():
		_later.append([2.0, _free_ferry])


func _refuse(p: Vector2) -> void:
	sound("ri_channel_thick", "thunk", 0.6, -5.0)
	Vfx.burst("dust", _at(p, Plate.THICK_M), FROST, 0.6)
	_refused += 1
	if _refused >= HINT_AFTER:
		_refused = 0
		EventBus.toast.emit(tr(str(step["hint"])), "hint")


func _splash(p: Vector2, hard: float) -> void:
	ripple(p, 0.7 * hard)
	for plate: Plate in _plates:
		if plate.broken:
			plate.shove(p - plate.at, 0.9 * hard)
	Vfx.burst("soil", _at(p, WATER_Y), SPRAY, 0.7)
	sound("ri_channel_plop", "sweep", 1.3, -13.0)


func _plate_at(p: Vector2) -> int:
	for k: int in _plates.size():
		if _plates[k].holds(p):
			return k
	return -1


## WREN, once a job for each line.
func _say_once(which: Line) -> void:
	var said: Array = state().get_or_add("said", [])
	for v: Variant in said:
		if int(v) == which:
			return
	said.append(which)
	EventBus.toast.emit(tr(str((step["lines"] as Array)[which])), "story")


# --- The card, the test player ----------------------------------------------------------------------

func _next() -> int:
	var here: Vector2 = _lumi_at()
	var best: int = -1
	var best_cost: float = INF
	for k: int in _plates.size():
		if done(k) or not _can_crack(k):
			continue
		# A plate that is begun first, then the easy ice; the thick when only that is left.
		var cost: float = here.distance_to(_plates[k].at) + (0.0 if _plates[k].hits > 0 else 40.0) + (100.0 if Rules.thick(k) and _plates[k].hits == 0 else 0.0)
		if cost < best_cost:
			best_cost = cost
			best = k
	return best


func focus() -> Dictionary:
	if not _ready_ or all_done() or _checking:
		return {}
	var k: int = _next()
	if k < 0:
		return {}
	return {"pos": _at(_plates[k].at, _plates[k].top), "text": says(str(step["thick_text" if Rules.thick(k) else "text"])), "spot": k}


func use_focus() -> void:
	var k: int = int(focus().get("spot", -1))
	if k >= 0:
		land(_plates[k].at + Vector2.from_angle(k + 2.4 * _plates[k].hits) * 0.9)


# --- Lumi -------------------------------------------------------------------------------------------

func _on_jumped() -> void:
	_hopped = true
	_stood = 0.0
	_said_how = true


## The hover motor says it at the end of every flight, a step down from a kerb too: only a hop counts.
func _on_landed(impact: float) -> void:
	if not _hopped:
		return
	_hopped = false
	if _ready_ and lumi() != null:
		land(_lumi_at(), clampf(impact / 5.5, 0.6, 1.2))


func _lumi_at() -> Vector2:
	if lumi() == null or not is_instance_valid(_place):
		return Vector2.ZERO
	var p: Vector3 = _place.to_local(lumi().global_position)
	return Vector2(p.x, p.z)


func _at(p: Vector2, y: float) -> Vector3:
	return _place.to_global(Vector3(p.x, y, p.y))


func _process(delta: float) -> void:
	if not _ready_:
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		if base() != _site:  # its buildings were made anew
			if base() != null:
				lay_out()
			return
		_listen()
		if DevHooks.has("channel-keys") and due() and not _checked and _plates[0].hits == 0 and not done(0) and lumi().has_method("place_on_sphere"):
			_check_keys()
	var here: Vector2 = _lumi_at()
	if here.distance_to(Vector2(Ferry.LAKE.x, Ferry.LAKE.z)) > NEAR_M:
		return
	_clock += delta
	_water.set_shader_parameter("now", _clock)
	for i: int in range(_later.size() - 1, -1, -1):
		_later[i][0] -= delta
		if _later[i][0] <= 0.0:
			var what: Callable = _later[i][1]
			_later.remove_at(i)
			what.call()
	for plate: Plate in _plates:
		plate.tick(delta, here - plate.at)
	_hull.tick(delta, here - _hull.at)
	_float_finds(minf(delta, 0.033))
	_float_ferry(minf(delta, 0.033))
	_follow(here, delta)


func _listen() -> void:
	if _motor != null or lumi() == null:
		return
	_motor = lumi().get("sphere_motor") as SphereMotor
	if _motor != null:
		_motor.landed.connect(_on_landed)
		_motor.jumped.connect(_on_jumped)


## Rings behind him on the water; on whole ice, after a while, how to hop.
func _follow(here: Vector2, delta: float) -> void:
	var k: int = _plate_at(here)
	if k >= 0 and _plates[k].broken:
		_wake -= delta
		if _wake <= 0.0 and _was.distance_to(here) > 0.5 and not _hopped:
			_wake = 0.45
			_was = here
			ripple(here, 0.3)
	elif k >= 0 and not _said_how and due():
		_stood += delta
		if _stood > STAND_S:
			_said_how = true
			EventBus.toast.emit(Tutorial.glyphs(tr(str(step["prompt"]))), "hint")


# --- Water ------------------------------------------------------------------------------------------

func ripple(p: Vector2, strength: float) -> void:
	_rings[_ring_next] = Vector4(p.x, p.y, _clock, strength)
	_ring_next = (_ring_next + 1) % _rings.size()
	_water.set_shader_parameter("rings", _rings)


## The base closed the whole cut with one tall box and a wall of blocks: from now on only the ferry and the
## ice against her hull are closed.
func _open_the_cut() -> void:
	for n: Node in (_site.get("_groups")["always"] as Node3D).get_children():
		var body := n as StaticBody3D
		if body == null or body.get_child_count() == 0:
			continue
		var box := (body.get_child(0) as CollisionShape3D).shape as BoxShape3D
		if box == null or box.size.x < 20.0:
			continue
		if box.size.y > 1.3 or body.position.z < 0.0:
			body.collision_layer = 0
			_shut.append(body)
	TideProps.solid_box(_place, Vector3.ZERO, Basis(), Vector3(23.2, 0.7, 3.98), Vector3(14.6, 1.4, 6.0))
	TideProps.solid_box(_place, Vector3.ZERO, Basis(), Vector3(37.7, 0.35, 3.0), Vector3(0.7, 0.8, 7.4))
	# The blocks of the wall that is gone, stacked on the bank in three heaps.
	var st := SurfaceTool.new()
	var cube := BoxMesh.new()
	for h: Array in [[21.4, -9.1, 0.25], [29.6, -8.9, -0.3], [36.7, -4.6, -0.9]]:
		var foot := Vector3(h[0], 0.03, h[1])
		var turn := Basis(Vector3.UP, h[2])
		for b: Array in [[-0.62, 0.3, 0.0, 0.05], [0.55, 0.3, 0.06, -0.08], [-0.05, 0.89, 0.02, 0.2]]:
			st.append_from(cube, 0, Transform3D(turn * Basis(Vector3.UP, b[3]) * Basis.from_scale(Vector3(1.05, 0.6, 0.62)), foot + turn * Vector3(b[0], b[1], b[2])))
		TideProps.solid_box(_place, foot, turn, Vector3(0, 0.6, 0), Vector3(2.3, 1.2, 0.7))
	_place.add_child(_mesh(st, _site.call("_ice_mat", "clear")))


func _build_water() -> void:
	_water = ShaderMaterial.new()
	_water.shader = WATER
	_rings.resize(6)
	_rings.fill(Vector4.ZERO)
	_water.set_shader_parameter("rings", _rings)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var edge: PackedVector2Array = Rules.shore()
	for poly: PackedVector2Array in Geometry2D.merge_polygons(edge, Geometry2D.offset_polygon(Rules.HULL, 0.12)[0]):
		var order: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
		for t: int in range(0, order.size(), 3):
			Plate._tri(st, Plate._v(poly[order[t]], WATER_Y), Plate._v(poly[order[t + 1]], WATER_Y), Plate._v(poly[order[t + 2]], WATER_Y), Vector3.UP, Color.BLACK, Color.BLACK, Color.BLACK)
	var sheet: MeshInstance3D = _mesh(st, _water)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place.add_child(sheet)
	# The lake's sawn edge round it: a low pale lip.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2.ZERO)
	for i: int in edge.size():
		var a: Vector2 = edge[i]
		var b: Vector2 = edge[(i + 1) % edge.size()]
		if maxf(a.x, b.x) < 30.9 and minf(a.y, b.y) > 0.6:
			continue  # along the hull
		var out: Vector2 = (b - a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.1, edge):
			out = -out
		var prev: Vector2 = edge[(i + edge.size() - 1) % edge.size()]
		var next: Vector2 = edge[(i + 2) % edge.size()]
		var turn: float = signf(out.dot((b - a).orthogonal()))
		var out_a: Vector2 = a + (b - prev).orthogonal().normalized() * turn * (0.2 + 0.05 * sin(i * 1.9))
		var out_b: Vector2 = b + (next - a).orthogonal().normalized() * turn * (0.2 + 0.05 * sin((i + 1) % edge.size() * 1.9))
		var inward := Vector3(-out.x, 0, -out.y)
		Plate._quad(st, Plate._v(a, 0.0), Plate._v(b, 0.0), Plate._v(b, 0.13), Plate._v(a, 0.13), inward, Color.BLACK, Color.BLACK)
		Plate._quad(st, Plate._v(a, 0.13), Plate._v(b, 0.13), Plate._v(out_b, 0.045), Plate._v(out_a, 0.045), (Vector3.UP - inward * 0.25).normalized(), Color.RED, Color(0.5, 0, 0))
	var pale := ShaderMaterial.new()
	pale.shader = Plate.ICE
	pale.set_shader_parameter("milky", 0.6)
	var still := PackedVector4Array()
	still.resize(Plate.MOST)
	still.fill(Vector4(0, 0, 1, 0))
	pale.set_shader_parameter("lean", still)
	var lip: MeshInstance3D = _mesh(st, pale)
	lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place.add_child(lip)


func _mesh(st: SurfaceTool, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


## A thin breath of steam off a plate's open water, with the base's own steam.
func _steam_over(plate: Plate, on: bool) -> CPUParticles3D:
	var like: CPUParticles3D = (_site.get("_steam") as Array)[0]
	var st := CPUParticles3D.new()
	st.amount = 5
	st.lifetime = 6.0
	st.local_coords = true
	st.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	st.emission_box_extents = Vector3(1.7, 0.05, 1.5)
	st.direction = Vector3.UP
	st.spread = 15.0
	st.gravity = Vector3(0.03, 0.05, 0.02)
	st.initial_velocity_min = 0.08
	st.initial_velocity_max = 0.2
	st.scale_amount_min = 1.6
	st.scale_amount_max = 2.8
	st.mesh = like.mesh
	st.color = Color(1, 1, 1, 0.45)
	st.color_ramp = like.color_ramp
	st.scale_amount_curve = like.scale_amount_curve
	st.preprocess = 4.0 if on else 0.0
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	st.visibility_range_end = NEAR_M
	st.position = Vector3(plate.at.x, 0.3, plate.at.y)
	st.emitting = on
	_place.add_child(st)
	return st


# --- What was frozen in -----------------------------------------------------------------------------

## Where on its plate it stands, metres from the middle.
static func _hold_at(what: String) -> Vector2:
	return Vector2(0.9, -0.9) if what == "buoy" else Vector2(-0.9, -0.7)


func _freeze_in(k: int, what: String, free_: bool) -> void:
	var b := KitMesh.Builder.new(13, TideProps.PALETTES["rime"], "repaired")
	var node := Node3D.new()
	node.name = what.capitalize()
	var at: Vector2 = _plates[k].at + _hold_at(what)
	_place.add_child(node)
	var find: Dictionary = {"node": node, "what": what, "up": 0.0, "up_v": 0.0, "lean": 0.0, "lean_v": 0.0, "free": free_, "t": 0.0}
	if what == "buoy":
		TideProps.bell_buoy(b, Transform3D(Basis.from_scale(Vector3.ONE * 0.62)), TideProps.m(null, "red"), TideProps.m(null, "cream"))
		node.position = Vector3(at.x, WATER_Y - 0.3, at.y)
		TideProps.solid_cyl(_place, node.position, Basis(), Vector3(0, -0.2, 0), Vector3(0, 1.7, 0), 0.6)
		find["ice_up"] = -0.42
		find["ice_lean"] = 0.62
	else:
		for i: int in 4:
			for white: int in 2:
				var pts := PackedVector3Array()
				for j: int in 7:
					var a: float = TAU * (i / 4.0 + (j / 6.0 * 0.17 if white == 0 else 0.17 + j / 6.0 * 0.08))
					pts.append(Vector3(cos(a), 0, sin(a)) * 0.42)
				b.tube(TideProps.m(null, "#c9552e" if white == 0 else "cream"), pts, 0.1 if white == 0 else 0.108, 8, 0.0)
		node.position = Vector3(at.x, WATER_Y + 0.03, at.y)
		find["ice_up"] = 0.06
		find["ice_lean"] = 0.12
	node.add_child(KitMesh.instance(b))
	find["foot"] = node.position
	find["up"] = 0.0 if free_ else float(find["ice_up"])
	find["lean"] = 0.0 if free_ else float(find["ice_lean"])
	_finds[k] = find
	_pose_find(find)


func _pose_find(f: Dictionary) -> void:
	var node: Node3D = f["node"]
	var t: float = f["t"]
	node.position = (f["foot"] as Vector3) + Vector3.UP * (float(f["up"]) + sin(t * 1.1) * 0.02)
	node.basis = Basis(Vector3(0.5, 0, 0.86).normalized(), float(f["lean"]) + sin(t * 0.8) * 0.03) * Basis(Vector3.RIGHT, sin(t * 0.63) * 0.025)


## The ice is gone: it shoots up, falls back and rights itself.
func _let_go(k: int) -> void:
	var f: Dictionary = _finds[k]
	f["free"] = true
	f["up_v"] = 2.6 if f["what"] == "buoy" else 1.6
	f["lean_v"] = -1.5
	var p := Vector2((f["foot"] as Vector3).x, (f["foot"] as Vector3).z)
	Vfx.burst("soil", _at(p, WATER_Y), SPRAY, 1.0)
	ripple(p, 0.9)
	sound("ri_channel_pop", "pop", 0.55, -4.0)
	if f["what"] == "buoy":
		for i: int in 4:
			_later.append([0.35 + i * 0.75, func() -> void: sound("ri_channel_bell", "ding", 0.62, -7.0 - i * 4.0)])
	_later.append([1.6, _say_once.bind(Line.BUOY if f["what"] == "buoy" else Line.RING)])


func _float_finds(dt: float) -> void:
	for k: int in _finds:
		var f: Dictionary = _finds[k]
		if not f["free"]:
			continue
		f["t"] += dt
		f["up_v"] += (-float(f["up"]) * 16.0 - float(f["up_v"]) * 1.5) * dt
		f["up"] += float(f["up_v"]) * dt
		f["lean_v"] += (-float(f["lean"]) * 11.0 - float(f["lean_v"]) * 0.9) * dt
		f["lean"] += float(f["lean_v"]) * dt
		_pose_find(f)


# --- The ferry ----------------------------------------------------------------------------------------

## The ice round her hull, with blocks the lake has shoved up against it.
func _grip_the_hull() -> void:
	_hull = Plate.new()
	_hull.name = "HullIce"
	_place.add_child(_hull)
	_hull.setup(Rules.HULL, false, 8, false, 0)
	var st := SurfaceTool.new()
	var cube := BoxMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 131
	for i: int in 17:
		var north: bool = i < 7
		var foot := Vector3(19.4 + (i % 7) * 1.65, 0.12, 1.02 if north else 6.05)
		var turn := Basis(Vector3.RIGHT, 0.5 if north else -0.5)
		if i >= 14:
			foot = Vector3(30.4, 0.12, 2.0 + (i - 14) * 1.4)
			turn = Basis(Vector3.BACK, 0.45)
		turn = turn * Basis(Vector3.UP, rng.randf_range(-0.35, 0.35)) * Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2))
		var size := Vector3(rng.randf_range(0.8, 1.5), rng.randf_range(0.35, 0.75), 0.24)
		if i >= 14:
			size = Vector3(0.24, size.y, size.x)
		st.append_from(cube, 0, Transform3D(turn * Basis.from_scale(size), foot))
	_shoved = _mesh(st, _site.call("_ice_mat", "clear"))
	_shoved.name = "Shoved"
	_place.add_child(_shoved)


## A lantern on the front of her mast: dark until she floats.
func _hang_lamp() -> void:
	if is_instance_valid(_lamp):
		_lamp.free()
	var b := KitMesh.Builder.new(5, TideProps.PALETTES["rime"], "repaired")
	var o := Vector3(0, 6.75, -2.05)
	TideProps.box(b, o, Basis(), Vector3(0, 0.34, 0), Vector3(0.46, 0.08, 0.46), TideProps.m(null, "red"), Vector3.ZERO, 0.03)
	TideProps.box(b, o, Basis(), Vector3(0, -0.3, 0), Vector3(0.42, 0.08, 0.42), TideProps.m(null, "red"), Vector3.ZERO, 0.03)
	for c: int in 4:
		b.rod(TideProps.m(null, "dark"), o + Vector3((c % 2 - 0.5) * 0.34, -0.3, (floorf(c * 0.5) - 0.5) * 0.34), o + Vector3((c % 2 - 0.5) * 0.34, 0.34, (floorf(c * 0.5) - 0.5) * 0.34), 0.02, 4)
	b.rod(TideProps.m(null, "steel"), o + Vector3(0, 0.38, 0), o + Vector3(0, 0.38, -0.35), 0.03, 5)
	_lamp = KitMesh.instance(b)
	_lamp.name = "FerryLantern"
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	var tube := CylinderMesh.new()
	tube.top_radius = 0.14
	tube.bottom_radius = 0.16
	tube.height = 0.52
	tube.radial_segments = 12
	tube.rings = 1
	glass.mesh = tube
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.27, 0.22)
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.66, 0.3)
	mat.emission_energy_multiplier = 0.0
	glass.material_override = mat
	glass.position = o + Vector3(0, 0.02, 0)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.add_child(glass)
	_lamp_light = OmniLight3D.new()
	_lamp_light.light_color = Color(1.0, 0.7, 0.4)
	_lamp_light.omni_range = 11.0
	_lamp_light.light_energy = 0.0
	_lamp_light.visible = false
	_lamp_light.position = o + Vector3(0, -0.2, 0.5)
	_lamp.add_child(_lamp_light)
	((_site.get("_groups")["always"] as Node3D).get_node(Ferry.NAME) as Node3D).add_child(_lamp)


func _light(k: float) -> void:
	(_lamp.get_node("Glass") as MeshInstance3D).material_override.set("emission_energy_multiplier", 3.2 * k)
	_lamp_light.visible = k > 0.0
	_lamp_light.light_energy = 1.5 * k


func _free_ferry() -> void:
	if _freed or _freeing:
		return
	_freeing = true
	sound("ri_channel_groan", "groan", 0.6, -2.0)
	_hull.crack(Vector2(-1.0, -1.2))
	_roll_v += 3.0
	_later.append([0.9, func() -> void:
		_hull.crack(Vector2(2.0, 1.0))
		_roll_v -= 4.0
		sound("ri_channel_spread", "crunch", 0.55, -6.0)])
	_later.append([1.8, func() -> void:
		_hull.crack(Vector2(0.0, 0.0))
		_hull.shatter(0.8)
		_freed = true
		sound("ri_channel_free", "thud", 0.45, -3.0)
		Audio.play("sweep", 0.5, -6.0)
		EventBus.shake_requested.emit(0.14)
		for i: int in 6:
			var p := Vector2(18.6 + i * 2.3, 0.75)
			Vfx.burst("soil" if i % 2 else "steam", _at(p, WATER_Y), SPRAY if i % 2 else Color(0.9, 0.95, 1.0, 0.35), 0.9)
			_later.append([i * 0.12, ripple.bind(p, 0.8)])
		var sink: Tween = _shoved.create_tween()
		sink.tween_property(_shoved, "position:y", -1.1, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		sink.tween_callback(_shoved.hide)
		for plate: Plate in _plates:
			plate.shove(Vector2(plate.at.x, 1.0) - plate.at, 0.8)])
	_later.append([5.2, func() -> void:
		sound("ri_channel_lamp", "bench_on", 0.9, -5.0)
		_glow = create_tween()
		_glow.tween_method(_light, 0.0, 1.0, 1.8).set_trans(Tween.TRANS_SINE)
		_say_once(Line.FREE)])


func _float_ferry(dt: float) -> void:
	if _freed:
		# Afloat: a slow roll that takes a while to settle, and a breath that never stops.
		_roll_v += (-_roll * 1.9 - _roll_v * 0.55) * dt
		_lift = move_toward(_lift, 0.12, dt * 0.05)
	else:
		_roll_v += ((Ferry.HEEL_DEG - _roll) * 150.0 - _roll_v * 9.0) * dt
		if absf(_roll_v) < 0.02 and absf(Ferry.HEEL_DEG - _roll) < 0.01:
			return
	_roll += _roll_v * dt
	_pose_ferry()


func _pose_ferry() -> void:
	var on: float = 1.0 if _freed else 0.0
	var xf: Transform3D = Ferry.afloat(_roll + on * sin(_clock * 0.52) * 0.5, on * sin(_clock * 0.41) * 0.25, _lift + on * sin(_clock * 0.7) * 0.025)
	for part: Node3D in _ferry:
		if is_instance_valid(part):
			part.transform = xf


## Dev: --channel-keys, with --rime-jobs --rime-jobs-at=13. The real keys: walking over a plate does nothing,
## three hops break it, and he can walk and hop on over the open water. Takes the keys before the walk does.
func _check_keys() -> void:
	_checked = true
	_checking = true
	var p: Vector2 = _plates[0].at
	var fwd: Vector3 = (_at(p + Vector2(0, -1), 0.2) - _at(p, 0.2)).normalized()
	lumi().call("place_on_sphere", _at(p, 0.2), fwd)
	await get_tree().create_timer(0.6).timeout
	var from: Vector2 = _lumi_at()
	Input.action_press("move_forward")
	await get_tree().create_timer(0.25).timeout
	Input.action_release("move_forward")
	await get_tree().create_timer(0.4).timeout
	print("[channel-keys] %s walked %.2f m on the ice, %d landings" % ["ok  " if from.distance_to(_lumi_at()) > 0.2 and _plates[0].hits == 0 else "FAIL", from.distance_to(_lumi_at()), _plates[0].hits])
	for turn: int in 3:
		lumi().call("place_on_sphere", _at(p, 0.2), fwd)
		await get_tree().create_timer(0.3).timeout
		Input.action_press("jump")
		await get_tree().create_timer(0.3).timeout
		Input.action_release("jump")
		await get_tree().create_timer(0.5).timeout
		print("[channel-keys] %s hop %d: %d landings, open %s" % ["ok  " if _plates[0].hits == turn + 1 else "FAIL", turn + 1, _plates[0].hits, _plates[0].broken])
	await get_tree().create_timer(0.8).timeout
	from = _lumi_at()
	Input.action_press("move_forward")
	await get_tree().create_timer(0.3).timeout
	Input.action_press("jump")
	await get_tree().create_timer(0.3).timeout
	Input.action_release("jump")
	Input.action_release("move_forward")
	await get_tree().create_timer(0.5).timeout
	print("[channel-keys] %s over the open water: %.2f m, broken %s, height %.2f" % ["ok  " if _plates[0].broken and from.distance_to(_lumi_at()) > 0.8 else "FAIL", from.distance_to(_lumi_at()), _plates[0].broken, _place.to_local(lumi().global_position).y])
	_checking = false


# --- Pictures -------------------------------------------------------------------------------------------

func _eye(x: float, y: float, z: float) -> Vector3:
	return _place.to_global(Vector3(x, y, z))


func _stand_lumi(p: Vector2, y: float = 0.17) -> void:
	lumi().global_transform = stand(_at(p, y), _at(Vector2(26.0, 2.0), y))


func _shot_crack(k: int, times: int) -> void:
	for i: int in times:
		var p: Vector2 = _plates[k].at + Vector2.from_angle(k + 2.4 * _plates[k].hits) * 0.9
		_stand_lumi(p, _plates[k].top)
		land(p)
		await get_tree().create_timer(0.35).timeout


func stage_shots() -> Array:
	var over: Vector3 = _eye(26.0, 0.0, -0.5)
	return [
		{"name": "start", "set": func() -> void: _stand_lumi(Vector2(15.0, -4.6), 0.05), "eye": _eye(8.5, 4.6, -8.5), "look": _eye(22.0, 0.4, -1.5)},
		{"name": "crack1", "set": _shot_crack.bind(0, 1), "eye": _eye(12.6, 4.2, -5.6), "look": _eye(18.8, 0.2, -1.2), "wait": 0.4},
		{"name": "crack2", "set": _shot_crack.bind(0, 1), "eye": _eye(12.6, 4.2, -5.6), "look": _eye(18.8, 0.2, -1.2), "wait": 0.6},
		{"name": "break", "set": _shot_crack.bind(0, 1), "eye": _eye(12.6, 4.2, -5.6), "look": _eye(18.8, 0.2, -1.2), "wait": 0.15},
		{"name": "floes", "set": _skip.bind(9.0), "eye": _eye(12.6, 4.2, -5.6), "look": _eye(18.8, 0.2, -1.2), "wait": 0.1},
		{"name": "buoy", "set": func() -> void:
			await _shot_crack(5, 3)
			_skip(8.0), "eye": _eye(27.0, 3.6, -10.5), "look": _eye(31.0, 0.4, -3.5), "wait": 0.1},
		{"name": "above", "eye": _eye(25.0, 17.0, -15.0), "look": over, "wait": 0.1},
		{"name": "free", "set": _finish_all, "eye": _eye(14.0, 5.0, -9.5), "look": _eye(24.5, 1.8, 0.8), "wait": 0.1},
		{"name": "night", "eye": _eye(35.0, 5.0, -10.5), "look": _eye(24.5, 1.8, 0.8), "night": true, "wait": 0.1}]


## The rest of a movement at once: the picture machine draws a frame in half a second.
func _skip(seconds: float) -> void:
	for i: int in int(seconds * 30.0):
		_process(1.0 / 30.0)


func _finish_all() -> void:
	for turn: int in 40:
		if all_done():
			break
		use_focus()
		await get_tree().create_timer(0.06).timeout
	_stand_lumi(Vector2(17.6, -4.0), 0.1)
	_skip(20.0)
	if _glow != null:
		_glow.kill()
	_light(1.0)
