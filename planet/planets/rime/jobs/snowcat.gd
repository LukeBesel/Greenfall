extends "res://planet/planets/rime/jobs/rime_job.gd"
## Snowcat Depot: the last snowcat. Lumi sweeps the snow off its engine, warms its battery with the cable
## from the shed and pulls the starter till it runs. Then he climbs aboard (E) and drives it with the
## walking keys round eight pairs of leaning flags; its comb leaves a groomed strip that stays. Three tongues
## of blown snow lie across the way for the blade. Nothing is timed. He climbs off anywhere and the cat waits
## there; once the ring is closed it stands by the shed with its lamps lit and can be driven for fun.
## The vehicle: snowcat_cat.gd, the groomed snow: snowcat_track.gd, the way round: snowcat_loop.gd,
## looks: snowcat_props.gd. Numbers and words: the step "snowcat" in planet.json. Saved in state():
## "loop" [x, z, ..] in tenths of a metre in the base's space, "sweeps", "warm", "pulls", "cat"
## [x, y, z, ahead x, y, z], "strips" (snowcat_track.gd), "drifts" [the ones ploughed away], "said".
## Dev: --snowcat-keys: the test player uses real key presses (snowcat_keys.gd).

const Cat := preload("res://planet/planets/rime/jobs/snowcat_cat.gd")
const Track := preload("res://planet/planets/rime/jobs/snowcat_track.gd")
const Loop := preload("res://planet/planets/rime/jobs/snowcat_loop.gd")
const Props := preload("res://planet/planets/rime/jobs/snowcat_props.gd")

const SWEEPS: int = 3
const PULLS: int = 3
const HATCH_REACH: float = 3.9
const USE_M: float = 2.3
const CABLE_M: float = 13.0
const PAD_M: float = 5.6
const VIEW_M: float = 12.5
const COMB_EVERY: float = 0.25
## The way from the shed out to the track, in the base's space: along its ploughed lane.
const WAY_OUT: Array[Vector2] = [Vector2(-9.5, -7.6), Vector2(-17.3, -10.1), Vector2(-26.0, -15.2), Vector2(-36.0, -21.0)]


## Runs before Lumi's own step: he stands still on the cat, his motor must not walk him off it.
class Holder extends Node:
	var lumi: Patch

	func _physics_process(_delta: float) -> void:
		if lumi != null and is_instance_valid(lumi) and lumi.sphere_motor != null:
			lumi.sphere_motor.hv = Vector3.ZERO
			lumi.sphere_motor.set("_jump_lock", 1.0)


var cat: Cat
var track: Track
var aboard: bool = false
var loop := PackedVector2Array()   # the track, base space
var gates: Array[Node3D] = []

var _st: Dictionary = {}
var _frame: Transform3D            # the base's space
var _lid_at: Node3D
var _battery_at: Node3D
var _starter_at: Node3D
var _seat: Node3D
var _socket: Node3D
var _plug: Node3D
var _cable: MeshInstance3D
var _pull: Node3D
var _cells: Array[MeshInstance3D] = []
var _lid_snow: Array[MeshInstance3D] = []
var _roof_snow: Array[MeshInstance3D] = []
var _drifts: Dictionary = {}       # which -> Node3D
var _pushed: Dictionary = {}       # which -> metres the blade has gone through it
var _carrying: bool = false
var _busy: float = 0.0
var _holder: Holder
var _saved: Dictionary = {}
var _keep_t: float = 0.0
var _comb_from := Vector3.INF
var _puff_t: float = 0.0
var _far_t: float = 0.0
var _bot_t: float = 0.0
var _off_limits: Array = []        # [middle, metres]
var _keys: Node


# --- The way round ----------------------------------------------------------------------------------

func plan() -> Array:
	_frame = base().global_transform
	_st = state()
	var found: PackedVector2Array = await _find_loop()
	if not is_inside_tree() or found.is_empty():
		return []
	_st["loop"] = _flat(found)
	loop = found
	var out: Array = []
	var n: int = int(step["count"])
	for k: int in n:
		@warning_ignore("integer_division")
		var p: Vector3 = _on_snow(found[k * found.size() / n])
		out.append([p.x, p.y, p.z, _hex(p)])
	return out


static func _flat(pts: PackedVector2Array) -> Array:
	var out: Array = []
	for p: Vector2 in pts:
		out.append(roundi(p.x * 10.0))
		out.append(roundi(p.y * 10.0))
	return out


func _hex(p: Vector3) -> int:
	return 0 if on_stage() else (world.get("field") as SphereField).hex_at_exact(p)


## The cheapest ring round the base over ground the cat can take, starting where the shed's lane comes out.
func _find_loop() -> PackedVector2Array:
	var field: SphereField = world.get("field") as SphereField
	var reach: TargetReach = null if field == null else TargetReach.for_world(world, true, lumi())
	var posts: Outposts = null if field == null else world.get("outposts") as Outposts
	var keep: Array[Vector3] = []
	if posts != null and posts.hub_index == int(jobs.get("_site")):
		for s: Dictionary in posts.spots:
			keep.append(field.hex_center(int(s["hex"])))
	var cost: Array = []
	var high: Array = []
	for s: int in Loop.SPOKES:
		var a: float = TAU * s / Loop.SPOKES
		var out_ := Vector2(sin(a), cos(a))
		var row := PackedFloat32Array()
		var hs := PackedFloat32Array()
		for r: int in Loop.RINGS:
			var far: float = Loop.NEAR_M + r * Loop.RING_M
			var c: float = absf(far - Loop.LIKE_M) * 0.22
			var mid: Vector3 = _on_snow(out_ * far)
			hs.append(mid.length())
			for off: Vector2 in [Vector2.ZERO, out_ * Loop.WIDE_M, -out_ * Loop.WIDE_M, out_.orthogonal() * Loop.WIDE_M, -out_.orthogonal() * Loop.WIDE_M]:
				var p: Vector3 = _on_snow(out_ * far + off)
				c += absf(p.length() - mid.length()) * 2.5
				if reach != null and reach.why(p) != "":
					c += Loop.WALL
			for k: Vector3 in keep:
				if k.distance_to(mid) < 9.0:
					c += Loop.WALL
			row.append(c)
			hs[r] = mid.length()
		cost.append(row)
		high.append(hs)
		await get_tree().process_frame
		if not is_inside_tree():
			return PackedVector2Array()
	var way: PackedInt32Array = Loop.round_way(cost, high)
	if way.is_empty():  # no ring is quite free: the least bad one, the cat stops where it must
		push_warning("[rime-jobs] snowcat: no free ring round the base")
		for row: PackedFloat32Array in cost:
			for r: int in row.size():
				row[r] = fmod(row[r], Loop.WALL) + floorf(row[r] / Loop.WALL) * 40.0
		way = Loop.round_way(cost, high)
	var pts: PackedVector2Array = Loop.line(Loop.soften(way))
	var first: int = Loop.nearest(pts, WAY_OUT[-1] * 1.25)
	return pts.slice(first) + pts.slice(0, first)


## A point of the base's space on whatever snow lies there.
func _on_snow(p: Vector2) -> Vector3:
	return floor_at(_frame * Vector3(p.x, 0.0, p.y))


## The snow under a point: the base's own or the planet's, never a roof (those are props).
func floor_at(at: Vector3) -> Vector3:
	var up: Vector3 = at.normalized()
	var g: Vector3 = ground(up)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g + up * 9.0, g - up * 1.0, PhysLayers.WORLD))
	return hit["position"] if not hit.is_empty() and (hit["position"] as Vector3).length() > g.length() else g


## The ways back from where the cat has no business: water, the rocket pad, the yard's machines, too far out.
func keep_off(p: Vector3) -> Array[Vector3]:
	var up: Vector3 = p.normalized()
	var out: Array[Vector3] = []
	for o: Array in _off_limits:
		var way: Vector3 = (p - (o[0] as Vector3)).slide(up)
		if way.length() < float(o[1]) + Cat.ROUND_M:
			out.append(way.normalized())
	var home: Vector3 = (_frame.origin - p).slide(up)
	if home.length() > float(step.get("far", 110.0)):
		out.append(home.normalized())
	if not on_stage():
		var field: SphereField = world.get("field") as SphereField
		var f: Basis = SphereGrid.frame(up)
		for k: int in 8:
			var d: Vector3 = f.x * cos(TAU * k / 8.0) + f.z * sin(TAU * k / 8.0)
			if field.is_water(field.hex_at_exact(p + d * (Cat.ROUND_M + 0.6))):
				out.append(-d)
	return out


# --- What stands there ------------------------------------------------------------------------------

func ready_to_go() -> bool:
	return all_done() or int(_st.get("pulls", 0)) >= PULLS


func home_xf() -> Transform3D:
	var h: Array = step["home"]
	var at: Vector3 = _on_snow(Vector2(float(h[0]), float(h[1])))
	var a: float = deg_to_rad(float(h[2]))
	return stand(at, at + _frame.basis * Vector3(sin(a), 0, cos(a)))


func lay_out() -> void:
	process_physics_priority = 10  # after Lumi's own step
	_st = state()
	_frame = base().global_transform
	if not _st.get("loop") is Array or spots().is_empty():
		return
	loop = _unflat(_st["loop"])
	_off_limits = [[pad(), PAD_M]]
	var marks: Dictionary = base().anchors()
	for k: String in marks:
		if k != "rocket_pad":
			_off_limits.append([base().to_global(marks[k][0]), float((marks[k] as Array)[2]) if (marks[k] as Array).size() > 2 else 1.8])
	await _make_way()
	if not is_inside_tree():
		return
	track = Track.new()
	track.floor_at = floor_at
	track.frame = _frame
	add_child(track)
	await track.build(_st.get("strips"))
	if not is_inside_tree():
		return
	if all_done():
		await track.close(loop, 0.0)
		if not is_inside_tree():
			return
	_build_cat()
	_build_gates()
	_build_drifts()
	var who: Node3D = lumi()
	if who is Patch and cat.to_local(who.global_position).length() < 3.2:  # saved while he was driving
		_beside()


static func _unflat(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	@warning_ignore("integer_division")
	for i: int in flat.size() / 2:
		out.append(Vector2(float(flat[i * 2]), float(flat[i * 2 + 1])) * 0.1)
	return out


## No heap on the track or on the way out to it.
func _make_way() -> void:
	if on_stage():
		return
	var h: Array = step["home"]
	make_room(_on_snow(Vector2(float(h[0]), float(h[1]))), 5.0)
	var from := Vector2(float(h[0]), float(h[1]))
	for p: Vector2 in WAY_OUT:
		for k: int in 3:
			make_room(_on_snow(from.lerp(p, (k + 1) / 3.0)), 3.4)
		from = p
		await get_tree().process_frame
	for i: int in range(0, loop.size(), 2):
		make_room(_on_snow(loop[i]), 4.4)
		if i % 6 == 0:
			await get_tree().process_frame
			if not is_inside_tree():
				return


func _build_cat() -> void:
	cat = Cat.new()
	cat.floor_at = floor_at
	cat.keep_off = keep_off
	cat.top_ms = float(step.get("speed", 5.2))
	cat.running = ready_to_go()
	add_child(cat)
	var home: Transform3D = home_xf()
	if _st.get("cat") is Array and ready_to_go() and not all_done():
		var c: Array = _st["cat"]
		cat.put(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]))
	else:
		cat.put(home.origin, home.basis.z)
	_seat = _spot(cat, Vector3(0, 0, -0.3))
	var use: Interactables = world.get("interactables") as Interactables  # not usable(): no words at all while it drives
	use.mark_build(use.register(_seat, HATCH_REACH, _seat_words, _board_or_off, func() -> bool: return aboard or (cat.running and _busy <= 0.0 and (due() or all_done()) and not reading())), true)
	if ready_to_go():
		return
	_lid_at = _spot(cat, Vector3(2.5, 0, 1.1))
	_battery_at = _spot(cat, Vector3(2.5, 0, -1.4))
	_starter_at = _spot(cat, Vector3(-2.5, 0, -1.4))
	for k: int in SWEEPS:
		var s: Array = Props.SNOW_ON_LID[k]
		var mi: MeshInstance3D = Props.cushion(s[1], k * 3)
		cat.add_child(mi)
		mi.position = s[0]
		mi.visible = k >= int(_st.get("sweeps", 0))
		_lid_snow.append(mi)
	for k: int in Props.SNOW_ON_ROOF.size():
		var s: Array = Props.SNOW_ON_ROOF[k]
		var mi: MeshInstance3D = Props.cushion(s[1], 20 + k)
		cat.add_child(mi)
		mi.position = s[0]
		_roof_snow.append(mi)
	_pull = Props.pull()
	cat.add_child(_pull)
	_pull.position = Vector3(-1.36, 1.3, -1.45)
	for k: int in 4:
		var c: MeshInstance3D = Props.cell_lamp()
		cat.add_child(c)
		c.position = Vector3(1.27, 1.4, -1.6 + k * 0.1)
		KitMat.apply(c, "repaired", bool(_st.get("warm", false)))
		_cells.append(c)
	_build_socket()
	usable(_lid_at, USE_M, _word(0), _sweep, func() -> bool: return _free() and int(_st.get("sweeps", 0)) < SWEEPS)
	usable(_socket, USE_M + 0.7, _word(1), _take_plug, func() -> bool: return _free() and _wants_plug() and not _carrying)
	usable(_battery_at, USE_M, _word(2), _plug_in, func() -> bool: return _free() and _carrying)
	usable(_starter_at, USE_M, _word(3), _pull_it, func() -> bool: return _free() and bool(_st.get("warm", false)) and not ready_to_go())


func _spot(at: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	at.add_child(n)
	n.position = p
	return n


func _word(k: int) -> String:
	return str((step["prompt"] as Array)[k])


func _free() -> bool:
	return due() and _busy <= 0.0 and not aboard and not reading()


func _build_socket() -> void:
	_socket = Props.socket()
	add_child(_socket)
	var s: Array = step["socket"]
	var at: Vector3 = _on_snow(Vector2(float(s[0]), float(s[1])))
	_socket.global_transform = stand(at, at + _frame.basis.z)
	_plug = Props.plug()
	add_child(_plug)
	_cable = Props.cable()
	add_child(_cable)
	_hang_cable()


func _build_gates() -> void:
	var half: float = float(step.get("half", 3.9))
	for k: int in int(step["count"]):
		var at: Vector3 = spot_at(k)
		@warning_ignore("integer_division")
		var i: int = k * loop.size() / int(step["count"])
		var on: Vector3 = _on_snow(loop[(i + 2) % loop.size()])
		var gate := Node3D.new()
		gate.name = "Flags%d" % k
		add_child(gate)
		gate.global_transform = stand(at, on)
		for sd: int in 2:
			var pole: Node3D = Props.flag(sd)
			gate.add_child(pole)
			pole.global_position = floor_at(gate.to_global(Vector3(half * (1.0 if sd == 0 else -1.0), 0, 0)))
			pole.rotation.y = 0.0 if sd == 0 else PI
			(pole.get_node("Flag") as MeshInstance3D).set_instance_shader_parameter("turn", k * 1.7 + sd * 2.3)
			_set_flag(pole, k * 2 + sd, 1.0 if done(k) else 0.0)
			KitMat.apply(pole.get_node("Lamp"), "repaired", done(k))
		gates.append(gate)


## 0: leaning, stiff with ice; 1: straight, the cloth flying.
func _set_flag(pole: Node3D, which: int, up: float) -> void:
	var lean: float = deg_to_rad(24.0 + float((which * 37) % 19)) * (1.0 - up)
	var way: float = float((which * 53) % 7) * 0.9
	var yaw: float = pole.get_meta("yaw", pole.rotation.y)
	pole.set_meta("yaw", yaw)
	pole.basis = Basis(Vector3(cos(way), 0, sin(way)), lean) * Basis(Vector3.UP, yaw)
	(pole.get_node("Flag") as MeshInstance3D).set_instance_shader_parameter("fly", clampf(up, 0.0, 1.0))


func _build_drifts() -> void:
	if all_done():
		return
	var gone: Array = _st.get("drifts", [])
	var n: int = 0
	for v: Variant in step.get("drifts", []):
		if not gone.any(func(g: Variant) -> bool: return int(g) == n):
			var i: int = int(float(v) / float(step["count"]) * loop.size()) % loop.size()
			var node: Node3D = Props.drift(n * 7 + 2, 8.5, 1.15)
			add_child(node)
			node.global_transform = stand(_on_snow(loop[i]), _on_snow(loop[(i + 2) % loop.size()]))
			_drifts[n] = node
			_pushed[n] = 0.0
		n += 1


# --- Waking it --------------------------------------------------------------------------------------

func _sweep() -> void:
	if not _free() or int(_st.get("sweeps", 0)) >= SWEEPS:
		return
	var k: int = int(_st.get("sweeps", 0))
	_st["sweeps"] = k + 1
	_busy = 0.45
	var mi: MeshInstance3D = _lid_snow[k]
	sound("ri_snowcat_sweep", "sweep", 0.8 + 0.08 * k, -5.0)
	cat.shake(0.12)
	_slide_off(mi, Vector3(-1.6 if k == 0 else 1.6, -1.1, 0.5), 0.55)


func _slide_off(mi: MeshInstance3D, by: Vector3, s: float) -> void:
	var tw: Tween = mi.create_tween().set_parallel()
	tw.tween_property(mi, "position", mi.position + by, s).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mi, "scale", Vector3(0.5, 0.25, 0.5), s).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		mi.visible = false
		Vfx.burst("dust", mi.global_position, Color(0.86, 0.92, 1.0, 0.6), 1.0))


func _wants_plug() -> bool:
	return int(_st.get("sweeps", 0)) >= SWEEPS and not bool(_st.get("warm", false))


func _take_plug() -> void:
	if not _free() or not _wants_plug():
		return
	_carrying = true
	sound("ri_snowcat_plug", "clink", 0.9, -8.0)
	_hang_cable()


func _plug_in() -> void:
	if not _free() or not _carrying:
		return
	_carrying = false
	_st["warm"] = true
	_busy = 1.5
	sound("ri_snowcat_plug", "clunk", 1.1, -6.0)
	_hang_cable()
	for k: int in 4:
		get_tree().create_timer(0.3 + k * 0.3).timeout.connect(_light_cell.bind(k))


func _light_cell(k: int) -> void:
	if k < _cells.size() and is_instance_valid(_cells[k]):
		KitMat.apply(_cells[k], "repaired", true)
		sound("ri_snowcat_cell", "tick", 0.9 + k * 0.12, -9.0)


## The plug on its hook, in Lumi's hands or in the battery, and the cable to it.
func _hang_cable() -> void:
	if not is_instance_valid(_socket):
		return
	var from: Vector3 = _socket.to_global(Vector3(0, 1.16, 0.28))
	var up: Vector3 = from.normalized()
	if _carrying:
		var who: Node3D = lumi()
		var ahead: Vector3 = -who.global_basis.z
		_plug.global_transform = Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), who.global_position + up * 0.85 + ahead * 0.62)
	elif bool(_st.get("warm", false)):
		_plug.global_transform = cat.global_transform * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(1.36, 1.24, -1.45))
	else:
		_plug.global_transform = _socket.global_transform * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.45, 0.72, 0.36))
	var to: Vector3 = _plug.global_transform * Vector3(0, 0, -0.12)
	_cable.global_transform = Transform3D(Basis(), from)
	var mat: ShaderMaterial = _cable.material_override
	mat.set_shader_parameter("to", to - from)
	mat.set_shader_parameter("up", up)
	mat.set_shader_parameter("sag", clampf(1.12 - from.distance_to(to) * 0.05, 0.3, 1.12) if from.distance_to(to) > 1.2 else 0.25)


func _pull_it() -> void:
	if not _free() or not bool(_st.get("warm", false)) or ready_to_go():
		return
	var k: int = int(_st.get("pulls", 0)) + 1
	_st["pulls"] = k
	_busy = 1.1 if k < PULLS else 1.8
	var tw: Tween = _pull.create_tween()
	tw.tween_property(_pull, "position:x", -1.95, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_pull, "position:x", -1.36, 0.5).set_trans(Tween.TRANS_SINE)
	sound("ri_snowcat_cough", "engine_cough", 0.7 + 0.07 * k, -5.0)
	cat.shake(0.45 + 0.2 * k)
	var at: Vector3 = cat.to_global(Vector3(0.93, 3.0, -1.76))
	for p: int in k:
		get_tree().create_timer(0.12 + p * 0.22).timeout.connect(Vfx.burst.bind("steam", at, Color(0.4, 0.42, 0.46, 0.55), 1.0))
	if k == PULLS:
		get_tree().create_timer(0.75).timeout.connect(_catch)


## It runs: lamps on, the last snow off its roof.
func _catch() -> void:
	if not is_instance_valid(cat) or cat.running:
		return
	cat.running = true
	cat.shake(0.8)
	sound("ri_snowcat_catch", "robot_start", 0.6, -5.0)
	for k: int in _roof_snow.size():
		var out: Vector3 = _roof_snow[k].position * Vector3(1, 0, 1)
		_slide_off(_roof_snow[k], (out.normalized() if out.length() > 0.7 else Vector3.LEFT) * 1.5 + Vector3(0, -_roof_snow[k].position.y * 0.8, 0), 0.7 + 0.12 * k)
	_put_cable_away()
	_say(0)


func _put_cable_away() -> void:
	if not is_instance_valid(_socket):
		return
	_plug.global_transform = _socket.global_transform * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.45, 0.72, 0.36))
	_cable.visible = false


## WREN, once each.
func _say(k: int) -> void:
	var said: Array = _st.get("said", [])
	var lines: Array = step.get("lines", [])
	if k >= lines.size() or said.any(func(v: Variant) -> bool: return int(v) == k):
		return
	said.append(k)
	_st["said"] = said
	EventBus.toast.emit(tr(str(lines[k])), "story")


# --- Aboard -----------------------------------------------------------------------------------------

func _seat_words() -> String:
	if aboard:
		return "E   " + tr(_word(5)) if cat.speed < 0.7 else ""
	return "E   " + tr(_word(4))


func _board_or_off() -> void:
	if aboard:
		leave()
	elif cat.running and _busy <= 0.0:
		board()


func board() -> void:
	if aboard or cat == null:
		return
	aboard = true
	_comb_from = Vector3.INF
	cat.body.collision_layer = 0
	sound("ri_snowcat_board", "thunk", 1.0, -8.0)
	var who: Patch = lumi() as Patch
	if who == null or who.sphere_motor == null:
		if lumi() != null:
			lumi().global_transform = Transform3D(cat.global_basis * Basis(Vector3.UP, PI), cat.seat())
		return
	var m: SphereMotor = who.sphere_motor
	_saved = {"speed_mult": m.speed_mult, "ride_height": m.ride_height}
	m.speed_mult = 0.0
	m.ride_height = Props.SEAT_Y
	who.set_meta("aboard", true)  # the parked sled leaves E alone (player/vehicle.gd)
	_holder = Holder.new()
	_holder.lumi = who
	_holder.process_physics_priority = -5
	add_child(_holder)
	var cam: SphereCam = _cam()
	if cam != null:
		_saved["distance"] = cam.distance
		cam.distance = maxf(cam.distance, VIEW_M)
	_sit(who)


func _cam() -> SphereCam:
	var orbit: SliceOrbit = world.get("orbit") as SliceOrbit
	return orbit.cam as SphereCam if orbit != null else null


## Lumi in the hatch, looking ahead; the camera may see how fast he goes.
func _sit(who: Patch) -> void:
	var m: SphereMotor = who.sphere_motor
	var up: Vector3 = cat.global_position.normalized()
	who.global_position = cat.seat()
	m.fwd = cat.heading()
	m.hv = m.fwd * cat.speed
	m.vv = 0.0
	m.grounded = true
	m.hopping = false
	who.global_basis = SphereMath.basis_from_up_fwd(up, m.fwd)
	who.velocity = Vector3.ZERO


## Off the cat, on free ground beside it. here: he is being taken away already (a flight): leave him.
func leave(here: bool = false) -> void:
	if not aboard:
		return
	aboard = false
	_bot_t = 0.0
	if is_instance_valid(_holder):
		_holder.queue_free()
	_holder = null
	if is_instance_valid(track):
		track.lift()
	_keep()
	if is_instance_valid(cat):
		cat.body.collision_layer = PhysLayers.PROP
		cat.speed = 0.0
		cat.yaw_rate = 0.0
		cat.push = 0.0
	var who: Patch = (lumi() if is_instance_valid(world) else null) as Patch
	if who == null or not is_instance_valid(who) or who.sphere_motor == null:
		return
	var m: SphereMotor = who.sphere_motor
	m.speed_mult = float(_saved.get("speed_mult", 1.0))
	m.ride_height = float(_saved.get("ride_height", 0.0))
	m.hv = Vector3.ZERO
	m.set("_jump_lock", 0.25)
	who.remove_meta("aboard")
	var cam: SphereCam = _cam()
	if is_instance_valid(cam) and _saved.has("distance"):
		cam.distance = float(_saved["distance"])
	if not here:
		_beside()
		sound("ri_snowcat_board", "thunk", 0.85, -8.0)


## The first place round the cat where he fits.
func _beside() -> void:
	var who: Patch = lumi() as Patch
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 1.0, 1.1)
	q.shape = box
	q.collision_mask = PhysLayers.PROP | PhysLayers.MOUND
	var spots_: Array[Vector3] = [Vector3(2.6, 0, -0.4), Vector3(-2.6, 0, -0.4), Vector3(2.6, 0, 1.6), Vector3(-2.6, 0, 1.6), Vector3(0, 0, -4.4), Vector3(0, 0, 4.2)]
	for p: Vector3 in spots_:
		var at: Vector3 = floor_at(cat.to_global(p))
		var up: Vector3 = at.normalized()
		q.transform = Transform3D(cat.global_basis, at + up * 0.85)
		if space.intersect_shape(q, 1).is_empty() and not _wet(at):
			who.place_on_sphere(at, cat.heading(), true)
			return
	var reach: TargetReach = TargetReach.for_world(world, true, who)
	who.place_on_sphere(reach.open_spot(cat.global_position), cat.heading())


func _wet(at: Vector3) -> bool:
	var field: SphereField = world.get("field") as SphereField
	return field != null and field.is_water(field.hex_at_exact(at))


func _exit_tree() -> void:
	leave(true)
	_carrying = false


func _keep() -> void:
	if not is_instance_valid(cat) or not cat.is_inside_tree():
		return
	var p: Vector3 = cat.global_position
	var z: Vector3 = cat.heading()
	_st["cat"] = [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(z.x, 0.001), snappedf(z.y, 0.001), snappedf(z.z, 0.001)]
	if is_instance_valid(track):
		_st["strips"] = track.to_save()


func _process(delta: float) -> void:
	if cat == null:
		return
	_busy = maxf(0.0, _busy - delta)
	_far_t -= delta
	if _far_t <= 0.0:
		_far_t = 0.5
		var who: Node3D = lumi()
		cat.sleep(who != null and not on_stage() and who.global_position.distance_to(cat.global_position) > 75.0)
	if _carrying:
		if lumi().global_position.distance_to(_socket.global_position) > CABLE_M:
			_carrying = false  # as far as it goes: back on its hook
			sound("ri_snowcat_plug", "clink", 0.7, -9.0)
		_hang_cable()


func _physics_process(delta: float) -> void:
	if cat == null:
		return
	if not aboard:
		return
	var who: Patch = lumi() as Patch
	if who != null and (world.get("launching") == true or not who.can_process() or OrbitSites.of(world).hop.flying):
		leave(true)
		return
	cat.drive(_wish(who, delta), delta)
	if who != null:
		_sit(who)
	elif lumi() != null:
		lumi().global_transform = Transform3D(cat.global_basis * Basis(Vector3.UP, PI), cat.seat())
	_seat.global_position = cat.global_position if who == null else who.global_position
	_plough(delta)
	_groom()
	_pass_flags()
	_keep_t -= delta
	if _keep_t <= 0.0:
		_keep_t = 1.5
		_keep()


## Where the walking keys point, as the view stands.
func _wish(who: Patch, delta: float) -> Vector3:
	if _bot_t > 0.0:
		_bot_t -= delta
		return _bot_way()
	if who == null:
		return Vector3.ZERO
	var mv: Vector3 = who.input.get_world_move(0.0)
	if who.input.get("world_space") == true:
		return mv
	var cam: SphereCam = _cam()
	return cam.frame.x * mv.x + cam.frame.z * mv.z if cam != null else Vector3.ZERO


func _groom() -> void:
	if not cat.combing:
		if _comb_from != Vector3.INF:
			track.lift()
			_comb_from = Vector3.INF
		return
	var at: Vector3 = cat.to_global(Vector3(0, 0, Cat.COMB_M))
	if _comb_from != Vector3.INF and _comb_from.distance_squared_to(at) < COMB_EVERY * COMB_EVERY:
		return
	_comb_from = at
	track.comb(at)


## The blade in a tongue of blown snow: slower, and it goes down before it.
func _plough(delta: float) -> void:
	var on: bool = false
	var tip: Vector3 = cat.to_global(Vector3(0, 0, 2.4))
	for k: int in _drifts:
		var node: Node3D = _drifts[k]
		if not node.visible:
			continue
		var p: Vector3 = node.to_local(tip)
		if absf(p.x) > 5.0 or absf(p.z) > 2.3 or cat.speed < 0.05:
			continue
		on = true
		if float(_pushed[k]) == 0.0:
			sound("ri_snowcat_plough", "crunch", 0.6, -7.0)
			_say(1)
		_pushed[k] += cat.speed * delta
		var gone: float = clampf(float(_pushed[k]) / 3.4, 0.0, 1.0)
		node.scale = Vector3(1.0 + gone * 0.12, maxf(1.0 - gone, 0.02), 1.0)
		_puff_t -= delta
		if _puff_t <= 0.0:
			_puff_t = 0.22
			Vfx.burst("dust", tip + cat.global_basis.x * randf_range(-1.5, 1.5) + cat.global_basis.y * 0.5, Color(0.88, 0.94, 1.0, 0.7), 1.3)
		if gone >= 1.0:
			node.visible = false
			var list: Array = _st.get("drifts", [])
			list.append(k)
			_st["drifts"] = list
	cat.push = move_toward(cat.push, 1.0 if on else 0.0, delta * (3.0 if on else 1.4))


func _pass_flags() -> void:
	if not due():
		return
	for k: int in gates.size():
		if done(k) or cat.global_position.distance_to(gates[k].global_position) > float(step.get("half", 3.9)) + 0.5:
			continue
		finish(k)
		_raise(k)
		_keep()
		var n: int = done_count()
		if n == 1:
			_say(2)
		elif n * 2 == int(step["count"]):
			_say(3)
		if all_done():
			_close()


func _raise(k: int) -> void:
	sound("ri_snowcat_flags", "ding", 0.62 + 0.035 * done_count(), -8.0)
	for sd: int in 2:
		var pole: Node3D = gates[k].get_child(sd)
		var tw: Tween = pole.create_tween()
		tw.tween_interval(0.14 * sd)
		tw.tween_callback(func() -> void: Vfx.burst("dust", pole.global_position + pole.global_basis.y * 1.2, Color(0.88, 0.94, 1.0, 0.6), 0.8))
		tw.tween_method(func(v: float) -> void: _set_flag(pole, k * 2 + sd, v), 0.0, 1.0, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void: KitMat.apply(pole.get_node("Lamp"), "repaired", true))


## All eight pairs stand: the ring closes where the comb has not been yet, what is left of the drifts sinks.
func _close() -> void:
	track.lift()
	_comb_from = Vector3.INF
	track.close(loop, 3.0)
	for k: int in _drifts:
		var node: Node3D = _drifts[k]
		if node.visible:
			var tw: Tween = node.create_tween()
			tw.tween_property(node, "scale:y", 0.02, 2.0)
			tw.tween_callback(func() -> void: node.visible = false)


# --- The card and the test player ------------------------------------------------------------------

func _next_gate() -> int:
	var best: int = -1
	var low: float = INF
	var z: Vector3 = cat.heading()
	for k: int in gates.size():
		if done(k):
			continue
		var way: Vector3 = gates[k].global_position - cat.global_position
		var d: float = way.length() - way.normalized().dot(z) * 14.0 + (0.0 if done_count() > 0 else k * 100.0)
		if d < low:
			low = d
			best = k
	return best


func focus() -> Dictionary:
	if cat == null or all_done():
		return {}
	if _keys != null and bool(_keys.get("_busy")):
		return _keys.call("hold")
	var hints: Array = step["hint"]
	if not cat.running:
		if int(_st.get("sweeps", 0)) < SWEEPS:
			return {"pos": _lid_at.global_position, "text": tr(str(hints[0]))}
		if _carrying:
			return {"pos": _battery_at.global_position, "text": tr(str(hints[2]))}
		if _wants_plug():
			return {"pos": _socket.to_global(Vector3(0, 0, 1.2)), "text": tr(str(hints[1]))}
		return {"pos": _starter_at.global_position, "text": tr(str(hints[3]))}
	if not aboard:
		return {"pos": cat.to_global(Vector3(2.5, 0, -0.4)), "text": tr(str(hints[4]))}
	return {"pos": gates[_next_gate()].global_position, "text": says(str(step["text"]))}


func use_focus() -> void:
	if DevHooks.has("snowcat-keys") and not on_stage():
		if _keys == null:
			_keys = (load("res://planet/planets/rime/jobs/snowcat_keys.gd") as GDScript).new()
			_keys.set("job", self)
			add_child(_keys)
		return
	if cat == null or all_done() or _busy > 0.0:
		return
	if aboard:
		_bot_t = 3.0
	elif cat.running:
		board()
	elif int(_st.get("sweeps", 0)) < SWEEPS:
		_sweep()
	elif _carrying:
		_plug_in()
	elif _wants_plug():
		_take_plug()
	elif not ready_to_go():
		_pull_it()


## Steering for the test player: out along the lane, then along the track to the next pair.
func _bot_way() -> Vector3:
	var k: int = _next_gate()
	if k < 0:
		return Vector3.ZERO
	return way_to(k)


func way_to(k: int) -> Vector3:
	var here3: Vector3 = _frame.affine_inverse() * cat.global_position
	var here := Vector2(here3.x, here3.z)
	var to: Vector2
	if here.length() < WAY_OUT[-1].length() - 1.0:
		for p: Vector2 in WAY_OUT:
			to = p
			if p.length() > here.length() + 3.0:
				break
		if here.length() > 18.0 and here.distance_to(to) > 22.0:  # come in from another side: straight out again
			to = here.normalized() * WAY_OUT[-1].length()
	else:
		var n: int = loop.size()
		var at: int = Loop.nearest(loop, here)
		@warning_ignore("integer_division")
		var goal: int = k * n / int(step["count"])
		@warning_ignore("integer_division")
		var by: int = posmod(goal - at + n / 2, n) - n / 2
		to = loop[posmod(at + clampi(by, -4, 4), n)]
	return (_on_snow(to) - cat.global_position).slide(cat.global_position.normalized()).normalized()


# --- Pictures ---------------------------------------------------------------------------------------

func _behind(back: float, high: float, side: float = 0.0) -> Vector3:
	return cat.to_global(Vector3(side, high, -back))


func stage_shots() -> Array:
	var home: Transform3D = home_xf()
	var around: Vector3 = _on_snow(loop[8])
	var far: Vector3 = _frame.origin
	return [
		{"name": "asleep", "eye": home * Vector3(6.5, 3.4, 6.5), "look": home * Vector3(0, 1.2, -0.4)},
		{"name": "cable", "set": _shot_cable, "eye": home * Vector3(7.5, 3.6, 1.8), "look": home * Vector3(1.6, 1.0, -2.0)},
		{"name": "runs", "set": _shot_runs, "eye": home * Vector3(-5.5, 3.0, 6.0), "look": home * Vector3(0, 1.4, 0), "wait": 1.6},
		{"name": "drive", "set": _shot_drive.bind(12), "eye": _shot_eye(12, 10.0, 5.6, 1.5), "look": _shot_eye(12, -5.0, 0.8, 0.0), "wait": 1.4},
		{"name": "front", "set": _shot_drive.bind(12), "eye": _shot_eye(12, -9.0, 3.0, 5.0), "look": _shot_eye(12, 1.0, 1.2, 0.0), "wait": 0.4},
		{"name": "drift", "set": _shot_drift, "eye": _shot_eye(_drift_i() - 4, 9.0, 5.0, 3.0), "look": _shot_eye(_drift_i(), 0.0, 0.6, 0.0), "wait": 0.7},
		{"name": "night", "set": _shot_drive.bind(12), "eye": _shot_eye(12, 10.0, 4.6, 3.0), "look": _shot_eye(12, -6.0, 0.8, 0.0), "night": true, "wait": 1.2},
		{"name": "ring", "set": _shot_ring, "eye": far + far.normalized() * 62.0 + (around - far) * 1.9, "look": far, "wait": 0.8},
		{"name": "ribs", "eye": _shot_eye(20, 5.0, 2.4, 1.0), "look": _shot_eye(20, -3.0, 0.0, 0.0), "wait": 0.4},
	]


func _shot_eye(i: int, back: float, high: float, side: float) -> Vector3:
	var at: Vector3 = _on_snow(loop[posmod(i, loop.size())])
	return stand(at, _on_snow(loop[posmod(i + 2, loop.size())])) * Vector3(side, high, -back)


func _drift_i() -> int:
	return int(float(step["drifts"][0]) / float(step["count"]) * loop.size())


func _shot_cable() -> void:
	while int(_st.get("sweeps", 0)) < SWEEPS:
		_busy = 0.0
		_sweep()
	_carrying = true
	lumi().global_transform = Transform3D(stand(home_xf() * Vector3(3.4, 0, -2.4), cat.global_position).basis * Basis(Vector3.UP, PI), home_xf() * Vector3(3.4, 0, -2.4))
	await get_tree().create_timer(0.8).timeout


func _shot_runs() -> void:
	_st["sweeps"] = SWEEPS
	for mi: MeshInstance3D in _lid_snow:
		mi.visible = false
	_carrying = false
	_st["warm"] = true
	_st["pulls"] = PULLS
	_busy = 0.0
	for k: int in 4:
		_light_cell(k)
	_catch()
	await get_tree().create_timer(1.6).timeout
	board()


func _shot_drive(i: int) -> void:
	if not cat.running:
		await _shot_runs()
	board()
	_put_on(i - 14)
	for k: int in 1500:  # as fast as it can: the picture stage is slow
		var on: int = posmod(i - Loop.nearest(loop, _base2(cat.global_position)), loop.size())
		if on == 0 or on > loop.size() - 5:
			break
		_bot_t = 1.0
		_physics_process(1.0 / 60.0)
	await get_tree().process_frame


func _put_on(i: int) -> void:
	track.lift()
	cat.put(_on_snow(loop[posmod(i, loop.size())]), _on_snow(loop[posmod(i + 2, loop.size())]) - _on_snow(loop[posmod(i, loop.size())]))


func _base2(p: Vector3) -> Vector2:
	var q: Vector3 = _frame.affine_inverse() * p
	return Vector2(q.x, q.z)


func _shot_drift() -> void:
	await _shot_drive(_drift_i() - 2)


func _shot_ring() -> void:
	for k: int in int(step["count"]):
		if not done(k):
			finish(k)
			_raise(k)
	_close()
	await get_tree().create_timer(3.4).timeout
