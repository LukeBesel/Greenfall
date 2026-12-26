class_name Conveyor
extends Node3D
## Conveyor feeder at the base: a yellow hopper pad with a roller turntable, and powered troughed
## belts. Bales dropped on the pad (by haulers or Patch) are turned toward their route and ride
## the belt into the depot scale, or up the incline into the recycler when auto-route says so.

const PAD_HALF: float = 0.9
const BELT_W: float = 0.78
const FEED_INTERVAL: float = 0.35
const LIFT_S := 0.25
const TURN_S := 0.3

## One belt route: a polyline of belt-surface points and the bales riding it.
class Line:
	var pts: Array[Vector3] = []
	var lens: Array[float] = []
	var total: float = 0.0
	var items: Array = []  # [{"cube": JunkCube, "s": float}], farthest first
	var to: String = "depot"

	func _init(p: Array[Vector3], dest: String) -> void:
		pts = p
		to = dest
		for i: int in range(1, pts.size()):
			lens.append(pts[i].distance_to(pts[i - 1]))
			total += lens[-1]

	func point_at(s: float) -> Vector3:
		var acc: float = 0.0
		for i: int in lens.size():
			if s <= acc + lens[i] or i == lens.size() - 1:
				return pts[i].lerp(pts[i + 1], clampf((s - acc) / maxf(lens[i], 0.001), 0.0, 1.0))
			acc += lens[i]
		return pts[-1]

	func dir_at(s: float) -> Vector3:
		var acc: float = 0.0
		for i: int in lens.size():
			if s <= acc + lens[i] or i == lens.size() - 1:
				return (pts[i + 1] - pts[i]).normalized()
			acc += lens[i]
		return Vector3.FORWARD

	func entry_free(gap: float) -> bool:
		if items.is_empty():
			return true
		var last: Dictionary = items[-1]
		return float(last["s"]) > gap + (last["cube"] as JunkCube).size


var stations: Stations
var lines: Dictionary = {}  # dest -> Line
var distance: float = 0.0
var _belt_mats: Array[ShaderMaterial] = []
var _rollers: Array[Node3D] = []
var _turntable: Node3D
var _turn_rollers: Array[Node3D] = []
var _pending: JunkCube  # bale on the turntable
var _pending_dest := ""
var _feed_t: float = 0.0
var _lamp: StandardMaterial3D
var _frame_mat: ShaderMaterial
var _steel: StandardMaterial3D
var _t: float = 0.0
var _draw_due := false
var _busy := false
var _looked := false
var _near_pad: Array[JunkCube] = []
var _turn_motion: Tween
var _turn_left := 0.0
var _turn_delta := 0.0


func _ready() -> void:
	_frame_mat = Mats.worn_paint(Color(0.93, 0.68, 0.14), 0.75, 0.5, 51.0, 0.6)
	_steel = Mats.metal("dark_steel")
	_build_pad()
	var hp: Vector3 = hopper_pos()
	var main: Array[Vector3] = [hp + Vector3(-PAD_HALF - 0.05, 0.16, 0), hp + Vector3(-2.0, 0.52, 0), Vector3.ZERO]
	main[2] = scale_end(main[1])
	_add_line(main, "depot")
	YardArt.kitify(self)  # [yard] bevelled kit parts and shaders


func hopper_pos() -> Vector3:
	return stations.hopper_at if stations else Stations.HOPPER_POS


## Where the belt from `from` lets go of its bales: over the scale's rim, on the side it comes from.
## At a base laid out like the first one the belt passes the bin, so it ends on the far side from it.
static func scale_end(from: Vector3) -> Vector3:
	var c: Vector3 = Stations.SCALE_POS
	if from.z > c.z + 1.0 and from.x > 0.0:
		return Vector3(1.25, from.y, c.z + 1.1)
	var d: Vector3 = Vector3(from.x - c.x, 0, from.z - c.z).normalized() * 1.6
	return Vector3(c.x + d.x, from.y, c.z + d.z)


func pad_contains(p: Vector3) -> bool:
	var lp: Vector3 = _l(p)  # [orbD] world -> belt-local
	var d: Vector3 = lp - hopper_pos()
	var height := absf(lp.y) if JunkCube.planet_radius > 0.0 else lp.y
	return absf(d.x) <= PAD_HALF and absf(d.z) <= PAD_HALF and height < 1.6


func speed() -> float:
	return float(stations.def("conveyor").get("belt_speed", 1.1)) * Stations.belt_mult() if stations else 1.1


func add_recycler_line() -> void:
	if lines.has("recycler"):
		return
	var hp: Vector3 = hopper_pos()
	if stations == null or stations.recycler == null:
		return
	_add_line(stations.recycler.belt_path(hp + Vector3(0, 0.16, -PAD_HALF - 0.05)), "recycler")
	YardArt.kitify(self)  # [yard]


## Fast-build flourish when bought.
func build_in() -> void:
	for c: Node in get_children():
		if c is Node3D and not (c is JunkCube):
			var n: Node3D = c
			var final: Vector3 = n.position
			n.position = final + Vector3(0, 6.0, 0)
			var tw := n.create_tween()
			tw.tween_interval(randf_range(0.0, 0.8))
			tw.tween_property(n, "position", final, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var tw2 := create_tween()
	tw2.tween_interval(1.25)
	tw2.tween_callback(func() -> void:
		Audio.play_machine("clunk", self, 0.9, -4.0)
		Audio.play_machine("servo", self, 0.7, -8.0)
		Vfx.burst("dust", hopper_pos() + Vector3(0, 0.2, 0), Color(0.7, 0.65, 0.6, 0.6), 1.5))


# --- Construction -------------------------------------------------------------------

func _build_pad() -> void:
	# The pad, gantry and drive are one modelled part, the turntable another on its own node
	# (systems/camp/machines/conveyor_model.gd). The sign: data/machine_art.json.
	var hp: Vector3 = hopper_pos()
	ConveyorModel.pad(self, hp, PAD_HALF)
	_turntable = Node3D.new()
	_turntable.name = "Turntable"
	_turntable.position = hp + Vector3(0, 0.1, 0)
	add_child(_turntable)
	ConveyorModel.turntable(_turntable)
	var lamp := MeshInstance3D.new()
	lamp.mesh = ProcMesh.sphere(0.08, 12, 6)
	_lamp = Mats.lamp(Color(1.0, 0.6, 0.15), 0.6)
	lamp.material_override = _lamp
	lamp.position = hp + Vector3(PAD_HALF + 0.05, 2.47, PAD_HALF + 0.1)
	add_child(lamp)
	var sb := StaticBody3D.new()
	sb.position = hp
	add_child(sb)
	for spec2: Array in [[Vector3(-PAD_HALF - 0.05, 1.15, PAD_HALF + 0.1), Vector3(0.12, 2.3, 0.12)], [Vector3(PAD_HALF + 0.05, 1.15, PAD_HALF + 0.1), Vector3(0.12, 2.3, 0.12)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec2[1]
		cs.shape = bs
		cs.position = spec2[0]
		sb.add_child(cs)


func _add_line(p: Array[Vector3], dest: String) -> void:
	var line := Line.new(p, dest)
	lines[dest] = line
	for i: int in range(1, p.size()):
		_belt_segment(p[i - 1], p[i], i == 1, i == p.size() - 1)


func _belt_segment(a: Vector3, b: Vector3, first: bool, last: bool) -> void:
	var d: Vector3 = b - a
	var length: float = d.length()
	var x: Vector3 = d / length
	var z: Vector3 = x.cross(Vector3.UP).normalized()
	var y: Vector3 = z.cross(x)
	var seg := Node3D.new()
	seg.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
	add_child(seg)
	var belt := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(length, BELT_W)
	belt.mesh = pm
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://art/shaders/belt.gdshader")
	bm.set_shader_parameter("length_m", length)
	bm.set_shader_parameter("width_m", BELT_W)
	bm.set_shader_parameter("grit", AssetLib.tex("rubble", "nor_gl"))
	belt.material_override = bm
	seg.add_child(belt)
	_belt_mats.append(bm)
	# Frame, drums, idlers and the knuckle between runs: one modelled mesh for the run, and one
	# for its legs down to the ground (in this node's space).
	ConveyorModel.run(seg, length, first, last)
	ConveyorModel.legs(self, a, b)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length, 0.3, BELT_W + 0.12)
	cs.shape = bs
	cs.position = Vector3(0, -0.17, 0)
	sb.add_child(cs)
	seg.add_child(sb)


func _roller(parent: Node3D, pos: Vector3, r: float, w: float) -> void:
	var piv := Node3D.new()
	piv.position = pos
	parent.add_child(piv)
	var m := MeshInstance3D.new()
	m.mesh = ProcMesh.cyl(r, r, w, 14)
	m.material_override = Mats.metal("steel")
	m.rotation_degrees = Vector3(90, 0, 0)
	piv.add_child(m)
	piv.set_meta("r", r)
	_rollers.append(piv)


# --- Running ------------------------------------------------------------------------

## A frame can contain several ticks. Each tick still owns the distances, gaps, claims,
## queue capacity and handoffs. The only pose a machine needs is the one at its intake.
func _physics_process(delta: float) -> void:
	if stations and stations.processing_held():
		return
	_t += delta
	var v: float = speed()
	distance += v * delta
	_draw_due = true
	_busy = _pending != null
	for dest: String in lines:
		var line: Line = lines[dest]
		_busy = _busy or not line.items.is_empty()
		_advance(line, v, delta)
	_feed_t -= delta
	if _turn_motion == null and _feed_t <= 0.0:
		_try_feed()
	if _turn_motion:
		_turn_left -= delta
		_turn_delta += delta
		if _turn_left <= 0.0:
			_finish_turn()


func _process(_delta: float) -> void:
	_looked = false
	_near_pad.clear()
	if not _draw_due or (stations and stations.processing_held()):
		return
	_draw_due = false
	for m: ShaderMaterial in _belt_mats:
		m.set_shader_parameter("scroll", distance)
	for r: Node3D in _rollers:
		r.rotation.z = -distance / float(r.get_meta("r", 0.05))
	if _lamp:
		_lamp.emission_energy_multiplier = lamp_energy(_t, Settings.calm_light()) if _busy else 0.6
	_draw_turn()
	_draw_loads()


func _draw_loads() -> void:
	for dest: String in lines:
		var line: Line = lines[dest]
		for it: Dictionary in line.items:
			if is_instance_valid(it["cube"]) and float(it["s"]) > 0.0:
				_place_on_line(line, it["cube"], float(it["s"]))


static func lamp_energy(t: float, calm: bool) -> float:
	return 2.5 if calm else 2.5 + sin(t * 9.0) * 1.5


func _advance(line: Line, v: float, delta: float) -> void:
	var gap: float = float(stations.def("conveyor").get("gap", 0.75)) if stations else 0.75
	var i: int = 0
	while i < line.items.size():
		var it: Dictionary = line.items[i]
		if not is_instance_valid(it["cube"]) or (it["cube"] as JunkCube).is_queued_for_deletion():
			line.items.remove_at(i)
			continue
		var c: JunkCube = it["cube"]
		var limit: float = line.total
		if i > 0:
			limit = float(line.items[i - 1]["s"]) - gap - c.size * 0.5
		var s: float = minf(float(it["s"]) + v * delta, maxf(limit, float(it["s"])))
		it["s"] = s
		if i == 0 and s >= line.total - 0.001 and _deliver(line, c, s):
			continue
		i += 1


func _place_on_line(line: Line, c: JunkCube, s: float) -> void:
	var dir := line.dir_at(s)
	var up := dir.cross(Vector3.UP).normalized().cross(dir)
	c.global_position = _g(line.point_at(s) + up * (c.size * 0.5 + 0.01))
	c.global_basis = (global_basis if is_inside_tree() else Basis()) * Basis.looking_at(Vector3(dir.x, 0, dir.z).normalized() if absf(dir.y) < 0.99 else Vector3.FORWARD, Vector3.UP)


func _deliver(line: Line, c: JunkCube, s: float) -> bool:
	if line.to == "recycler" and (stations == null or stations.recycler == null or not stations.recycler.can_feed()):
		return false
	# Finish at the true exit even if the last frame showed this bale well up the belt.
	line.items.remove_at(0)
	_place_on_line(line, c, s)
	if line.to == "recycler":
		stations.recycler.feed(c)
		return true
	var dir: Vector3 = line.dir_at(line.total)
	if stations:
		stations.release_cube(c, c.global_position + _gd(dir) * 0.15, _gd(dir * speed() + Vector3(0, -0.3, 0)))  # [orbD]
	Audio.play_machine("thud", self, 1.1, -12.0)
	return true


## Search the world once per frame when the feeder is ready. Keep an extra
## 8 m on each side (120 m/s at 15 fps) and recheck nearby moving bales on each tick.
func _look_around() -> void:
	_looked = true
	var here := global_transform.affine_inverse()
	var pad := hopper_pos()
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		var c := n as JunkCube
		if not c:
			continue
		var d := here * c.global_position - pad
		if absf(d.x) <= PAD_HALF + 8.0 and absf(d.z) <= PAD_HALF + 8.0:
			_near_pad.append(c)


## A Haul Bug can create a new delivery between ticks of this very frame.
func _enter_tree() -> void:
	get_tree().node_added.connect(_new_bale)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_new_bale)


func _new_bale(n: Node) -> void:
	if _looked and n is JunkCube:
		_near_pad.append(n as JunkCube)


func _try_feed() -> void:
	if _turn_motion:
		return
	var cube: JunkCube = null
	var from_patch: bool = false
	# Patch standing on the pad: his carried bales hop onto the turntable one by one.
	var p: Node3D = stations.patch_node() if stations else null
	if p and p.can_process() and pad_contains(p.global_position) and p.has_method("pop_carried_cube"):
		cube = p.pop_carried_cube()
		from_patch = cube != null
	if cube == null:
		if not _looked:
			_look_around()
		for candidate: Variant in _near_pad:
			if not is_instance_valid(candidate):
				continue
			var c: JunkCube = candidate
			if c.carried or c.claimed or c.is_queued_for_deletion() or not c.is_inside_tree():
				continue
			if not c.is_in_group("junk_cube") or not pad_contains(c.global_position):
				continue
			cube = c
			break
	if cube == null:
		return
	var routing := lines.has("recycler") and stations != null
	var dest := stations.next_route(false) if routing else "depot"
	var line: Line = lines.get(dest, lines["depot"])
	if not line.entry_free(float(stations.def("conveyor").get("gap", 0.75)) if stations else 0.75):
		# Belt backed up: leave the bale on the pad for now.
		if from_patch and stations:
			stations.release_cube(cube, _g(hopper_pos() + Vector3(randf_range(-0.3, 0.3), 0.7, randf_range(-0.3, 0.3))))  # [orbD]
		_feed_t = 0.3
		return
	if routing:
		stations.next_route()  # Count one admission, regardless of retries on either belt.
	_turn_and_push(cube, line)


func _turn_and_push(cube: JunkCube, line: Line) -> void:
	_pending = cube
	_pending_dest = line.to
	cube.claimed = true
	cube.set_carried(true)
	if cube.get_parent() != self:
		if cube.get_parent():
			cube.reparent(self, true)
		else:
			add_child(cube)
	var start: Vector3 = _l(cube.global_position)  # [orbD] the turn-and-push runs in belt-local space
	var center: Vector3 = hopper_pos() + Vector3(0, 0.2 + cube.size * 0.5, 0)
	var dir: Vector3 = line.dir_at(0.0)
	var yaw: float = atan2(-dir.x, -dir.z)
	var entry: Vector3 = line.pts[0] + Vector3(0, cube.size * 0.5 + 0.02, 0)
	var push_s := 0.75 / maxf(speed(), 0.2)
	_turn_left = LIFT_S + TURN_S + push_s
	_turn_delta = 0.0
	var tw := create_tween()
	tw.pause()  # only elapsed play time drives this animation, even during a load or a launch
	_turn_motion = tw
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(cube):
			var top: Vector3 = (start + center) * 0.5 + Vector3(0, 0.25, 0)
			cube.global_position = _g(start.lerp(top, t).lerp(top.lerp(center, t), t))
		, 0.0, 1.0, LIFT_S)
	tw.tween_callback(func() -> void:
		Audio.play_machine("clunk", self, 1.1, -9.0)
		Audio.play_machine("servo", self, 0.9, -12.0))
	var yaw0: float = _turntable.rotation.y
	var target: float = yaw0 + wrapf(yaw - yaw0, -PI, PI)
	tw.tween_method(func(a: float) -> void:
		_turntable.rotation.y = a
		if is_instance_valid(cube):
			cube.global_basis = (global_basis if is_inside_tree() else Basis()) * Basis(Vector3.UP, a)
		, yaw0, target, TURN_S).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(t: float) -> void:
		for r: Node3D in _turn_rollers:
			r.rotation.x = -t * 8.0
		if is_instance_valid(cube):
			cube.global_position = _g(center.lerp(entry, t))
		, 0.0, 1.0, push_s)


func _draw_turn() -> void:
	if _turn_motion and _turn_motion.is_valid() and _turn_delta > 0.0:
		_turn_motion.custom_step(_turn_delta)
		_turn_delta = 0.0


## The turn ends on a tick even if no frame is drawn then. Keep the original last push
## pose at s = 0, and let the next tick start moving this load along the belt.
func _finish_turn() -> void:
	_draw_turn()
	if _turn_motion.is_valid():
		_turn_motion.kill()
	_turn_motion = null
	if is_instance_valid(_pending) and not _pending.is_queued_for_deletion():
		var line: Line = lines[_pending_dest]
		line.items.append({"cube": _pending, "s": 0.0})
	_pending = null
	_pending_dest = ""
	_feed_t = FEED_INTERVAL


## Dev/screenshot helper: spreads bales along the belts (the last one waits on the pad).
func demo_load(cubes: Array[JunkCube]) -> void:
	var i: int = 0
	for dest: String in ["depot", "recycler"]:
		if not lines.has(dest):
			continue
		var line: Line = lines[dest]
		var n: int = 3 if dest == "depot" else 1
		for k: int in n:
			if i >= cubes.size() - 1:
				break
			var c: JunkCube = cubes[i]
			i += 1
			c.claimed = true
			c.set_carried(true)
			c.reparent(self, true)
			line.items.append({"cube": c, "s": line.total * (0.85 - 0.3 * k) if dest == "depot" else line.total * 0.55})
	for k2: int in range(i, cubes.size()):
		cubes[k2].global_position = _g(hopper_pos() + Vector3(-0.2 + (k2 - i) * 0.1, 0.5 + (k2 - i) * 0.7, 0.1))  # [orbD]


func held_dicts() -> Array:
	if _draw_due:
		_draw_loads()  # a save or yard move between ticks must see the current pose as well as belt_m
	var out: Array = []
	for dest: String in lines:
		for it: Dictionary in (lines[dest] as Line).items:
			if is_instance_valid(it["cube"]):
				var record := (it["cube"] as JunkCube).to_dict()
				record["belt_to"] = dest
				record["belt_m"] = it["s"]
				out.append(record)
	if _pending and is_instance_valid(_pending):
		var pending := _pending.to_dict()
		pending["belt_to"] = _pending_dest
		out.append(pending)
	return out


## The turntable and both belts already counted these bales. Continue
## their assigned trip even if the player has since changed auto-route.
func restore_bale(cube: JunkCube, record: Dictionary) -> bool:
	var line: Line = lines.get(record.get("belt_to", ""))
	if not line:
		return false
	add_child(cube)
	if not record.has("belt_m"):
		cube.position = hopper_pos() + Vector3.UP * (0.2 + cube.size * 0.5)
		_turn_and_push(cube, line)
	else:
		cube.claimed = true
		cube.set_carried(true)
		var s := clampf(float(record["belt_m"]), 0.0, line.total)
		line.items.append({"cube": cube, "s": s})
		_place_on_line(line, cube, s)
	return true


# --- [orbD] Machine-local <-> world (identity on the flat game, where the machines sit at the
# origin; on a globe the Stations node stands in the start site's frame) -------------------------

func _g(p: Vector3) -> Vector3:
	return global_transform * p if is_inside_tree() else p


func _gd(v: Vector3) -> Vector3:
	return global_basis * v if is_inside_tree() else v


func _l(p: Vector3) -> Vector3:
	return to_local(p) if is_inside_tree() else p
