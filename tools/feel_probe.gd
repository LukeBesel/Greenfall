class_name FeelProbe
extends Node
## [v6feel] Scripted feel checks on the round game: a timeline drives Lumi (FeelInput) and the probe
## prints what a player would notice, as `[feel]` lines. Headless, add `-- --fresh --orbit --no-intro`:
##   --feel=carry --orbit-carry=N   gap between the carried bales and Lumi's body, per phase
##                                  (idle, walk, turn, boost, stop, put down, pick up). Exit 1 if a
##                                  bale ever touches a solid part of him.
##   --feel=move                    start / stop times, top speeds, hover height jitter.
##   --feel=cam                     camera arm and jumps along a walk (--feel-walk=x,z;x,z;... in
##                                  metres from the start cell).
##   --feel=snag                    pushes Lumi at the known snag corners; reports ground covered.
##   --feel=walk                    snag walk: Lumi really walks random straight legs through each
##                                  hub town (--feel-hubs=0,1,.. default all, --feel-legs=N per hub,
##                                  --feel-seed=S). "clear" legs keep 0.15 m off everything, "graze"
##                                  legs brush something, "step" legs cross something under 0.5 m
##                                  (kerbs, steps, low planters: he hovers over up to 0.45 m). Then
##                                  glancing pushes past small things (--feel-props=N per hub). Prints each catch (speed under half for
##                                  0.25 s), hop (the ride height kicks) and swerve as `[snag]` lines
##                                  with the collider. Exit 1 (with --feel-quit) on a catch.
##                                  --feel-boost walks the legs boosting. Add --fixed-fps 60 before
##                                  `--` to run faster than real time.
##   --feel=numbers                 [g9] the handling in figures, with the stick held as a key is: start,
##                                  stop, reverse, a 90 degree corner, an about-face, a tap, a half
##                                  stick, the hop (held, tapped, at a walk), the boost, the scoop walk,
##                                  and what the camera does meanwhile (`[num]` lines; --feel-walk=x,z;x,z
##                                  is the straight it uses). The before/after table of a tuning pass.
##   --feel=sweep                   [g9] the scoop's rhythm: Lumi sweeps a straight lane through the nearest
##                                  junk with the scoop held (--feel-sweep-s=25 seconds, --feel-baler
##                                  presses a bale when the chest is full): takes a second, where each
##                                  piece was when taken, time with nothing in reach, time blocked, and
##                                  what is left in the lane behind him (`[sweep]` lines).
##   --feel=camtown                 [g9] the follow camera through a town: random legs as --feel=walk
##                                  (--feel-hubs, --feel-legs, --feel-seed), the view kept behind the walk
##                                  as a player does, then a look all the way round at each leg's end
##                                  (twice: the play pitch and nearly level). Counts arm pops, time with
##                                  Lumi hidden or hidden behind something, the camera inside a prop or a
##                                  heap, pitch swings (`[cam]` lines with the place, worst first).
##   --feel=townmap --feel-out=/abs/file.png [--feel-hubs=0] [--feel-r=110]
##                                  [g9] a 1 m map of a town for choosing routes: walls and props (dark),
##                                  junk heaps (brown), water (blue), free ground (pale), free ground
##                                  under a roof (green), slopes over 8 degrees (orange tint). North (-z) is up.
##   --feel=camshot --feel-at="x,z,yaw,pitch[,dist];..." --feel-out=/abs/prefix   (rendered)
##                                  [g9] stills from the play camera: Lumi at x,z of the hub (--feel-hubs=N),
##                                  the camera turned yaw degrees from north, pitch in radians.
##   --feel=cam with --feel-out=/abs/prefix [--feel-every=6]   (rendered) saves frames along the walk
##                                  and through a look all the way round at its end.
##   --feel=shore [--feel-hubs=N] [--feel-step=3] [--feel-headings=12] [--feel-push-s=0.5]
##                                  [g9] the lake rule, proved: from every point of a town's shores (one every
##                                  --feel-step m) Lumi is pushed every way (walking), run at the water on the
##                                  boost, and wandered along the shore with the stick mostly at the water.
##                                  FAIL (exit 1 with --feel-quit) on any tick in the water without Hover Jets,
##                                  and on a push that does not move him though the shore rule lets him go
##                                  and nothing solid is in the way (`[shore]` lines).
##                                  --feel-part=K/N: the K-th of N runs that together make the whole check: the
##                                  pushes shared out by shore point, the boost runs and wanders in the first.
## --feel-quit quits when the timeline ends.

class FeelInput:
	extends InputSource
	var stick := Vector3.ZERO  # camera-local (x right, z back), or world space with world_space
	var world_space: bool = false
	var boost: bool = false
	var scoop: bool = false
	var jump: bool = false
	var jump_hold: bool = false  # [v11jump] the hop button stays down
	var cube: bool = false
	var interact: bool = false
	var drop: bool = false

	func get_world_move(_cam_yaw: float) -> Vector3:
		return stick

	func scoop_held() -> bool:
		return scoop

	func boost_held() -> bool:
		return boost

	func jump_pressed() -> bool:
		var j: bool = jump
		jump = false
		return j

	func jump_held() -> bool:
		return jump_hold

	func cube_pressed() -> bool:
		var c: bool = cube
		cube = false
		return c

	func interact_pressed() -> bool:
		var i: bool = interact
		interact = false
		return i

	func drop_pressed() -> bool:
		var d: bool = drop
		drop = false
		return d


var so: Node  # SliceOrbit
var lumi: Patch
var inp := FeelInput.new()
var mode: String = ""
var _t: float = 0.0
var _phase: String = ""
var _steps: Array = []  # [until_s, name, Callable(inp, t_in_phase)]
var _acc: Dictionary = {}
var _fail: bool = false
var _done: bool = false
var _shot_next: float = 0.0
var _shot_n: int = 0
var _verts: Dictionary = {}  # Mesh -> PackedVector3Array (thinned)


static func attach(p_so: Node) -> void:
	var p := FeelProbe.new()
	p.name = "FeelProbe"
	p.so = p_so
	p.mode = DevHooks.get_s("feel", "carry")
	p_so.w.add_child(p)


func _ready() -> void:
	lumi = so.w.get("patch")
	process_physics_priority = 100  # after Lumi's own step
	await get_tree().create_timer(DevHooks.get_f("feel-delay", 3.0)).timeout
	lumi.input = inp
	match mode:
		"carry":
			_steps = _carry_steps()
		"move":
			_steps = _move_steps()
		"tour":
			GameState.upgrades["baler"] = 1
			_steps = _tour_steps()
		"bale":  # press a full chest, pick the bale up on the move, carry, boost, put down
			GameState.upgrades["baler"] = 1
			lumi.compartment.add("plastic", lumi.capacity() * 0.7)
			lumi.compartment.add("metal", lumi.capacity() * 0.25)
			_steps = _bale_steps()
		"map":
			_map()
			return
		"snag":
			_snag()
			return
		"walk":
			_snag_walk()
			return
		"props":
			_props_audit()
			return
		"cam":
			_cam_walk()
			return
		"camwall":
			_cam_wall()
			return
		"numbers":
			_numbers()
			return
		"sweep":
			_sweep()
			return
		"camtown":
			_cam_town()
			return
		"townmap":
			_town_map()
			return
		"camshot":
			_cam_shot()
			return
		"shore":
			_shore()
			return
	_t = 0.0
	set_physics_process(true)
	print("[feel] %s: start, design %s, %d bales" % [mode, lumi.model.variant, lumi.carried.size()])


func _fwd(i: FeelInput, _t_in: float) -> void:
	i.stick = Vector3(0, 0, -1)


func _carry_steps() -> Array:
	return [
		[1.5, "idle", func(i: FeelInput, _s: float) -> void: i.stick = Vector3.ZERO],
		[4.5, "walk", _fwd],
		[5.5, "stop", func(i: FeelInput, _s: float) -> void: i.stick = Vector3.ZERO],
		[9.5, "turn", func(i: FeelInput, s: float) -> void: i.stick = Vector3(sin(s * 3.0), 0, -cos(s * 3.0))],
		[11.0, "zigzag", func(i: FeelInput, s: float) -> void: i.stick = Vector3(1.0 if fmod(s, 0.5) < 0.25 else -1.0, 0, 0)],
		[15.0, "boost", func(i: FeelInput, _s: float) -> void:
			i.stick = Vector3(0, 0, -1)
			i.boost = true],
		[16.5, "boost_stop", func(i: FeelInput, _s: float) -> void:
			i.stick = Vector3.ZERO
			i.boost = false],
		[18.5, "scoop_walk", func(i: FeelInput, _s: float) -> void:
			i.stick = Vector3(0, 0, -1)
			i.scoop = true],
		[19.5, "jump", func(i: FeelInput, s: float) -> void:
			i.scoop = false
			i.stick = Vector3(0, 0, -1)
			i.jump = s < 0.05],
		[20.5, "put_down", func(i: FeelInput, s: float) -> void:
			i.stick = Vector3.ZERO
			i.drop = s < 0.02],
		[22.0, "pick_up", func(i: FeelInput, s: float) -> void: i.interact = s < 0.02],
	]


func _move_steps() -> Array:
	return [
		[1.0, "idle", func(i: FeelInput, _s: float) -> void: i.stick = Vector3.ZERO],
		[3.0, "start", _fwd],
		[4.5, "stop", func(i: FeelInput, _s: float) -> void: i.stick = Vector3.ZERO],
		[6.5, "reverse", func(i: FeelInput, _s: float) -> void: i.stick = Vector3(0, 0, 1)],
		[8.0, "stop2", func(i: FeelInput, _s: float) -> void: i.stick = Vector3.ZERO],
		[12.0, "boost", func(i: FeelInput, _s: float) -> void:
			i.stick = Vector3(0, 0, -1)
			i.boost = true],
		[14.0, "boost_stop", func(i: FeelInput, _s: float) -> void:
			i.stick = Vector3.ZERO
			i.boost = false],
		[20.0, "walk_long", _fwd],
	]


func _physics_process(delta: float) -> void:
	if _steps.is_empty() or _done:
		return
	_t += delta
	var start: float = 0.0
	var cur: Array = []
	for s: Array in _steps:
		if _t < float(s[0]):
			cur = s
			break
		start = float(s[0])
	if cur.is_empty():
		_flush()
		_done = true
		print("[feel] %s: %s, %d bales carried at the end" % [mode, "FAIL" if _fail else "PASS", lumi.carried.size()])
		if DevHooks.has("feel-quit"):
			get_tree().quit(1 if _fail else 0)
		return
	if str(cur[1]) != _phase:
		_flush()
		_phase = str(cur[1])
		_acc = {}
	(cur[2] as Callable).call(inp, _t - start)
	if DevHooks.has("feel-shots") and _t >= _shot_next:  # frame sequences (rendered runs)
		_shot_next = _t + DevHooks.get_f("feel-shots", 0.5)
		DevHooks.save_viewport("screenshots/v6feel/%s_%02d_%s.png" % [mode, _shot_n, _phase])
		_shot_n += 1
	match mode:
		"carry", "bale":
			_carry_sample()
		"move":
			_move_sample(delta, _t - start)


func _flush() -> void:
	if _phase == "" or _acc.is_empty():
		return
	match mode:
		"carry", "bale":
			var solid: float = float(_acc.get("solid", 9.0))
			var thin: float = float(_acc.get("thin", 9.0))
			var bad: bool = solid < 0.0
			_fail = _fail or bad
			var ys: Array = []
			for c: JunkCube in lumi.carried:
				ys.append(snappedf(lumi.to_local(c.global_position).y, 0.01))
			print("[feel] carry   bale heights %s, hold point %.2f, sizes %s" % [str(ys), lumi.get_node("Stack").position.y, str(lumi.carried.map(func(c: JunkCube) -> float: return snappedf(c.size, 0.01)))])
			print("[feel] carry %-10s gap to body %+.3f m (%s)  to thin parts %+.3f m (%s)  bales %d%s" % [_phase, solid, str(_acc.get("solid_part", "-")), thin, str(_acc.get("thin_part", "-")), lumi.carried.size(), "  CLIP" if bad else ""])
		"move":
			print("[feel] move %-10s %s" % [_phase, JSON.stringify(_acc)])


# --- carry: how close the bales come to Lumi's own meshes -----------------------------------

func _mesh_verts(m: Mesh) -> PackedVector3Array:
	if _verts.has(m):
		return _verts[m]
	var out := PackedVector3Array()
	var seen: Dictionary = {}
	for v: Vector3 in m.get_faces():
		var k: Vector3i = Vector3i((v * 200.0).round())
		if not seen.has(k):
			seen[k] = true
			out.append(v)
	_verts[m] = out
	return out


## Signed gap (m) between every carried bale's drawn block and Lumi's meshes: below 0 = inside.
func _carry_sample() -> void:
	if lumi.carried.is_empty():
		return
	var holder_inv: Transform3D = lumi.global_transform.affine_inverse()
	for n: Node in lumi.model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.top_level:
			continue
		var ab: AABB = (holder_inv * mi.global_transform) * mi.mesh.get_aabb()
		if ab.position.y > 2.5 or ab.end.y < 0.5:
			continue
		var thin: bool = ab.size.x < 0.12 and ab.size.z < 0.12
		var vs: PackedVector3Array = _mesh_verts(mi.mesh)
		for c: JunkCube in lumi.carried:
			var vis: MeshInstance3D = c.get("_visual")
			var xf: Transform3D = vis.global_transform.affine_inverse() * mi.global_transform
			var sc: Vector3 = vis.global_basis.get_scale()
			var best: float = 9.0
			for v: Vector3 in vs:
				var p: Vector3 = xf * v
				# Unit block: distance outside the nearest face, in metres.
				var d: float = maxf(maxf((absf(p.x) - 0.52) * sc.x, (absf(p.y) - 0.52) * sc.y), (absf(p.z) - 0.52) * sc.z)
				if d < best:
					best = d
			var key: String = "thin" if thin else "solid"
			if best < float(_acc.get(key, 9.0)):
				_acc[key] = best
				_acc[key + "_part"] = str(mi.mesh.resource_name if mi.mesh.resource_name != "" else mi.get_parent().name)


# --- move: timings ----------------------------------------------------------------------------

func _move_sample(delta: float, s: float) -> void:
	var m: SphereMotor = lumi.sphere_motor
	var spd: float = m.hv.length()
	_acc["top"] = snappedf(maxf(float(_acc.get("top", 0.0)), spd), 0.01)
	_acc["end"] = snappedf(spd, 0.01)
	var walk: float = lumi.stat("move_speed")
	if not _acc.has("t90") and spd >= walk * 0.9:
		_acc["t90"] = snappedf(s, 0.01)
	if not _acc.has("t_stop") and spd <= 0.05 and s > delta * 2.0:
		_acc["t_stop"] = snappedf(s, 0.01)
	var alt: float = lumi.sphere.altitude(lumi.global_position)
	_acc["alt_min"] = snappedf(minf(float(_acc.get("alt_min", 9.0)), alt), 0.001)
	_acc["alt_max"] = snappedf(maxf(float(_acc.get("alt_max", -9.0)), alt), 0.001)
	_acc["vv_max"] = snappedf(maxf(float(_acc.get("vv_max", 0.0)), absf(m.vv)), 0.01)


# --- tour: every core action in a row, for frame sequences ---------------------------------------

func _tour_steps() -> Array:
	return [
		[1.0, "idle", func(i: FeelInput, _s: float) -> void: i.stick = Vector3.ZERO],
		[2.5, "walk", _fwd],
		[9.0, "scoop", func(i: FeelInput, s: float) -> void:
			i.stick = Vector3(sin(s * 0.8) * 0.5, 0, -0.5)
			i.scoop = true],
		[11.5, "press", func(i: FeelInput, s: float) -> void:
			i.stick = Vector3.ZERO
			i.scoop = false
			i.cube = s < 0.02],
		[14.0, "pick_up", func(i: FeelInput, _s: float) -> void: _to_bale(i)],
		[16.0, "carry", func(i: FeelInput, s: float) -> void:
			i.world_space = false
			i.stick = Vector3(sin(s * 2.0), 0, -cos(s * 2.0))],
		[19.0, "boost", func(i: FeelInput, _s: float) -> void:
			i.stick = Vector3(0, 0, -1)
			i.boost = true],
		[20.0, "stop", func(i: FeelInput, _s: float) -> void:
			i.stick = Vector3.ZERO
			i.boost = false],
	]


## Walks to the nearest loose bale (world space) and picks it up once it is in reach.
func _to_bale(i: FeelInput) -> void:
	i.world_space = true
	i.stick = Vector3.ZERO
	if not lumi.carried.is_empty():
		return
	var c: Node3D = null
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		if not (n as JunkCube).carried and (c == null or (n as Node3D).global_position.distance_to(lumi.global_position) < c.global_position.distance_to(lumi.global_position)):
			c = n as Node3D
	if c == null:
		return
	var to: Vector3 = c.global_position - lumi.global_position
	to -= lumi.up() * to.dot(lumi.up())
	if lumi.nearest_loose_cube() != null:
		i.interact = true
	else:
		i.stick = to.normalized() * 0.6


func _bale_steps() -> Array:
	return [
		[0.6, "idle", func(i: FeelInput, _s: float) -> void: i.stick = Vector3.ZERO],
		[2.8, "press", func(i: FeelInput, s: float) -> void: i.cube = s < 0.02],
		[3.6, "turn_back", func(i: FeelInput, _s: float) -> void: i.stick = Vector3(0, 0, 1)],
		[4.6, "pick_up", func(i: FeelInput, _s: float) -> void:
			i.stick = Vector3(0.4, 0, 0.6)
			i.interact = lumi.carried.is_empty() and lumi.nearest_loose_cube() != null],
		[6.6, "carry", func(i: FeelInput, s: float) -> void: i.stick = Vector3(sin(s * 2.0), 0, -cos(s * 2.0))],
		[8.6, "boost", func(i: FeelInput, _s: float) -> void:
			i.stick = Vector3(0, 0, -1)
			i.boost = true],
		[9.4, "stop", func(i: FeelInput, _s: float) -> void:
			i.stick = Vector3.ZERO
			i.boost = false],
		[10.4, "put_down", func(i: FeelInput, s: float) -> void: i.drop = s < 0.02],
	]


# --- placing Lumi (start-site metres, as --orbit-spawn) -------------------------------------------

func _dir_at(x: float, z: float) -> Vector3:
	var g: OrbitPlanet = so.globe
	return g.terrain.local_to_dir(g.start_cell(), x, z)


func _pos_at(x: float, z: float) -> Vector3:
	return so.globe.terrain.ground(_dir_at(x, z))


func _site_xz(p: Vector3) -> Vector2:
	# Inverse of _pos_at by two probes (the cell frame is flat enough near the start).
	var o: Vector3 = _pos_at(0, 0)
	var ex: Vector3 = (_pos_at(1, 0) - o)
	var ez: Vector3 = (_pos_at(0, 1) - o)
	var d: Vector3 = p - o
	return Vector2(d.dot(ex) / ex.length_squared(), d.dot(ez) / ez.length_squared())


func _put(x: float, z: float, toward: Vector2) -> void:
	var from: Vector3 = _pos_at(x, z)
	var to: Vector3 = _pos_at(toward.x, toward.y)
	lumi.place_on_sphere(from, to - from)
	lumi.velocity = Vector3.ZERO
	if so.cam:
		so.cam.reset_frame(to - from)


## Every solid thing on the start site near (x, z): what Lumi and the camera can meet.
func _map() -> void:
	var c: PackedStringArray = DevHooks.get_s("feel-at", "0,0,30").split(",")
	var at := Vector2(float(c[0]), float(c[1]))
	var r: float = float(c[2]) if c.size() > 2 else 30.0
	var n: int = 0
	for node: Node in so.w.find_children("*", "CollisionShape3D", true, false):
		var cs := node as CollisionShape3D
		var body: CollisionObject3D = cs.get_parent() as CollisionObject3D
		if body == null or cs.shape == null or cs.disabled or body == lumi:
			continue
		var xz: Vector2 = _site_xz(cs.global_position)
		if xz.distance_to(at) > r:
			continue
		var sz: String = ""
		if cs.shape is BoxShape3D:
			sz = "box %s" % str(((cs.shape as BoxShape3D).size * cs.global_basis.get_scale()).snappedf(0.1))
		elif cs.shape is CylinderShape3D:
			sz = "cyl r%.2f h%.1f" % [(cs.shape as CylinderShape3D).radius, (cs.shape as CylinderShape3D).height]
		else:
			sz = cs.shape.get_class()
		print("[feel] map (%6.1f,%6.1f) alt %.1f layer %d %s  %s/%s" % [xz.x, xz.y, so.globe.surface.altitude(cs.global_position), body.collision_layer, sz, body.get_parent().name, body.name])
		n += 1
	print("[feel] map: %d shapes within %.0f m of (%.0f, %.0f)" % [n, r, at.x, at.y])
	if DevHooks.has("feel-quit"):
		get_tree().quit(0)


# --- snag: push at a spot from every side, dead on and glancing --------------------------------

func _snag() -> void:
	inp.world_space = true
	var spots: Array = []
	for part: String in DevHooks.get_s("feel-at", "11,12;-7.7,9.3").split(";"):
		var c: PackedStringArray = part.split(",")
		spots.append(Vector2(float(c[0]), float(c[1])))
	var worst: float = 99.0
	for spot: Vector2 in spots:
		var stuck: PackedStringArray = []
		var total: int = 0
		var slid: int = 0
		for h: int in 8:
			var d := Vector2(cos(h * TAU / 8.0), sin(h * TAU / 8.0))
			var side := Vector2(-d.y, d.x)
			for off: float in [-1.5, -0.9, -0.45, 0.45, 0.9, 1.5]:
				var a: Vector2 = spot - d * 5.0 + side * off
				_put(a.x, a.y, a + d)
				await get_tree().physics_frame
				var p0: Vector3 = lumi.global_position
				var w: Vector3 = (_pos_at(a.x + d.x * 20.0, a.y + d.y * 20.0) - p0).normalized()
				inp.stick = w
				var still: float = 0.0
				var t: float = 0.0
				while t < 2.6:
					await get_tree().physics_frame
					t += get_physics_process_delta_time()
					if lumi.sphere_motor.hv.length() < 0.4 and t > 0.4:
						still += get_physics_process_delta_time()
					if DevHooks.get_s("feel-debug", "") == "%d,%.1f" % [h * 45, off] and t < 1.6:
						var dm: SphereMotor = lumi.sphere_motor
						var hs: PackedStringArray = []
						for c: KinematicCollision3D in dm.hits:
							hs.append("%s n%s at%s" % [_walk_name(c.get_collider()), str(_site_xz(lumi.global_position + c.get_normal()) - _site_xz(lumi.global_position)), str(_site_xz(c.get_position()))])
						print("[feel] dbg t%.2f pos%s hv %.2f climb %.2f alt %.2f g %s | %s" % [t, str(_site_xz(lumi.global_position)), dm.hv.length(), dm.get("_climb"), dm.altitude, str(dm.grounded), " ; ".join(hs)])
				inp.stick = Vector3.ZERO
				var gone: float = (lumi.global_position - p0).dot(w)
				total += 1
				# Free ground: about 11.4 m. A glancing hit should slide past the spot (5 m in).
				if still > 0.5 and gone < 7.0:
					stuck.append("h%d off%+.1f: %.1f m, stopped %.1f s" % [h * 45, off, gone, still])
				else:
					slid += 1
				worst = minf(worst, gone)
		print("[feel] snag (%.1f, %.1f): %d of %d glancing pushes got past%s" % [spot.x, spot.y, slid, total, "" if stuck.is_empty() else "; stopped: " + " | ".join(stuck)])
	print("[feel] snag: done, shortest push %.1f m" % worst)
	if DevHooks.has("feel-quit"):
		get_tree().quit(0)


# --- cam: the follow camera along a walk ---------------------------------------------------------

func _cam_walk() -> void:
	inp.world_space = true
	var pts: Array = []
	for part: String in DevHooks.get_s("feel-walk", "0,6;0,-30").split(";"):
		var c: PackedStringArray = part.split(",")
		pts.append(Vector2(float(c[0]), float(c[1])))
	var cam: SphereCam = so.cam
	_put(pts[0].x, pts[0].y, pts[1])
	if DevHooks.has("feel-baler"):  # [g9] a scoop pass that goes on: the chest is pressed when full
		GameState.upgrades["baler"] = 1
	if DevHooks.has("feel-old-scoop"):  # [g9] the pace before the work / crawl speeds, for a before picture
		lumi.scoop_work = lumi.scoop_walk
		lumi.scoop_crawl = lumi.scoop_walk
	await get_tree().physics_frame
	for k: int in range(1, pts.size()):
		var goal: Vector3 = _pos_at(pts[k].x, pts[k].y)
		var arm_min: float = 99.0
		var jumps: int = 0
		var big: float = 0.0
		var close_t: float = 0.0
		var t: float = 0.0
		var last_arm: float = float(cam.get("_arm"))
		var last_pos: Vector3 = cam.camera.global_position
		var cam_jump: float = 0.0
		while lumi.global_position.distance_to(goal) > 1.2 and t < DevHooks.get_f("feel-leg-s", 40.0):
			await get_tree().process_frame
			var dt: float = get_process_delta_time()
			t += dt
			var to: Vector3 = goal - lumi.global_position
			inp.stick = (to - lumi.up() * to.dot(lumi.up())).normalized()
			inp.boost = DevHooks.has("feel-boost")
			inp.scoop = DevHooks.has("feel-scoop")  # [g9] a pass with the scoop held: the path it leaves
			if inp.scoop and Pace.baler_unlocked() and not lumi.compartment.can_accept(lumi.capacity()) and float(lumi.get("_cubing")) <= 0.0:
				inp.cube = true
			# A player keeps the camera roughly behind the walk.
			var head: Vector3 = SphereMath.tangent_dir(inp.stick, cam.frame.y, -cam.frame.z)
			cam.add_yaw(clampf((-cam.frame.z).signed_angle_to(head, cam.frame.y), -1.0, 1.0) * minf(1.0, 2.5 * dt))
			var arm: float = float(cam.get("_arm"))
			arm_min = minf(arm_min, arm)
			if absf(arm - last_arm) > 0.6:
				jumps += 1
				big = maxf(big, absf(arm - last_arm))
			# The camera's own move this frame, less what Lumi moved: a pop the player sees.
			var cm: float = cam.camera.global_position.distance_to(last_pos) - lumi.sphere_motor.hv.length() * dt
			cam_jump = maxf(cam_jump, cm)
			if arm < 1.6:
				close_t += dt
			last_arm = arm
			last_pos = cam.camera.global_position
			_burst_frame("leg%d" % k)
		var at: Vector2 = _site_xz(lumi.global_position)
		print("[feel] cam leg %d to (%.0f, %.0f): %.1f s, reached (%.1f, %.1f), arm min %.1f m, %d jumps over 0.6 m (largest %.1f), camera pop %.2f m, closer than 1.6 m for %.1f s" % [k, pts[k].x, pts[k].y, t, at.x, at.y, arm_min, jumps, big, cam_jump, close_t])
	inp.stick = Vector3.ZERO
	inp.scoop = false
	if DevHooks.has("feel-out"):  # a look all the way round where the walk ended
		var turned: float = 0.0
		while turned < TAU:
			await get_tree().process_frame
			cam.add_yaw(1.4 * get_process_delta_time())
			turned += 1.4 * get_process_delta_time()
			_burst_frame("look")
	print("[feel] cam: done")
	if DevHooks.has("feel-quit"):
		get_tree().quit(0)


## Lumi beside a wall with the camera on the wall's side: how far the arm pulls in. --feel-at=x,z;tx,tz
## (he stands at x,z facing tx,tz; the camera is behind him).
func _cam_wall() -> void:
	var c: PackedStringArray = DevHooks.get_s("feel-at", "59.5,5;40,5").split(";")
	var a: PackedStringArray = c[0].split(",")
	var b: PackedStringArray = c[1].split(",")
	_put(float(a[0]), float(a[1]), Vector2(float(b[0]), float(b[1])))
	for k: int in 30:
		await get_tree().process_frame
	var cam: SphereCam = so.cam
	var at: Vector2 = _site_xz(lumi.global_position)
	var cp: Vector2 = _site_xz(cam.camera.global_position)
	if DevHooks.has("feel-shots"):
		DevHooks.save_viewport("screenshots/v6feel/camwall_0.png")
	print("[feel] camwall: Lumi at (%.1f, %.1f), camera at (%.1f, %.1f), arm %.2f of %.2f, altitude %.2f" % [at.x, at.y, cp.x, cp.y, float(cam.get("_arm")), cam.distance, lumi.sphere.altitude(cam.camera.global_position)])
	inp.world_space = true
	inp.stick = -(_pos_at(float(b[0]), float(b[1])) - lumi.global_position).normalized()
	for k: int in 240:
		await get_tree().physics_frame
	at = _site_xz(lumi.global_position)
	cp = _site_xz(cam.camera.global_position)
	print("[feel] camwall: pushed away from the look point for 2 s, now at (%.1f, %.1f), camera at (%.1f, %.1f), arm %.2f, tilt %.2f, pitch %.2f, altitude %.2f, Lumi hidden %s" % [at.x, at.y, cp.x, cp.y, float(cam.get("_arm")), float(cam.get("_tilt")), cam.pitch, lumi.sphere.altitude(cam.camera.global_position), str(cam.get("_hid") != null)])
	if DevHooks.has("feel-shots"):
		DevHooks.save_viewport("screenshots/v6feel/camwall_1_pushed.png")
	if DevHooks.has("feel-bump-at"):  # then a glancing push past a prop: --feel-bump-at=x,z;dx,dz;off
		var bp: PackedStringArray = DevHooks.get_s("feel-bump-at", "84.8,23.9;1,0;0.3").split(";")
		var pa: PackedStringArray = bp[0].split(",")
		var pd: PackedStringArray = bp[1].split(",")
		var spot := Vector2(float(pa[0]), float(pa[1]))
		var dd := Vector2(float(pd[0]), float(pd[1])).normalized()
		var side := Vector2(-dd.y, dd.x) * (float(bp[2]) if bp.size() > 2 else 0.3)
		var a0: Vector2 = spot - dd * 4.0 + side
		_put(a0.x, a0.y, a0 + dd)
		for k: int in 20:
			await get_tree().process_frame
		inp.stick = (_pos_at(a0.x + dd.x * 12.0, a0.y + dd.y * 12.0) - lumi.global_position).normalized()
		for k: int in 6:
			for j: int in 30:
				await get_tree().physics_frame
			if DevHooks.has("feel-shots"):
				DevHooks.save_viewport("screenshots/v6feel/bump_%d.png" % k)
		inp.stick = Vector3.ZERO
		var bt: Vector2 = _site_xz(lumi.global_position)
		print("[feel] bump: from (%.1f, %.1f) to (%.1f, %.1f), %.1f m along" % [a0.x, a0.y, bt.x, bt.y, (bt - a0).dot(dd)])
	if DevHooks.has("feel-quit"):
		get_tree().quit(0)


# --- walk: real walks through every hub town, catches and hops ---------------------------------

var _walk_q: PhysicsShapeQueryParameters3D
var _walk_cyl: CylinderShape3D


## Whether Lumi's body, widened by `pad` m, is clear of the town's solid things at site-local (x, z).
func _walk_free(root: Node3D, xf: Transform3D, x: float, z: float, pad: float, skip: Object = null, lift: float = 0.25) -> bool:
	var up: Vector3 = (xf * Vector3(x, 0, z)).normalized()
	var g: Vector3 = so.globe.terrain.ground(up)
	_walk_cyl.radius = Patch.BODY_R + pad
	_walk_q.transform = Transform3D(SphereGrid.frame(up), g + up * (lift + 0.475))
	for hit: Dictionary in lumi.get_world_3d().direct_space_state.intersect_shape(_walk_q, 8):
		var co: Object = hit.get("collider")
		if co == lumi or co is RigidBody3D:
			continue
		if skip != null and co is CollisionObject3D:  # skip one shape (a body holds a whole town's furniture)
			var cob := co as CollisionObject3D
			if cob.shape_owner_get_owner(cob.shape_find_owner(int(hit.get("shape", -1)))) == skip:
				continue
		if co is CollisionObject3D and (root.is_ancestor_of(co as Node) or ((co as CollisionObject3D).collision_layer & (PhysLayers.MOUND | PhysLayers.PROP)) != 0):
			return false
	return true


func _walk_line(root: Node3D, xf: Transform3D, a: Vector2, b: Vector2, pad: float, water: Callable, lift: float = 0.25) -> bool:
	var n: int = maxi(2, int(a.distance_to(b) / 0.4))
	for k: int in n + 1:
		var c: Vector2 = a.lerp(b, float(k) / n)
		if water.is_valid() and (water.call(c.x, c.y) or water.call(c.x + 1.5, c.y) or water.call(c.x - 1.5, c.y) or water.call(c.x, c.y + 1.5) or water.call(c.x, c.y - 1.5)):
			return false  # lakes stop him on purpose (no Hover Jets)
		if not _walk_free(root, xf, c.x, c.y, pad, null, lift):
			return false
	return true


func _walk_name(co: Object) -> String:
	if not co is Node:
		return "?"
	var nd: Node = co as Node
	var s: String = "%s/%s" % [nd.get_parent().name if nd.get_parent() else "", nd.name]
	if co is CollisionObject3D:
		s += " L%d" % (co as CollisionObject3D).collision_layer
	return s


## What else slows Lumi where he stands: water, the shore stop, a slope, a bale press.
func _walk_why() -> String:
	var out: PackedStringArray = []
	var f: Variant = so.w.get("field")
	if f:
		var hx: int = f.hex_at(lumi.global_position)
		if hx >= 0 and f.is_water(hx):
			out.append("in water")
	var m: SphereMotor = lumi.sphere_motor
	var slope: float = rad_to_deg(m.ground_normal.angle_to(lumi.up()))
	if slope > 8.0:
		out.append("slope %.0f deg" % slope)
	if float(lumi.get("_cubing")) > 0.0:
		out.append("pressing a bale")
	out.append("speed %.2f, alt %.2f, grounded %s" % [m.hv.length(), m.altitude, str(m.grounded)])
	return " [" + ", ".join(out) + "]"


func _snag_walk() -> void:
	inp.world_space = true
	_walk_cyl = CylinderShape3D.new()
	_walk_cyl.height = 0.95
	_walk_q = PhysicsShapeQueryParameters3D.new()
	_walk_q.shape = _walk_cyl
	_walk_q.collision_mask = PhysLayers.SOLID | PhysLayers.MOUND
	var sm: SiteManager = so.globe.site_manager
	var hubs: Array[int] = []
	if DevHooks.has("feel-hubs"):
		for h: String in DevHooks.get_s("feel-hubs", "0").split(","):
			hubs.append(int(h))
	else:
		for h: int in sm.sites.size():
			hubs.append(h)
	var legs: int = int(DevHooks.get_f("feel-legs", 40.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(DevHooks.get_f("feel-seed", 7.0))
	var walk: float = lumi.stat("move_speed")
	var catches: int = 0
	var hops: int = 0
	var swerves: int = 0
	var tree: SceneTree = get_tree()
	for hi: int in hubs:
		if hi < 0 or hi >= sm.sites.size():
			continue
		var xf: Transform3D = sm.sites[hi]["transform"]
		var r_town: float = (VerdanceSite.TOWN_R if hi == 0 else VerdanceSite.HUB_TOWN_R) - 6.0
		var pos0: Vector3 = so.globe.terrain.ground((xf * Vector3(0, 0, 6)).normalized())
		lumi.place_on_sphere(pos0, (so.globe.terrain.ground((xf * Vector3(0, 0, -6)).normalized()) - pos0))
		lumi.velocity = Vector3.ZERO
		var waited: float = 0.0
		while waited < 90.0 and (sm.prefab(hi) == null or not sm.prefab(hi).is_built):
			await tree.process_frame
			waited += get_process_delta_time()
		if sm.prefab(hi) == null or not sm.prefab(hi).is_built:
			print("[snag] hub %d: town never built" % hi)
			continue
		await tree.create_timer(2.0).timeout
		var root: Node3D = sm.roots[hi]
		var inv: Transform3D = xf.affine_inverse()
		var wet: Callable = sm.water_fn(hi)
		var n_leg: int = 0
		var n_try: int = 0
		var n_clear: int = 0
		var n_step: int = 0
		var hub_c: int = 0
		var hub_h: int = 0
		var hub_s: int = 0
		var lines: PackedStringArray = []
		while n_leg < legs and n_try < legs * 200:
			n_try += 1
			# Half the legs start in the town's core, where the street furniture is.
			var ra: float = r_town if n_try % 2 == 0 else minf(r_town, 55.0)
			var a := Vector2(rng.randf_range(-ra, ra), rng.randf_range(-ra, ra))
			var ang: float = rng.randf() * TAU
			var b: Vector2 = a + Vector2(cos(ang), sin(ang)) * rng.randf_range(10.0, 26.0)
			if a.length() > r_town or b.length() > r_town:
				continue
			var kind: String = ""
			if _walk_line(root, xf, a, b, 0.0, wet):
				kind = "clear" if _walk_line(root, xf, a, b, 0.15, Callable()) else "graze"
			elif n_step < legs / 3 and _walk_line(root, xf, a, b, 0.0, wet, Patch.BODY_R):
				# Only something lower than the hover-over height (0.45 m) is in the way: a kerb, a step.
				kind = "step"
			else:
				continue
			if kind == "clear" and n_clear >= (legs + 1) / 3:
				continue  # the rest of the legs brush something or step up
			n_step += 1 if kind == "step" else 0
			n_clear += 1 if kind == "clear" else 0
			n_leg += 1
			var pa: Vector3 = so.globe.terrain.ground((xf * Vector3(a.x, 0, a.y)).normalized())
			var pb: Vector3 = so.globe.terrain.ground((xf * Vector3(b.x, 0, b.y)).normalized())
			lumi.place_on_sphere(pa, pb - pa)
			lumi.velocity = Vector3.ZERO
			lumi.sphere_motor.hv = Vector3.ZERO
			if so.cam:
				so.cam.reset_frame(pb - pa)
			for k: int in 3:
				await tree.physics_frame
			var w: Vector3 = (pb - lumi.global_position)
			w = (w - lumi.up() * w.dot(lumi.up())).normalized()
			var t: float = 0.0
			var slow: float = 0.0
			var caught: bool = false
			var hopped: bool = false
			var swerved: bool = false
			var alts: Array[float] = []
			var last_dir := Vector3.ZERO
			var budget: float = a.distance_to(b) / walk * 2.0 + 1.0
			while t < budget:
				var to: Vector3 = pb - lumi.global_position
				to -= lumi.up() * to.dot(lumi.up())
				if to.length() < 0.8:
					break
				inp.stick = to.normalized()
				inp.boost = DevHooks.has("feel-boost")
				await tree.physics_frame
				var dt: float = get_physics_process_delta_time()
				t += dt
				var m: SphereMotor = lumi.sphere_motor
				var spd: float = m.hv.length()
				var lp: Vector3 = inv * lumi.global_position
				var here := "(%.1f, %.1f)" % [lp.x, lp.z]
				var what: PackedStringArray = []
				for c: KinematicCollision3D in m.hits:
					var nm: String = _walk_name(c.get_collider())
					if not what.has(nm):
						what.append(nm)
				if t > 0.4 and spd < walk * 0.5:
					slow += dt
					if slow >= 0.25 and not caught:
						caught = true
						lines.append("[snag] hub %d %s leg %d: CATCH at %s on %s%s" % [hi, kind, n_leg, here, ", ".join(what) if not what.is_empty() else "nothing touched", _walk_why()])
				else:
					slow = 0.0
				var alt: float = lumi.sphere.altitude(lumi.global_position)
				alts.append(alt)
				if alts.size() >= 3 and m.grounded and not hopped:
					var acc: float = alts[-1] - 2.0 * alts[-2] + alts[-3]
					if absf(acc) > 0.03:
						hopped = true
						lines.append("[snag] hub %d %s leg %d: HOP at %s (ride height kick %.3f m, alt %.2f)%s" % [hi, kind, n_leg, here, acc, alt, "" if what.is_empty() else " touching " + ", ".join(what)])
				if spd > 1.0:
					var d: Vector3 = m.hv / spd
					if last_dir != Vector3.ZERO and not swerved and rad_to_deg(last_dir.angle_to(d)) > 20.0:
						swerved = true
						lines.append("[snag] hub %d %s leg %d: SWERVE at %s (%.0f deg in a tick)%s" % [hi, kind, n_leg, here, rad_to_deg(last_dir.angle_to(d)), "" if what.is_empty() else " on " + ", ".join(what)])
					last_dir = d
			inp.stick = Vector3.ZERO
			var lp2: Vector3 = inv * lumi.global_position
			if not caught and Vector2(lp2.x, lp2.z).distance_to(b) > 1.5:
				caught = true
				lines.append("[snag] hub %d %s leg %d: SHORT, stopped at (%.1f, %.1f), %.1f m from the end" % [hi, kind, n_leg, lp2.x, lp2.z, Vector2(lp2.x, lp2.z).distance_to(b)])
			hub_c += 1 if caught else 0
			hub_h += 1 if hopped else 0
			hub_s += 1 if swerved else 0
		var gl: Array = await _walk_glance(hi, root, xf, wet, r_town, rng)
		lines.append_array(gl[0])
		for l: String in lines:
			print(l)
		print("[snag] hub %d: %d small things passed close by, %d of %d glancing pushes got past" % [hi, int(gl[1]), int(gl[2]), int(gl[3])])
		catches += int(gl[3]) - int(gl[2])
		print("[snag] hub %d: %d legs (%d clear, %d graze, %d step), %d catches, %d hops, %d swerves" % [hi, n_leg, n_clear, n_leg - n_clear - n_step, n_step, hub_c, hub_h, hub_s])
		catches += hub_c
		hops += hub_h
		swerves += hub_s
	inp.boost = false
	print("[snag] walk: %d catches, %d hops, %d swerves over %d hubs: %s" % [catches, hops, swerves, hubs.size(), "PASS" if catches == 0 else "FAIL"])
	if DevHooks.has("feel-quit"):
		get_tree().quit(1 if catches > 0 else 0)


## Small solid things in a town (posts, bins, benches, lamps, planters, hydrants): Lumi is pushed past
## each one on a fixed stick, his centre line just missing it on either side, so only his round body
## meets its edge. He should slide round and get on (as `--feel=snag`). Returns
## [lines, things, pushes that got past, pushes].
func _walk_glance(hi: int, root: Node3D, xf: Transform3D, wet: Callable, r_town: float, rng: RandomNumberGenerator) -> Array:
	var tree: SceneTree = get_tree()
	var inv: Transform3D = xf.affine_inverse()
	var want: int = int(DevHooks.get_f("feel-props", 16.0))
	var cands: Array = []  # [shape node, body, half extents (x, z) local, local centre]
	for node: Node in root.find_children("*", "CollisionShape3D", true, false):
		var cs := node as CollisionShape3D
		var body := cs.get_parent() as CollisionObject3D
		if body == null or cs.disabled or cs.shape == null or body is RigidBody3D:
			continue
		if (body.collision_layer & (PhysLayers.PROP | PhysLayers.WORLD)) == 0 or (body.collision_layer & PhysLayers.MOUND) != 0:
			continue
		var he := Vector2.ZERO
		var sc: Vector3 = cs.global_basis.get_scale()
		if cs.shape is BoxShape3D:
			var bs: Vector3 = (cs.shape as BoxShape3D).size * sc * 0.5
			if bs.y < 0.5:
				continue  # a kerb or a slab: the walk legs cover those
			he = Vector2(bs.x, bs.z)
		elif cs.shape is CylinderShape3D:
			var rr: float = (cs.shape as CylinderShape3D).radius * sc.x
			he = Vector2(rr, rr)
		elif cs.shape is CapsuleShape3D:
			var rc: float = (cs.shape as CapsuleShape3D).radius * sc.x
			he = Vector2(rc, rc)
		elif cs.shape is SphereShape3D:
			var rs: float = (cs.shape as SphereShape3D).radius * sc.x
			he = Vector2(rs, rs)
		else:
			continue
		if he.x > 1.4 or he.y > 1.4 or he.x < 0.03:
			continue
		var lc: Vector3 = inv * cs.global_position
		if Vector2(lc.x, lc.z).length() > r_town - 8.0:
			continue
		cands.append([cs, body, he, Vector2(lc.x, lc.z)])
	var lines: PackedStringArray = []
	var things: int = 0
	var ok: int = 0
	var total: int = 0
	var tries: int = 0
	while things < want and not cands.is_empty() and tries < want * 10:
		tries += 1
		var c: Array = cands.pop_at(rng.randi() % cands.size())
		var cs: CollisionShape3D = c[0]
		if not is_instance_valid(cs):
			continue
		var at: Vector2 = c[3]
		var he: Vector2 = c[2]
		# Its own axes in site space, to know how wide it is across each push.
		var ax3: Vector3 = inv.basis * cs.global_basis.x.normalized()
		var ax := Vector2(ax3.x, ax3.z).normalized()
		var az := Vector2(-ax.y, ax.x)
		var did: bool = false
		for h: int in 2:
			var ang: float = rng.randf() * TAU
			var d := Vector2(cos(ang), sin(ang))
			var side := Vector2(-d.y, d.x)
			var ext: float = absf(side.dot(ax)) * he.x + absf(side.dot(az)) * he.y
			for sgn: float in [-1.0, 1.0]:
				var off: float = sgn * (ext + 0.15)
				var a: Vector2 = at - d * 5.0 + side * off
				var e: Vector2 = at + d * 6.0 + side * off
				# Only where nothing else is in the way: the start, the end and the line past it.
				if not _walk_line(root, xf, a, a + d * 2.5, 0.05, wet) or not _walk_line(root, xf, e - d * 3.0, e, 0.05, wet):
					continue
				var mid_ok: bool = true
				for k: int in 9:
					var m: Vector2 = a.lerp(e, float(k) / 8.0)
					if not _walk_free(root, xf, m.x, m.y, 0.0, cs):
						mid_ok = false
						break
				if not mid_ok:
					continue
				did = true
				var pa: Vector3 = so.globe.terrain.ground((xf * Vector3(a.x, 0, a.y)).normalized())
				var pe: Vector3 = so.globe.terrain.ground((xf * Vector3(e.x, 0, e.y)).normalized())
				lumi.place_on_sphere(pa, pe - pa)
				lumi.velocity = Vector3.ZERO
				lumi.sphere_motor.hv = Vector3.ZERO
				for k: int in 3:
					await tree.physics_frame
				var p0: Vector3 = lumi.global_position
				var w: Vector3 = pe - p0
				w = (w - lumi.up() * w.dot(lumi.up())).normalized()
				inp.stick = w
				var t: float = 0.0
				var touched: bool = false
				var last_hit: String = ""
				var still: float = 0.0
				while t < 2.6:
					await tree.physics_frame
					t += get_physics_process_delta_time()
					if t > 0.4 and lumi.sphere_motor.hv.length() < 0.4:
						still += get_physics_process_delta_time()
					for col: KinematicCollision3D in lumi.sphere_motor.hits:
						if col.get_collider() == c[1]:
							touched = true
						last_hit = _walk_name(col.get_collider())
				inp.stick = Vector3.ZERO
				var gone: float = (lumi.global_position - p0).dot(w)
				total += 1
				# Free ground is about 11 m; rounding the thing costs a little. Stopped = held up 0.4 s.
				if gone >= 6.5 and still < 0.4:
					ok += 1
				else:
					var lp: Vector3 = inv * lumi.global_position
					lines.append("[snag] hub %d glance: STUCK by %s (%s %.2fx%.2f m at (%.1f, %.1f)), pushed %+.2f m off its middle, got %.1f m (held up %.1f s), at (%.1f, %.1f)%s%s%s" % [
						hi, _walk_name(c[1]), cs.shape.get_class().replace("Shape3D", ""), he.x * 2.0, he.y * 2.0, at.x, at.y, off, gone, still, lp.x, lp.z,
						"" if touched else " (never touched it)", "" if last_hit == "" else ", last hit " + last_hit, _walk_why()])
		if did:
			things += 1
	return [lines, things, ok, total]


## Every prop collider body (group prop_body): where its shapes are against the planet's surface.
## A body whose shapes sit far under the ground is a ghost: Lumi walks through those props.
func _props_audit() -> void:
	var bad: int = 0
	var n: int = 0
	for b: Node in get_tree().get_nodes_in_group("prop_body"):
		var sb := b as StaticBody3D
		if sb == null or not sb.is_inside_tree():
			continue
		var cnt: int = 0
		var worst: float = 0.0
		for cs: Node in sb.get_children():
			if cs is CollisionShape3D:
				cnt += 1
				var a: float = so.globe.surface.altitude((cs as Node3D).global_position)
				if absf(a) > absf(worst):
					worst = a
		if cnt == 0:
			continue
		n += 1
		var ghost: bool = absf(worst) > 30.0
		bad += 1 if ghost else 0
		if ghost or DevHooks.has("feel-all"):
			print("[feel] props %s: %d shapes, worst altitude %.1f m, top_level %s, parent alt %.1f%s" % [str(sb.get_path()).right(90), cnt, worst, str(sb.top_level),
				so.globe.surface.altitude((sb.get_parent() as Node3D).global_position) if sb.get_parent() is Node3D else 0.0, "  GHOST" if ghost else ""])
	print("[feel] props: %d bodies, %d ghosts" % [n, bad])
	if DevHooks.has("feel-quit"):
		get_tree().quit(1 if bad > 0 else 0)


# --- numbers: the handling in figures ([g9]) -------------------------------------------------------

func _tick() -> float:
	await get_tree().physics_frame
	return get_physics_process_delta_time()


## [lumicam] One drawn frame (the camera moves once a frame; physics ticks twice a frame at 60 fps).
func _ptick() -> float:
	await get_tree().process_frame
	return get_process_delta_time()


## Puts Lumi at the start of the test straight, at rest; returns the unit direction along it.
func _num_reset(a: Vector2, b: Vector2) -> Vector3:
	inp.stick = Vector3.ZERO
	inp.boost = false
	inp.scoop = false
	inp.jump_hold = false
	_put(a.x, a.y, b)
	lumi.sphere_motor.hv = Vector3.ZERO
	for k: int in 30:
		await get_tree().physics_frame
	var d: Vector3 = _pos_at(b.x, b.y) - lumi.global_position
	return SphereMath.tangent(d, lumi.up()).normalized()


func _cam_lag() -> float:
	var cam: SphereCam = so.cam
	if cam == null:
		return 0.0
	var u: Vector3 = lumi.up()
	return SphereMath.tangent(lumi.global_position + u * 1.1 - (cam.get("_focus") as Vector3), u).length()


## [lumicam] How far the point the view looks at is ahead of Lumi along `d` (negative: it trails him).
## The camera's `lead` (none before 8 Dec) is added to its focus.
func _cam_ahead(d: Vector3) -> float:
	var cam: SphereCam = so.cam
	if cam == null:
		return 0.0
	var u: Vector3 = lumi.up()
	var ld: Variant = cam.get("lead")
	var look: Vector3 = (cam.get("_focus") as Vector3) + (ld as Vector3 if ld is Vector3 else Vector3.ZERO)
	return SphereMath.tangent(look - lumi.global_position - u * 1.1, u).dot(d)


func _numbers() -> void:
	inp.world_space = true
	var m: SphereMotor = lumi.sphere_motor
	var cam: SphereCam = so.cam
	var walk: float = lumi.stat("move_speed")
	var pts: PackedStringArray = DevHooks.get_s("feel-walk", "0,6;0,-30").split(";")
	var a := Vector2(float(pts[0].split(",")[0]), float(pts[0].split(",")[1]))
	var b := Vector2(float(pts[1].split(",")[0]), float(pts[1].split(",")[1]))
	print("[num] walk speed %.2f m/s, scoop reach %.2f m, width %.2f m, rate %.2f /s, chest %.1f" % [walk, lumi.stat("scoop_reach"), lumi.stat("scoop_width"), lumi.stat("scoop_rate"), lumi.capacity()])
	# Start, then stop.
	var d: Vector3 = await _num_reset(a, b)
	var p0: Vector3 = lumi.global_position
	var t: float = 0.0
	var t50: float = -1.0
	var t90: float = -1.0
	var d90: float = 0.0
	var d25: float = 0.0
	var lag: float = 0.0
	inp.stick = d
	while t < 1.6:
		t += await _tick()
		var spd: float = m.hv.length()
		if t50 < 0.0 and spd >= walk * 0.5:
			t50 = t
		if t90 < 0.0 and spd >= walk * 0.9:
			t90 = t
			d90 = (lumi.global_position - p0).dot(d)
		if t <= 0.25:
			d25 = (lumi.global_position - p0).dot(d)
		lag = maxf(lag, -_cam_ahead(d))  # [lumicam] signed: the view may lead him now
	print("[num] start: half speed in %.2f s, 90%% in %.2f s (%.2f m), %.2f m in the first 0.25 s, top %.2f m/s; camera lags %.2f m" % [t50, t90, d90, d25, m.hv.length(), lag])
	p0 = lumi.global_position
	inp.stick = Vector3.ZERO
	t = 0.0
	var t_stop: float = -1.0
	var d_stop: float = 0.0
	var t_half: float = -1.0
	var cam_settle: float = -1.0
	while t < 2.0:
		t += await _tick()
		if t_half < 0.0 and m.hv.length() <= walk * 0.5:
			t_half = t
		if t_stop < 0.0 and m.hv.length() <= 0.05:
			t_stop = t
			d_stop = (lumi.global_position - p0).dot(d)
		if cam_settle < 0.0 and t_stop >= 0.0 and _cam_lag() < 0.03:
			cam_settle = t
	print("[num] stop: half speed in %.2f s, still in %.2f s, %.2f m after letting go; the camera is still %.2f s after that" % [t_half, t_stop, d_stop, cam_settle - t_stop])
	# Reverse at full speed.
	d = await _num_reset(a, b)
	inp.stick = d
	t = 0.0
	while t < 1.2:
		t += await _tick()
	p0 = lumi.global_position
	inp.stick = -d
	t = 0.0
	var t_zero: float = -1.0
	var over: float = 0.0
	var t_back: float = -1.0
	while t < 1.6:
		t += await _tick()
		over = maxf(over, (lumi.global_position - p0).dot(d))
		if t_zero < 0.0 and m.hv.dot(d) <= 0.0:
			t_zero = t
		if t_back < 0.0 and m.hv.dot(d) <= -walk * 0.9:
			t_back = t
	print("[num] reverse: stops in %.2f s after %.2f m more, 90%% the other way in %.2f s" % [t_zero, over, t_back])
	# A 90 degree corner at full speed.
	d = await _num_reset(a, b)
	var side: Vector3 = d.cross(lumi.up()).normalized()
	inp.stick = d
	t = 0.0
	while t < 1.2:
		t += await _tick()
	p0 = lumi.global_position
	side = SphereMath.tangent(side, lumi.up()).normalized()
	inp.stick = side
	t = 0.0
	over = 0.0
	var t_vel: float = -1.0
	var t_face: float = -1.0
	var dip: float = walk
	while t < 1.5:
		t += await _tick()
		over = maxf(over, (lumi.global_position - p0).dot(d))
		dip = minf(dip, m.hv.length())
		if t_vel < 0.0 and m.hv.length() > 0.5 and m.hv.normalized().dot(side) > cos(deg_to_rad(10.0)):
			t_vel = t
		if t_face < 0.0 and lumi.forward().dot(side) > cos(deg_to_rad(10.0)):
			t_face = t
	print("[num] corner 90: runs on %.2f m, the path has turned in %.2f s, his body in %.2f s, speed dips to %.2f m/s" % [over, t_vel, t_face, dip])
	# About-face from rest.
	d = await _num_reset(a, b)
	inp.stick = -d
	t = 0.0
	t_face = -1.0
	t90 = -1.0
	var face_at: Array = []
	while t < 1.5:
		t += await _tick()
		if t_face < 0.0 and lumi.forward().dot(-d) > cos(deg_to_rad(15.0)):
			t_face = t
		if t90 < 0.0 and m.hv.length() >= walk * 0.9:
			t90 = t
		if face_at.size() < 4 and t >= 0.1 * (face_at.size() + 1):
			face_at.append(int(round(rad_to_deg(lumi.forward().angle_to(d)))))
	print("[num] about-face from rest: facing the new way in %.2f s (turned %s degrees after 0.1, 0.2, 0.3, 0.4 s), 90%% speed in %.2f s" % [t_face, str(face_at), t90])
	# Taps: how small a step can be.
	for hold: float in [0.05, 0.1, 0.2]:
		d = await _num_reset(a, b)
		p0 = lumi.global_position
		inp.stick = d
		t = 0.0
		while t < 1.2:
			t += await _tick()
			if t >= hold:
				inp.stick = Vector3.ZERO
		print("[num] tap %.2f s: moves %.2f m" % [hold, (lumi.global_position - p0).dot(d)])
	# Half stick (a controller, eased in).
	for amt: float in [0.3, 0.6]:
		d = await _num_reset(a, b)
		inp.stick = d * amt
		t = 0.0
		while t < 1.2:
			t += await _tick()
		print("[num] stick at %.1f: %.2f m/s" % [amt, m.hv.length()])
	# The hop: held, tapped, at a walk.
	for kind: String in ["held", "tapped", "at a walk"]:
		d = await _num_reset(a, b)
		if kind == "at a walk":
			inp.stick = d
			t = 0.0
			while t < 1.0:
				t += await _tick()
		p0 = lumi.global_position
		inp.jump = true
		inp.jump_hold = kind != "tapped"
		t = 0.0
		var cam_rise: float = 0.0
		var cam0: float = lumi.sphere.altitude(cam.camera.global_position) if cam else 0.0
		var t_air: float = 0.0
		while t < 1.0:
			var dt: float = await _tick()
			t += dt
			if kind == "tapped" and t > 0.05:
				inp.jump_hold = false
			if not m.grounded:
				t_air += dt
			if cam:
				cam_rise = maxf(cam_rise, lumi.sphere.altitude(cam.camera.global_position) - cam0)
		inp.jump_hold = false
		print("[num] hop %s: %.2f m high, %.2f s in the air%s; the camera rises %.2f m" % [kind, m.hop_peak, t_air, ", %.2f m along" % SphereMath.tangent(lumi.global_position - p0, lumi.up()).length() if kind == "at a walk" else "", cam_rise])
	# Boost.
	d = await _num_reset(a, b)
	p0 = lumi.global_position
	inp.stick = d
	inp.boost = true
	t = 0.0
	t90 = -1.0
	lag = 0.0
	var top: float = 0.0
	var fov_max: float = 0.0
	var arm_max: float = 0.0
	while t < 1.8:
		t += await _tick()
		top = maxf(top, m.hv.length())
		if t90 < 0.0 and m.hv.length() >= walk * m.boost_mult * 0.9:
			t90 = t
		lag = maxf(lag, -_cam_ahead(d))
		if cam:
			fov_max = maxf(fov_max, cam.camera.fov)
			arm_max = maxf(arm_max, float(cam.get("_arm")))
	p0 = lumi.global_position
	inp.stick = Vector3.ZERO
	inp.boost = false
	t = 0.0
	t_stop = -1.0
	while t < 2.5:
		t += await _tick()
		if t_stop < 0.0 and m.hv.length() <= 0.05:
			t_stop = t
			d_stop = (lumi.global_position - p0).dot(d)
	print("[num] boost: top %.1f m/s (x%.1f), 90%% in %.2f s; stops in %.2f s over %.1f m; camera lags %.2f m, arm %.1f m, lens %.0f degrees" % [top, top / walk, t90, t_stop, d_stop, lag, arm_max, fov_max])
	# Scoop walk.
	d = await _num_reset(a, b)
	inp.stick = d
	inp.scoop = true
	t = 0.0
	while t < 1.2:
		t += await _tick()
	print("[num] scoop walk: %.2f m/s (%.0f%% of the walk)" % [m.hv.length(), m.hv.length() / walk * 100.0])
	inp.scoop = false
	inp.stick = Vector3.ZERO
	if cam:
		await _num_framing(a, b)
		await _num_follow(a, b)
		inp.world_space = true
	# The camera at rest.
	if cam:
		await _num_reset(a, b)
		var u: Vector3 = lumi.up()
		var cp: Vector3 = cam.camera.global_position
		var back: float = SphereMath.tangent(cp - lumi.global_position, u).length()
		var vp: Vector2 = cam.camera.get_viewport().get_visible_rect().size
		var sp: Vector2 = cam.camera.unproject_position(lumi.global_position + u * 0.6)
		var ahead: Vector3 = lumi.global_position + lumi.forward() * lumi.stat("scoop_reach")
		var sa: Vector2 = cam.camera.unproject_position(ahead)
		# How far ahead the ground is in view: the bottom-to-top share of the screen the next 10 m take.
		var s10: Vector2 = cam.camera.unproject_position(lumi.global_position + lumi.forward() * 10.0)
		print("[num] camera: arm %.2f m (set %.2f, %.1f to %.1f), pitch %.2f rad (%.0f degrees down), lens %.0f degrees, %.2f m above the ground, %.2f m behind; Lumi's middle at %.0f%% of the screen's height, the end of his reach at %.0f%%, 10 m ahead at %.0f%%" % [
			float(cam.get("_arm")), cam.distance, cam.min_distance, cam.max_distance, cam.pitch, rad_to_deg(-cam.pitch), cam.camera.fov, lumi.sphere.altitude(cp), back,
			sp.y / vp.y * 100.0, sa.y / vp.y * 100.0, s10.y / vp.y * 100.0])
		# [lumicam] What stands on the arm's line (a prop or a wall shortens the arm), what the camera is in.
		var fc: Vector3 = cam.get("_focus")
		var hit: Dictionary = lumi.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(fc, fc + (cp - fc).normalized() * cam.distance, PhysLayers.WORLD | PhysLayers.PROP, [lumi.get_rid()]))
		print("[num] camera's line: %s; the camera is in %s, and %s stands between it and Lumi" % ["clear to %.1f m" % cam.distance if hit.is_empty() else "%s at %.1f m" % [_walk_name(hit.get("collider")), fc.distance_to(hit.get("position"))], _ct_inside(cam) if _ct_inside(cam) != "" else "nothing", _ct_between(cam) if _ct_between(cam) != "" else "nothing"])
		print("[num] camera rates: follow %.0f /s along the ground, mouse %.4f rad per count, stick %.0f degrees/s round and %.0f up and down" % [14.0, float(Settings.mouse_sensitivity), rad_to_deg(2.6), rad_to_deg(1.8)])
	print("[num] done")
	if DevHooks.has("feel-quit"):
		get_tree().quit(0)


## [lumicam] The follow camera through a start and a stop, frame by frame: how far the view trails him
## and then leads him, where he sits on the screen, whether the camera runs back after he stops (it
## should only ever ease forward and settle), and how smooth its own path is (worst acceleration and
## jerk of the camera's position, start and stop together).
func _num_framing(a: Vector2, b: Vector2) -> void:
	var cam: SphereCam = so.cam
	var m: SphereMotor = lumi.sphere_motor
	var d: Vector3 = await _num_reset(a, b)
	var vp: Vector2 = cam.camera.get_viewport().get_visible_rect().size
	var trail: float = 0.0
	var aheads: Array[float] = []
	var times: Array[float] = []
	var sy := Vector2(100.0, 0.0)
	var sx := Vector2(100.0, 0.0)
	var pts: Array[Vector3] = []
	var dts: Array[float] = []
	var fwds: Array[Vector3] = []  # where the camera looks, each frame
	inp.stick = d
	var t: float = 0.0
	while t < 3.0:
		var dt: float = await _ptick()
		t += dt
		var ah: float = _cam_ahead(d)
		trail = maxf(trail, -ah)
		aheads.append(ah)
		times.append(t)
		var sp: Vector2 = cam.camera.unproject_position(lumi.global_position + lumi.up() * 0.6)
		sy = Vector2(minf(sy.x, sp.y / vp.y * 100.0), maxf(sy.y, sp.y / vp.y * 100.0))
		sx = Vector2(minf(sx.x, sp.x / vp.x * 100.0), maxf(sx.y, sp.x / vp.x * 100.0))
		pts.append(cam.camera.global_position)
		dts.append(dt)
		fwds.append(-cam.camera.global_basis.z)
	var lead: float = aheads.back()
	var t_settle: float = 0.0
	for k: int in aheads.size():
		if absf(aheads[k] - lead) > maxf(0.05, absf(lead) * 0.15):
			t_settle = times[k]
	# Let go.
	var p_ref: Vector3 = cam.camera.global_position
	inp.stick = Vector3.ZERO
	t = 0.0
	var far: float = -INF
	var t_still: float = -1.0
	var t_look: float = -1.0
	var along: Array[float] = []
	var stimes: Array[float] = []
	while t < 3.0:
		var dt: float = await _ptick()
		t += dt
		if t_still < 0.0 and m.hv.length() <= 0.05:
			t_still = t
		var al: float = (cam.camera.global_position - p_ref).dot(d)
		far = maxf(far, al)
		along.append(al)
		stimes.append(t)
		var sp: Vector2 = cam.camera.unproject_position(lumi.global_position + lumi.up() * 0.6)
		sy = Vector2(minf(sy.x, sp.y / vp.y * 100.0), maxf(sy.y, sp.y / vp.y * 100.0))
		sx = Vector2(minf(sx.x, sp.x / vp.x * 100.0), maxf(sx.y, sp.x / vp.x * 100.0))
		pts.append(cam.camera.global_position)
		dts.append(dt)
		fwds.append(-cam.camera.global_basis.z)
		var ld: Variant = cam.get("lead")
		if t_look < 0.0 and t_still >= 0.0 and (not ld is Vector3 or (ld as Vector3).length() < 0.03):
			t_look = t
	var t_rest: float = 0.0
	for k: int in range(1, along.size()):
		if absf(along[k] - along[k - 1]) / maxf(stimes[k] - stimes[k - 1], 0.001) > 0.05:
			t_rest = stimes[k]
	# The camera's own path: velocity, acceleration and jerk by finite differences.
	var acc_max: float = 0.0
	var jerk_max: float = 0.0
	var vel: Array[Vector3] = []
	var acc: Array[Vector3] = []
	for k: int in range(1, pts.size()):
		vel.append((pts[k] - pts[k - 1]) / maxf(dts[k], 0.001))
	var acc_at: int = 0
	for k: int in range(1, vel.size()):
		acc.append((vel[k] - vel[k - 1]) / maxf(dts[k + 1], 0.001))
		if acc.back().length() > acc_max:
			acc_max = acc.back().length()
			acc_at = k + 1
	if DevHooks.has("feel-debug"):
		var u0: Vector3 = lumi.up()
		for k: int in range(maxi(1, acc_at - 3), mini(pts.size(), acc_at + 3)):
			var dp: Vector3 = pts[k] - pts[k - 1]
			print("[num-dbg] frame %d of %d (dt %.4f): moved %.3f along, %.3f up, %.3f across" % [k, pts.size(), dts[k], dp.dot(d), dp.dot(u0), dp.dot(d.cross(u0))])
	for k: int in range(1, acc.size()):
		jerk_max = maxf(jerk_max, (acc[k] - acc[k - 1]).length() / maxf(dts[k + 2], 0.001))
	# How the camera turns meanwhile (the lead only turns it): worst rate and angular acceleration.
	var rot_max: float = 0.0
	var rot_acc: float = 0.0
	var last_w: float = 0.0
	for k: int in range(1, fwds.size()):
		var w: float = fwds[k - 1].angle_to(fwds[k]) / maxf(dts[k], 0.001)
		rot_max = maxf(rot_max, w)
		if k > 1:
			rot_acc = maxf(rot_acc, absf(w - last_w) / maxf(dts[k], 0.001))
		last_w = w
	print("[num] framing start: the view trails him up to %.2f m, then leads by %.2f m at a steady walk (settled %.2f s after the key went down)" % [trail, lead, t_settle])
	print("[num] framing stop: he is still in %.2f s, the camera is at rest %.2f s after he is, and ran back %.2f m from the furthest it went; Lumi's middle stayed between %.0f%% and %.0f%% of the screen's height, %.0f%% and %.0f%% of its width" % [t_still, t_rest - t_still, far - along.back(), sy.x, sy.y, sx.x, sx.y])
	print("[num] framing settle: the look point is back on him %.2f s after he is still" % [t_look - t_still if t_look >= 0.0 else -1.0])
	print("[num] framing smoothness (start and stop): camera acceleration at most %.1f m/s2, jerk at most %.0f m/s3; it turns at most %.1f degrees/s (angular acceleration %.0f degrees/s2)" % [acc_max, jerk_max, rad_to_deg(rot_max), rad_to_deg(rot_acc)])


## [lumicam] The view's own turn behind his heading, with the keys held as a player holds them (read
## in the camera's frame, not world space): W alone along the straight; W+D with the view turned 45
## degrees off his way (alone, with the scoop held, and with the look touched every second); a boost
## on W+D. How far his path turns (keys held steady: should be 0) and how far the view turns.
func _num_follow(a: Vector2, b: Vector2) -> void:
	var cam: SphereCam = so.cam
	var m: SphereMotor = lumi.sphere_motor
	inp.world_space = false
	for kind: String in ["W", "W+D", "W+D scoop", "boost W+D", "W+D look"]:
		var d: Vector3 = await _num_reset(a, b)
		var u: Vector3 = lumi.up()
		if kind == "W":
			inp.stick = Vector3(0, 0, -1)
		else:
			cam.reset_frame(d.rotated(u, PI / 4.0))  # the view 45 degrees left of the straight
			inp.stick = Vector3(0.7071, 0, -0.7071)
		inp.scoop = kind.contains("scoop")
		inp.boost = kind.begins_with("boost")
		var dur: float = 1.6 if inp.boost else 6.0
		var t: float = 0.0
		var path_turn: float = 0.0
		var view_turn: float = 0.0
		var rate_max: float = 0.0
		var at_s: Array = []
		var last_h := Vector3.ZERO
		var last_f: Vector3 = _view_fwd(u)
		var last_u: Vector3 = u
		var touch: int = 0
		while t < dur:
			if kind.ends_with("look") and t >= float(touch) + 0.5:
				# A one-frame touch of the right stick, left and right in turn (nets out to nothing).
				var act: String = "look_left" if touch % 2 == 0 else "look_right"
				Input.action_press(act, 0.6)
				touch += 1
				await _ptick()
				Input.action_release(act)
			var dt: float = await _ptick()
			t += dt
			var uu: Vector3 = lumi.up()
			var f: Vector3 = _view_fwd(uu)
			var step: float = SphereMath.transport_vec(last_f, last_u, uu).signed_angle_to(f, uu)
			view_turn += step
			rate_max = maxf(rate_max, absf(step) / maxf(dt, 0.001))
			last_f = f
			if m.hv.length() > 1.0:
				var h: Vector3 = SphereMath.tangent(m.hv, uu).normalized()
				if last_h != Vector3.ZERO:
					path_turn += SphereMath.transport_vec(last_h, last_u, uu).signed_angle_to(h, uu)
				last_h = h
			last_u = uu
			if at_s.size() < int(t) and at_s.size() < 6:
				at_s.append(int(round(rad_to_deg(view_turn))))
		inp.stick = Vector3.ZERO
		inp.scoop = false
		inp.boost = false
		print("[num] follow %s for %.1f s: his path turns %.1f degrees, the view %.1f degrees (after each second %s), at most %.0f degrees/s" % [kind, dur, rad_to_deg(path_turn), rad_to_deg(view_turn), str(at_s), rad_to_deg(rate_max)])
	Input.action_release("look_left")
	Input.action_release("look_right")
	inp.world_space = true


## [lumicam] The way the view faces (its frame, without the look point's lead), along the ground.
func _view_fwd(u: Vector3) -> Vector3:
	var cam: SphereCam = so.cam
	var vf: Basis = cam.call("view_frame") if cam.has_method("view_frame") else cam.frame
	return SphereMath.tangent(-vf.z, u).normalized()


# --- sweep: the scoop's rhythm ([g9]) --------------------------------------------------------------

func _sweep() -> void:
	inp.world_space = true
	var field: SphereField = so.w.get("field") as SphereField
	var m: SphereMotor = lumi.sphere_motor
	if DevHooks.has("feel-baler"):
		GameState.upgrades["baler"] = 1
	lumi.trail_on = not DevHooks.has("feel-no-strip")  # [g9] time the swept strip against none (--hitch)
	if DevHooks.has("feel-walk"):
		var c: PackedStringArray = DevHooks.get_s("feel-walk", "0,6").split(";")[0].split(",")
		_put(float(c[0]), float(c[1]), Vector2(float(c[0]), float(c[1]) - 5.0))
	for k: int in 20:
		await get_tree().physics_frame
	var u: Vector3 = lumi.up()
	var o: Vector3 = lumi.global_position
	var lane_len: float = DevHooks.get_f("feel-lane", 30.0)
	var half_w: float = lumi.stat("scoop_width") * 0.5
	# The straight with the most junk in it, of 24 ways.
	var best_dir := Vector3.ZERO
	var best_n: int = -1
	var f0: Vector3 = SphereMath.tangent(lumi.forward(), u).normalized()
	var near: PackedInt32Array = field.pieces_within(o, lane_len + 4.0)
	for k: int in 24:
		var dd: Vector3 = f0.rotated(u, TAU * k / 24.0)
		var rr: Vector3 = dd.cross(u)
		var n: int = 0
		for pid: int in near:
			var r: Vector3 = field.piece_pos[pid] - o
			if r.dot(dd) > 1.0 and r.dot(dd) < lane_len and absf(r.dot(rr)) < half_w:
				n += 1
		if n > best_n:
			best_n = n
			best_dir = dd
	var right: Vector3 = best_dir.cross(u)
	var lane: Dictionary = {}  # pid -> volume before
	var vol0: float = 0.0
	var first_z: float = lane_len
	for pid: int in near:
		var r: Vector3 = field.piece_pos[pid] - o
		if r.dot(best_dir) > 0.5 and r.dot(best_dir) < lane_len and absf(r.dot(right)) < half_w:
			lane[pid] = field.piece_vol[pid]
			vol0 += field.piece_vol[pid]
			first_z = minf(first_z, r.dot(best_dir))
	var at: Vector2 = _site_xz(o)
	print("[sweep] from (%.1f, %.1f): a lane %.0f m long, %.1f m wide holds %d pieces, %.1f of junk; the first %.1f m ahead; lift class %d, chest %.1f, baler %s" % [at.x, at.y, lane_len, half_w * 2.0, lane.size(), vol0, first_z, Pace.lift_class(), lumi.capacity(), str(Pace.baler_unlocked())])
	# What lies round him, by size class and by volume: what a "small litter" rule would cover.
	var by_size: Dictionary = {}
	var vols: Array = []
	for pid: int in field.pieces_within(o, 40.0):
		var sz: int = field.piece_size[pid]
		var e: Array = by_size.get(sz, [0, 0.0])
		by_size[sz] = [int(e[0]) + 1, float(e[1]) + field.piece_vol[pid]]
		vols.append(field.piece_vol[pid])
	vols.sort()
	var cuts: PackedStringArray = []
	for lim: float in [0.6, 1.22, 2.0, 3.0, 5.0]:
		var n: int = 0
		var v: float = 0.0
		for x: float in vols:
			if x <= lim:
				n += 1
				v += x
		cuts.append("up to %.2f: %d pieces, %.0f" % [lim, n, v])
	var tot: float = 0.0
	for x: float in vols:
		tot += x
	print("[sweep] within 40 m: %d pieces, %.0f of junk; by size class %s; by volume: %s; bite %.2f" % [vols.size(), tot, str(by_size), "; ".join(cuts), SphereField.FLAT_BITE_VOL])
	lumi.sphere_motor.face(lumi, best_dir)
	if so.cam:
		so.cam.reset_frame(best_dir)
	var secs: float = DevHooks.get_f("feel-sweep-s", 25.0)
	var t: float = 0.0
	var takes: Array = []  # [t, z ahead, x aside]
	var prev: Array = []
	var last_timer: float = 0.0
	var t_none: float = 0.0
	var t_block: float = 0.0
	var t_full: float = 0.0
	var t_work: float = 0.0
	var bales: int = 0
	var was_pressing: bool = false
	inp.scoop = true
	while t < secs:
		var full: bool = not lumi.compartment.can_accept(lumi.capacity())
		var pressing: bool = float(lumi.get("_cubing")) > 0.0
		# A player stands and works while there is something in reach, and moves on when there is not.
		var cand: int = field.find_scoop_target_sized(lumi.scoop_origin(), lumi.forward(), lumi.stat("scoop_reach"), lumi.stat("scoop_width"), Pace.lift_class())
		var mode_walk: bool = DevHooks.has("feel-sweep-walk")  # never stands: the trail a plain walk leaves
		inp.stick = best_dir if (cand < 0 or mode_walk) and not full else Vector3.ZERO
		if full and Pace.baler_unlocked() and not pressing:
			inp.cube = true
		if pressing and not was_pressing:
			bales += 1
		was_pressing = pressing
		var dt: float = await _tick()
		t += dt
		var timer: float = float(lumi.get("_scoop_timer"))
		if timer > last_timer + 0.05 and not prev.is_empty():
			takes.append([t, prev[0], prev[1]])
		last_timer = timer
		prev = []
		if cand >= 0:
			var r: Vector3 = field.piece_pos[cand] - lumi.scoop_origin()
			prev = [r.dot(lumi.forward()), r.dot(lumi.forward().cross(lumi.up()))]
		if full or pressing:
			t_full += dt
		elif cand >= 0:
			t_work += dt
		else:
			t_none += dt
			if m.hv.length() < 0.6 and t > 0.5:
				t_block += dt
	inp.scoop = false
	inp.stick = Vector3.ZERO
	var gone: float = (lumi.global_position - o).dot(best_dir)
	var left_n: int = 0
	var left_v: float = 0.0
	var behind_n: int = 0
	var behind_v: float = 0.0
	var passed: int = 0
	for pid: int in lane:
		var z: float = (field.piece_pos[pid] - o).dot(best_dir)
		if z < gone:
			passed += 1
			if field.piece_alive[pid] == 1:
				behind_n += 1
				behind_v += field.piece_vol[pid]
				if DevHooks.has("feel-left"):
					print("[sweep] left behind: %.1f m along, %+.2f m aside, %.2f of %.2f left, size class %d" % [z, (field.piece_pos[pid] - o).dot(right), field.piece_vol[pid], float(lane[pid]), field.piece_size[pid]])
		if field.piece_alive[pid] == 1:
			left_n += 1
			left_v += field.piece_vol[pid]
	var zs: Array = takes.map(func(k: Array) -> float: return float(k[1]))
	zs.sort()
	var gaps: Array = []
	for k: int in range(1, takes.size()):
		gaps.append(float(takes[k][0]) - float(takes[k - 1][0]))
	gaps.sort()
	print("[sweep] %.0f s: %.1f m along, %d takes (%.2f a second while something was in reach), chest %.1f of %.1f, %d bales" % [secs, gone, takes.size(), takes.size() / maxf(t_work, 0.01), lumi.compartment.fill, lumi.capacity(), bales])
	print("[sweep] time: %.1f s working a piece, %.1f s with nothing in reach (%.1f s of it not moving), %.1f s with a full chest or pressing a bale" % [t_work, t_none, t_block, t_full])
	if not zs.is_empty():
		print("[sweep] pieces were taken %.2f to %.2f m ahead (middle %.2f m); between takes %.2f s at the middle, %.2f s at the longest" % [zs[0], zs[-1], zs[zs.size() / 2], gaps[gaps.size() / 2] if not gaps.is_empty() else 0.0, gaps[-1] if not gaps.is_empty() else 0.0])
	print("[sweep] swept path: %.1f m of strip laid over the %.1f m he went (the trail map is %s)" % [float(lumi.get("trail_m")), gone, "live" if CleanTrail.live != null else "not there"])
	print("[sweep] the lane behind him: %d of the %d pieces he passed are still there (%.1f of junk); the whole lane: %d of %d left, %.1f of %.1f" % [behind_n, passed, behind_v, left_n, lane.size(), left_v, vol0])
	if DevHooks.has("feel-quit"):
		get_tree().quit(0)


# --- camtown: the camera through a town ([g9]) -------------------------------------------------------

var _ct_ball: SphereShape3D
var _ct_q: PhysicsShapeQueryParameters3D


## What the camera's own spot touches (a ball a little bigger than the near plane).
func _ct_inside(cam: SphereCam) -> String:
	if _ct_q == null:
		_ct_ball = SphereShape3D.new()
		_ct_ball.radius = 0.16
		_ct_q = PhysicsShapeQueryParameters3D.new()
		_ct_q.shape = _ct_ball
		_ct_q.collision_mask = PhysLayers.WORLD | PhysLayers.PROP | PhysLayers.MOUND
		_ct_q.exclude = [lumi.get_rid()]
	_ct_q.transform = Transform3D(Basis(), cam.camera.global_position)
	var hits: Array[Dictionary] = lumi.get_world_3d().direct_space_state.intersect_shape(_ct_q, 2)
	for h: Dictionary in hits:
		if not h.get("collider") is RigidBody3D:
			return _walk_name(h.get("collider"))
	return ""


## What stands between the camera and Lumi's middle.
func _ct_between(cam: SphereCam) -> String:
	var to: Vector3 = lumi.global_position + lumi.up() * 0.7
	var q := PhysicsRayQueryParameters3D.create(cam.camera.global_position, to, PhysLayers.WORLD | PhysLayers.PROP | PhysLayers.MOUND, [lumi.get_rid()])
	var hit: Dictionary = lumi.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.get("collider") is RigidBody3D:
		return ""
	return _walk_name(hit.get("collider"))


func _cam_town() -> void:
	inp.world_space = true
	_walk_cyl = CylinderShape3D.new()
	_walk_cyl.height = 0.95
	_walk_q = PhysicsShapeQueryParameters3D.new()
	_walk_q.shape = _walk_cyl
	_walk_q.collision_mask = PhysLayers.SOLID | PhysLayers.MOUND
	var sm: SiteManager = so.globe.site_manager
	var cam: SphereCam = so.cam
	var hubs: Array[int] = []
	for h: String in DevHooks.get_s("feel-hubs", "0").split(","):
		hubs.append(int(h))
	var legs: int = int(DevHooks.get_f("feel-legs", 30.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(DevHooks.get_f("feel-seed", 7.0))
	var tree: SceneTree = get_tree()
	for hi: int in hubs:
		if hi < 0 or hi >= sm.sites.size():
			continue
		var xf: Transform3D = sm.sites[hi]["transform"]
		var r_town: float = (VerdanceSite.TOWN_R if hi == 0 else VerdanceSite.HUB_TOWN_R) - 6.0
		var pos0: Vector3 = so.globe.terrain.ground((xf * Vector3(0, 0, 6)).normalized())
		lumi.place_on_sphere(pos0, (so.globe.terrain.ground((xf * Vector3(0, 0, -6)).normalized()) - pos0))
		var waited: float = 0.0
		while waited < 90.0 and (sm.prefab(hi) == null or not sm.prefab(hi).is_built):
			await tree.process_frame
			waited += get_process_delta_time()
		if sm.prefab(hi) == null or not sm.prefab(hi).is_built:
			print("[cam] hub %d: town never built" % hi)
			continue
		await tree.create_timer(2.0).timeout
		var root: Node3D = sm.roots[hi]
		var inv: Transform3D = xf.affine_inverse()
		var wet: Callable = sm.water_fn(hi)
		var tot: Dictionary = {"t": 0.0, "pops": 0, "hidden": 0.0, "close": 0.0, "inside": 0.0, "behind": 0.0, "swing": 0, "arm_sum": 0.0}
		var events: Array = []  # [score, line]
		var n_leg: int = 0
		var n_try: int = 0
		while n_leg < legs and n_try < legs * 300:
			n_try += 1
			var ra: float = minf(r_town, 60.0) if n_try % 3 != 0 else r_town
			var a := Vector2(rng.randf_range(-ra, ra), rng.randf_range(-ra, ra))
			var ang: float = rng.randf() * TAU
			var b: Vector2 = a + Vector2(cos(ang), sin(ang)) * rng.randf_range(10.0, 24.0)
			if a.length() > r_town or b.length() > r_town or not _walk_line(root, xf, a, b, 0.0, wet):
				continue
			n_leg += 1
			var pa: Vector3 = so.globe.terrain.ground((xf * Vector3(a.x, 0, a.y)).normalized())
			var pb: Vector3 = so.globe.terrain.ground((xf * Vector3(b.x, 0, b.y)).normalized())
			lumi.place_on_sphere(pa, pb - pa)
			lumi.sphere_motor.hv = Vector3.ZERO
			cam.pitch = -0.32
			cam.reset_frame(pb - pa)
			for k: int in 20:
				await tree.process_frame
			# Three parts: the walk, a look all the way round at the play pitch, and one nearly level.
			for part: String in ["walk", "look", "look low"]:
				var t: float = 0.0
				var last_arm: float = float(cam.get("_arm"))
				var last_tilt: float = float(cam.get("_tilt"))
				var behind_run: float = 0.0
				var behind_what: String = ""
				var inside_run: float = 0.0
				var inside_what: String = ""
				var hid_run: float = 0.0
				var turned: float = 0.0
				var last_dbg: Array = []
				if part == "look low":
					cam.pitch = -0.1
				var budget: float = a.distance_to(b) / lumi.stat("move_speed") * 2.0 + 1.0 if part == "walk" else TAU / 1.4
				while t < budget:
					await tree.process_frame
					var dt: float = get_process_delta_time()
					t += dt
					if part == "walk":
						var to: Vector3 = pb - lumi.global_position
						to -= lumi.up() * to.dot(lumi.up())
						if to.length() < 0.8:
							break
						inp.stick = to.normalized()
						var head: Vector3 = SphereMath.tangent_dir(inp.stick, cam.frame.y, -cam.frame.z)
						cam.add_yaw(clampf((-cam.frame.z).signed_angle_to(head, cam.frame.y), -1.0, 1.0) * minf(1.0, 2.5 * dt))
					else:
						inp.stick = Vector3.ZERO
						cam.add_yaw(1.4 * dt)
						turned += 1.4 * dt
					var lp: Vector3 = inv * lumi.global_position
					var here: String = "hub %d leg %d %s at (%.1f, %.1f)%s" % [hi, n_leg, part, lp.x, lp.z, "" if part == "walk" else " turned %.0f deg" % rad_to_deg(turned)]
					var arm: float = float(cam.get("_arm"))
					var tilt: float = float(cam.get("_tilt"))
					var cu: Variant = cam.get("cost_us")  # [lumicam] none before 8 Dec
					if cu != null:
						tot["us"] = float(tot.get("us", 0.0)) + float(cu)
						tot["us_n"] = int(tot.get("us_n", 0)) + 1
						tot["us_max"] = maxf(float(tot.get("us_max", 0.0)), float(cu))
					tot["t"] += dt
					tot["arm_sum"] += arm * dt
					if absf(arm - last_arm) > 0.45:
						tot["pops"] += 1
						events.append([absf(arm - last_arm) * 10.0, "[cam] POP %s: arm %.1f -> %.1f m in a frame (%s) sweeps %s, before %s" % [here, last_arm, arm, _ct_between(cam) if arm < last_arm else "out", str(cam.dbg), str(last_dbg)]])
					if absf(tilt - last_tilt) / maxf(dt, 0.001) > 1.5:
						tot["swing"] += 1
						if absf(tilt - last_tilt) / maxf(dt, 0.001) > 2.5:
							events.append([absf(tilt - last_tilt) / maxf(dt, 0.001), "[cam] SWING %s: the view pitches at %.1f rad/s (tilt %.2f)" % [here, (tilt - last_tilt) / maxf(dt, 0.001), tilt]])
					if arm < 2.0:
						tot["close"] += dt
					if cam.hides_target():
						tot["hidden"] += dt
						hid_run += dt
					elif hid_run > 0.0:
						events.append([hid_run * 20.0, "[cam] HIDDEN %s: Lumi not drawn for %.1f s (arm %.1f)" % [here, hid_run, arm]])
						hid_run = 0.0
					var ins: String = _ct_inside(cam)
					if ins != "" and DevHooks.has("feel-debug"):
						var fc: Vector3 = cam.get("_focus")
						var cp: Vector3 = cam.camera.global_position
						var dd: Vector3 = (cp - fc).normalized()
						print("[cam-dbg] inside %s %s: arm %.2f (focus to camera %.2f) soft %.2f prop cut %s tilt %.2f sweeps %s, camera %.2f m up; sweep now: walls %.2f, with props %.2f, spot free %s" % [ins, here, arm, fc.distance_to(cp), float(cam.get("_soft")), str(cam.get("_prop_cut")), tilt, str(cam.dbg), lumi.sphere.altitude(cp),
							cam.call("_collide", fc, dd, 6.2, false), cam.call("_collide", fc, dd, 6.2, true), str(cam.call("_free_at", cp))])
					if ins != "":
						tot["inside"] += dt
						inside_run += dt
						inside_what = ins
					elif inside_run > 0.0:
						if inside_run > DevHooks.get_f("feel-inside-min", 0.1):
							events.append([inside_run * 30.0, "[cam] INSIDE %s: the camera was inside %s for %.1f s" % [here, inside_what, inside_run]])
						inside_run = 0.0
					var bw: String = _ct_between(cam) if not cam.hides_target() else ""
					if bw != "" and DevHooks.has("feel-debug"):
						var q := PhysicsRayQueryParameters3D.create(cam.camera.global_position, lumi.global_position + lumi.up() * 0.7, PhysLayers.WORLD | PhysLayers.PROP | PhysLayers.MOUND, [lumi.get_rid()])
						var hit: Dictionary = lumi.get_world_3d().direct_space_state.intersect_ray(q)
						var hp: Vector3 = hit.get("position", Vector3.ZERO)
						print("[cam-dbg] behind %s %s: arm %.2f prop cut %s, the hit %.2f m from Lumi's middle, %.2f m up; sweeps %s" % [bw, here, arm, str(cam.get("_prop_cut")), hp.distance_to(lumi.global_position + lumi.up() * 0.7), lumi.sphere.altitude(hp), str(cam.dbg)])
					if bw != "":
						tot["behind"] += dt
						behind_run += dt
						behind_what = bw
					elif behind_run > 0.0:
						if behind_run > 0.35:
							events.append([behind_run * 10.0, "[cam] BEHIND %s: Lumi was behind %s for %.1f s" % [here, behind_what, behind_run]])
						behind_run = 0.0
					last_arm = arm
					last_tilt = tilt
					last_dbg = cam.dbg
				if hid_run > 0.0:
					events.append([hid_run * 20.0, "[cam] HIDDEN hub %d leg %d %s end: Lumi not drawn for %.1f s" % [hi, n_leg, part, hid_run]])
				if inside_run > DevHooks.get_f("feel-inside-min", 0.1):
					events.append([inside_run * 30.0, "[cam] INSIDE hub %d leg %d %s end: the camera was inside %s for %.1f s" % [hi, n_leg, part, inside_what, inside_run]])
				if behind_run > 0.35:
					events.append([behind_run * 10.0, "[cam] BEHIND hub %d leg %d %s end: Lumi was behind %s for %.1f s" % [hi, n_leg, part, behind_what, behind_run]])
			inp.stick = Vector3.ZERO
		events.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
		for k: int in mini(events.size(), int(DevHooks.get_f("feel-top", 40.0))):
			print(events[k][1])
		var tt: float = maxf(float(tot["t"]), 0.01)
		print("[cam] hub %d: %d legs, %.0f s of camera: arm %.1f m on average; %d pops, %d pitch swings; Lumi not drawn %.1f%% of the time, hidden behind something %.1f%%, arm under 2 m %.1f%%, camera inside something %.1f%%; %d events" % [
			hi, n_leg, tt, float(tot["arm_sum"]) / tt, int(tot["pops"]), int(tot["swing"]), float(tot["hidden"]) / tt * 100.0, float(tot["behind"]) / tt * 100.0, float(tot["close"]) / tt * 100.0, float(tot["inside"]) / tt * 100.0, events.size()])
		if int(tot.get("us_n", 0)) > 0:
			print("[cam] hub %d: the camera's own work %.0f us a frame on average, %.0f at worst" % [hi, float(tot["us"]) / int(tot["us_n"]), float(tot["us_max"])])
	print("[cam] town: done")
	if DevHooks.has("feel-quit"):
		get_tree().quit(0)


# --- pictures and maps ([g9]) ---------------------------------------------------------------------

var _burst_n: int = 0
var _burst_k: int = 0


## Saves every Nth frame of a rendered run as PREFIX_0001_tag.png (--feel-out=PREFIX --feel-every=N).
func _burst_frame(tag: String) -> void:
	if not DevHooks.has("feel-out"):
		return
	_burst_k += 1
	if _burst_k % maxi(1, int(DevHooks.get_f("feel-every", 6.0))) != 0:
		return
	_burst_n += 1
	var img: Image = get_viewport().get_texture().get_image()
	if img:
		img.save_png("%s_%04d_%s.png" % [DevHooks.get_s("feel-out", "/tmp/feel"), _burst_n, tag])


## Goes to the hub of --feel-hubs and waits for its town; returns its index (-1 if it never built).
func _go_hub() -> int:
	var sm: SiteManager = so.globe.site_manager
	var hi: int = int(DevHooks.get_s("feel-hubs", "0").split(",")[0])
	var xf: Transform3D = sm.sites[hi]["transform"]
	if hi != 0:
		var pos0: Vector3 = so.globe.terrain.ground((xf * Vector3(0, 0, 6)).normalized())
		lumi.place_on_sphere(pos0, (so.globe.terrain.ground((xf * Vector3(0, 0, -6)).normalized()) - pos0))
	var waited: float = 0.0
	while waited < 120.0 and (sm.prefab(hi) == null or not sm.prefab(hi).is_built):
		await get_tree().process_frame
		waited += get_process_delta_time()
	if sm.prefab(hi) == null or not sm.prefab(hi).is_built:
		return -1
	await get_tree().create_timer(2.0).timeout
	return hi


func _town_map() -> void:
	var hi: int = await _go_hub()
	if hi < 0:
		print("[feel] townmap: town never built")
		get_tree().quit(1)
		return
	var sm: SiteManager = so.globe.site_manager
	var xf: Transform3D = sm.sites[hi]["transform"]
	var root: Node3D = sm.roots[hi]
	var wet: Callable = sm.water_fn(hi)
	_walk_cyl = CylinderShape3D.new()
	_walk_cyl.height = 0.95
	_walk_q = PhysicsShapeQueryParameters3D.new()
	_walk_q.shape = _walk_cyl
	_walk_q.collision_mask = PhysLayers.SOLID | PhysLayers.MOUND
	var r: int = int(DevHooks.get_f("feel-r", 110.0))
	var px: int = 4
	var img := Image.create((2 * r + 1) * px, (2 * r + 1) * px, false, Image.FORMAT_RGB8)
	var space: PhysicsDirectSpaceState3D = lumi.get_world_3d().direct_space_state
	var n_free: int = 0
	var n_roof: int = 0
	for iz: int in range(-r, r + 1):
		for ix: int in range(-r, r + 1):
			var up: Vector3 = (xf * Vector3(ix, 0, iz)).normalized()
			var g: Vector3 = so.globe.terrain.ground(up)
			var col := Color(0.86, 0.84, 0.78)
			if wet.is_valid() and bool(wet.call(float(ix), float(iz))):
				col = Color(0.25, 0.45, 0.8)
			elif not _walk_free(root, xf, ix, iz, -0.2):
				# What is it: a heap or something solid?
				_walk_q.collision_mask = PhysLayers.SOLID
				var solid: bool = not _walk_free(root, xf, ix, iz, -0.2)
				_walk_q.collision_mask = PhysLayers.SOLID | PhysLayers.MOUND
				col = Color(0.16, 0.16, 0.18) if solid else Color(0.55, 0.38, 0.2)
			else:
				n_free += 1
				var q := PhysicsRayQueryParameters3D.create(g + up * 1.6, g + up * 14.0, PhysLayers.WORLD | PhysLayers.PROP)
				var hit: Dictionary = space.intersect_ray(q)
				if not hit.is_empty():
					n_roof += 1
					col = Color(0.3, 0.75, 0.35)
				var slope: float = rad_to_deg(so.globe.surface.ground_normal(up).angle_to(up))
				if slope > 8.0:
					col = col.lerp(Color(1.0, 0.5, 0.1), 0.6)
			if ix % 10 == 0 or iz % 10 == 0:
				col = col.darkened(0.12 if (ix != 0 and iz != 0) else 0.35)
			img.fill_rect(Rect2i((ix + r) * px, (iz + r) * px, px, px), col)
		if iz % 20 == 0:
			await get_tree().process_frame
	img.save_png(DevHooks.get_s("feel-out", "/tmp/townmap.png"))
	print("[feel] townmap hub %d: %d free cells, %d under a roof, saved %s (1 m cells, lines every 10 m, -z up, x right)" % [hi, n_free, n_roof, DevHooks.get_s("feel-out", "/tmp/townmap.png")])
	get_tree().quit(0)


func _cam_shot() -> void:
	var hi: int = await _go_hub()
	if hi < 0:
		get_tree().quit(1)
		return
	var sm: SiteManager = so.globe.site_manager
	var xf: Transform3D = sm.sites[hi]["transform"]
	var cam: SphereCam = so.cam
	var n: int = 0
	for part: String in DevHooks.get_s("feel-at", "0,6,0,-0.32").split(";"):
		var c: PackedStringArray = part.split(",")
		var x: float = float(c[0])
		var z: float = float(c[1])
		var yaw_deg: float = float(c[2]) if c.size() > 2 else 0.0
		var pos: Vector3 = so.globe.terrain.ground((xf * Vector3(x, 0, z)).normalized())
		var north: Vector3 = so.globe.terrain.ground((xf * Vector3(x, 0, z - 4.0)).normalized()) - pos
		var u: Vector3 = pos.normalized()
		var look: Vector3 = SphereMath.tangent(north, u).normalized().rotated(u, -deg_to_rad(yaw_deg))  # clockwise from north
		lumi.place_on_sphere(pos, look)
		cam.pitch = float(c[3]) if c.size() > 3 else -0.32
		if c.size() > 4:
			cam.distance = float(c[4])
		cam.reset_frame(look)
		for k: int in int(DevHooks.get_f("feel-settle", 50.0)):
			await get_tree().process_frame
		n += 1
		var path: String = "%s_%02d_x%d_z%d_y%d.png" % [DevHooks.get_s("feel-out", "/tmp/camshot"), n, int(x), int(z), int(yaw_deg)]
		var img: Image = get_viewport().get_texture().get_image()
		if img:
			img.save_png(path)
		print("[feel] camshot %s: arm %.2f of %.2f, tilt %.2f, Lumi hidden %s, inside '%s', between '%s'" % [path.get_file(), float(cam.get("_arm")), cam.distance, float(cam.get("_tilt")), str(cam.hides_target()), _ct_inside(cam), _ct_between(cam)])
	get_tree().quit(0)


# --- shore: no way into the lake, no dead push on its edge ([g9]) ---------------------------------

func _shore() -> void:
	inp.world_space = true
	var hi: int = await _go_hub()
	if hi < 0:
		print("[shore] the town never built")
		get_tree().quit(1)
		return
	var sm: SiteManager = so.globe.site_manager
	var xf: Transform3D = sm.sites[hi]["transform"]
	var root: Node3D = sm.roots[hi]
	_walk_cyl = CylinderShape3D.new()
	_walk_cyl.height = 0.95
	_walk_q = PhysicsShapeQueryParameters3D.new()
	_walk_q.shape = _walk_cyl
	_walk_q.collision_mask = PhysLayers.SOLID | PhysLayers.MOUND
	var terr: SphereTerrain = so.globe.terrain
	var at := func(x: float, z: float) -> Vector3: return terr.ground((xf * Vector3(x, 0, z)).normalized())
	var r: float = DevHooks.get_f("feel-r", (VerdanceSite.TOWN_R if hi == 0 else VerdanceSite.HUB_TOWN_R) - 6.0)
	var gap: float = DevHooks.get_f("feel-step", 3.0)
	var n_head: int = int(DevHooks.get_f("feel-headings", 12.0))
	var push_s: float = DevHooks.get_f("feel-push-s", 0.5)
	var walk: float = lumi.stat("move_speed")
	# Shore points: land with water within 1.2 m, where his body is clear of everything solid.
	var pts: Array = []  # [x, z, toward the water (site-local, unit)]
	var ir: int = int(r)
	for iz: int in range(-ir, ir + 1):
		for ix: int in range(-ir, ir + 1):
			if Vector2(ix, iz).length() > r or lumi._water_at(at.call(float(ix), float(iz))):
				continue
			var to_water := Vector2.ZERO
			for k: int in 8:
				var d := Vector2(cos(k * TAU / 8.0), sin(k * TAU / 8.0))
				if lumi._water_at(at.call(ix + d.x * 1.2, iz + d.y * 1.2)):
					to_water += d
			if to_water == Vector2.ZERO or not _walk_free(root, xf, ix, iz, 0.05):
				continue
			var near: bool = false
			for q: Array in pts:
				if Vector2(float(q[0]) - ix, float(q[1]) - iz).length() < gap:
					near = true
					break
			if not near:
				pts.append([float(ix), float(iz), to_water.normalized() if to_water.length() > 0.01 else Vector2.RIGHT])
	print("[shore] hub %d: %d shore points (one every %.0f m within %.0f m), %d headings each, %.1f s a push" % [hi, pts.size(), gap, r, n_head, push_s])
	var wet: int = 0
	var dead: int = 0
	var pushes: int = 0
	var lines: PackedStringArray = []
	var m: SphereMotor = lumi.sphere_motor
	var is_water := Callable(lumi, "_water_at")
	if DevHooks.has("feel-debug"):  # one push, tick by tick: --feel-debug=x,z,degrees
		var want: PackedStringArray = DevHooks.get_s("feel-debug", "").split(",")
		pts = pts.filter(func(q: Array) -> bool: return int(q[0]) == int(want[0]) and int(q[1]) == int(want[1]))
	var part: PackedStringArray = DevHooks.get_s("feel-part", "1/1").split("/")
	if part.size() != 2 or int(part[0]) < 1 or int(part[0]) > int(part[1]):
		print("[shore] FAIL --feel-part=%s is not a part like 1/2" % DevHooks.get_s("feel-part", ""))
		get_tree().quit(1)
		return
	var push_pts: Array = []
	for i: int in pts.size():
		if i % int(part[1]) == int(part[0]) - 1:
			push_pts.append(pts[i])
	var run_pts: Array = pts if int(part[0]) == 1 else []
	for q: Array in push_pts:
		var here: Vector3 = at.call(float(q[0]), float(q[1]))
		for h: int in n_head:
			var d2 := Vector2(cos(h * TAU / n_head), sin(h * TAU / n_head))
			lumi.place_on_sphere(here, at.call(float(q[0]) + d2.x, float(q[1]) + d2.y) - here)
			m.hv = Vector3.ZERO
			await get_tree().physics_frame
			var p0: Vector3 = lumi.global_position
			var w: Vector3 = SphereMath.tangent(at.call(float(q[0]) + d2.x * 6.0, float(q[1]) + d2.y * 6.0) - p0, lumi.up()).normalized()
			inp.stick = w
			var t: float = 0.0
			var bumped: bool = false
			var in_water: bool = false
			var dbg: bool = DevHooks.get_s("feel-debug", "") == "%d,%d,%d" % [int(q[0]), int(q[1]), roundi(rad_to_deg(h * TAU / n_head))]
			while t < push_s:
				var before: Vector3 = lumi.global_position
				t += await _tick()
				bumped = bumped or not m.hits.is_empty()
				if dbg:
					var cw: Vector3 = Patch.shore_clamp_at(before, before.normalized(), w, 0.9 + walk * get_physics_process_delta_time() * 4.0, is_water)
					print("[shore] dbg t %.3f moved %.4f m, hv %.3f, clamp %.2f turned %.0f deg, speed stat %.2f" % [t, SphereMath.tangent(lumi.global_position - before, lumi.up()).length(), m.hv.length(), cw.length(), rad_to_deg(cw.angle_to(w)) if cw.length() > 0.01 else 0.0, m.speed])
				if lumi._water_at(lumi.global_position):
					in_water = true
					break
			inp.stick = Vector3.ZERO
			pushes += 1
			var went: float = SphereMath.tangent(lumi.global_position - p0, lumi.up()).length()
			var cl: float = Patch.shore_clamp_at(lumi.global_position, lumi.up(), w, 1.2, is_water).length()
			if in_water:
				wet += 1
				lines.append("[shore] IN THE LAKE from (%.0f, %.0f) pushed %d degrees, after %.2f s" % [q[0], q[1], roundi(rad_to_deg(h * TAU / n_head)), t])
			# Dead: nothing at all, or far less than the rule's own slide allows. (The steepest slide,
			# 85 degrees, is 0.4 m/s at most and eases in: 0.03 m in half a second is that, not a freeze.)
			elif cl > 0.05 and not bumped and (went < 0.01 or (cl >= 0.3 and went < minf(0.15, 0.3 * walk * cl * push_s))):
				dead += 1
				lines.append("[shore] DEAD at (%.0f, %.0f) pushed %d degrees: moved %.3f m in %.1f s though the shore rule lets him go (%.2f)" % [q[0], q[1], roundi(rad_to_deg(h * TAU / n_head)), went, push_s, cl])
	# [g9] Into the shore, then along it (how the opening walk found its dead pushes, 9 Dec: the plain
	# pushes above start from rest on open ground and missed them): 1.2 s straight at the water, let
	# go, then each heading for 0.8 s from wherever that left him, judged as tools/walk_opening.gd does.
	var along_n: int = 0
	if not DevHooks.has("feel-no-along"):
		for q: Array in push_pts:
			var tw0: Vector2 = q[2]
			for h: int in 8:
				var here2: Vector3 = at.call(float(q[0]), float(q[1]))
				lumi.place_on_sphere(here2, at.call(float(q[0]) + tw0.x, float(q[1]) + tw0.y) - here2)
				m.hv = Vector3.ZERO
				await get_tree().physics_frame
				inp.stick = SphereMath.tangent(at.call(float(q[0]) + tw0.x * 6.0, float(q[1]) + tw0.y * 6.0) - lumi.global_position, lumi.up()).normalized()
				var ti: float = 0.0
				while ti < 1.2:
					ti += await _tick()
				inp.stick = Vector3.ZERO
				await get_tree().physics_frame
				await get_tree().physics_frame
				var pa0: Vector3 = lumi.global_position
				var lp0: Vector3 = xf.affine_inverse() * pa0
				var d3 := Vector2(cos(h * TAU / 8.0), sin(h * TAU / 8.0))
				var w3: Vector3 = SphereMath.tangent(at.call(lp0.x + d3.x * 6.0, lp0.z + d3.y * 6.0) - pa0, lumi.up()).normalized()
				inp.stick = w3
				var ta: float = 0.0
				var bumped3: bool = false
				var wet3: bool = false
				while ta < 0.8:
					ta += await _tick()
					bumped3 = bumped3 or not m.hits.is_empty()
					wet3 = wet3 or lumi._water_at(lumi.global_position)
				inp.stick = Vector3.ZERO
				along_n += 1
				var went3: float = SphereMath.tangent(lumi.global_position - pa0, lumi.up()).length()
				var cl3: float = Patch.shore_clamp_at(lumi.global_position, lumi.up(), w3, 1.2, is_water).length()
				if wet3:
					wet += 1
					lines.append("[shore] IN THE LAKE along the edge from (%.1f, %.1f) pushed %d degrees" % [lp0.x, lp0.z, h * 45])
				# A push nearly square into the bank (the rule lets under a tenth of it through) is not
				# dead: the same line tools/walk_opening.gd draws (clamp over 0.1, 9 Dec).
				elif went3 < minf(0.15, 0.3 * walk * cl3 * 0.8) and cl3 > 0.1 and not bumped3:
					dead += 1
					lines.append("[shore] DEAD along the edge at (%.1f, %.1f) (pressed into the shore from (%.0f, %.0f)), pushed %d degrees for 0.8 s: moved %.3f m though the shore rule lets him go (clamp %.2f)" % [lp0.x, lp0.z, q[0], q[1], h * 45, went3, cl3])
	# A run at the water on the boost, from 7 m inland where the way is clear.
	var runs: int = 0
	for q: Array in run_pts:
		var tw: Vector2 = q[2]
		var a := Vector2(float(q[0]), float(q[1])) - tw * 7.0
		# (the line's water test looks 1.5 m to each side: stop it short of the shore point)
		if not _walk_line(root, xf, a, Vector2(float(q[0]), float(q[1])) - tw * 2.5, 0.05, func(x: float, z: float) -> bool: return lumi._water_at(at.call(x, z))):
			continue
		runs += 1
		var pa: Vector3 = at.call(a.x, a.y)
		lumi.place_on_sphere(pa, at.call(float(q[0]), float(q[1])) - pa)
		m.hv = Vector3.ZERO
		await get_tree().physics_frame
		inp.boost = true
		var t2: float = 0.0
		while t2 < 1.8:
			inp.stick = SphereMath.tangent(at.call(float(q[0]) + tw.x * 8.0, float(q[1]) + tw.y * 8.0) - lumi.global_position, lumi.up()).normalized()
			t2 += await _tick()
			if lumi._water_at(lumi.global_position):
				wet += 1
				lines.append("[shore] IN THE LAKE on the boost at (%.0f, %.0f), %.2f s into the run (%.1f m/s)" % [q[0], q[1], t2, m.hv.length()])
				break
		inp.boost = false
		inp.stick = Vector3.ZERO
	# A wander along the shore: the stick mostly at the water, turning every 0.4 s (how a walk drifted in).
	var rng := RandomNumberGenerator.new()
	rng.seed = int(DevHooks.get_f("feel-seed", 7.0))
	var wanders: int = 0
	var k_pt: int = 0
	for q: Array in run_pts:
		k_pt += 1
		if k_pt % 4 != 0:
			continue
		wanders += 1
		var ps: Vector3 = at.call(float(q[0]), float(q[1]))
		lumi.place_on_sphere(ps, lumi.forward())
		m.hv = Vector3.ZERO
		await get_tree().physics_frame
		var base_ang: float = (q[2] as Vector2).angle()
		var t3: float = 0.0
		var next: float = 0.0
		var got_in: bool = false
		while t3 < 8.0 and not got_in:
			if t3 >= next:
				next = t3 + 0.4
				var ang: float = base_ang + rng.randf_range(-1.4, 1.4)
				var lp: Vector3 = xf.affine_inverse() * lumi.global_position
				inp.stick = SphereMath.tangent(at.call(lp.x + cos(ang) * 6.0, lp.z + sin(ang) * 6.0) - lumi.global_position, lumi.up()).normalized()
				inp.boost = rng.randf() < 0.2
			t3 += await _tick()
			if lumi._water_at(lumi.global_position):
				got_in = true
				wet += 1
				var lp2: Vector3 = xf.affine_inverse() * lumi.global_position
				lines.append("[shore] IN THE LAKE on a wander from (%.0f, %.0f): at (%.1f, %.1f) after %.1f s" % [q[0], q[1], lp2.x, lp2.z, t3])
		inp.boost = false
		inp.stick = Vector3.ZERO
	for k: int in mini(lines.size(), 30):
		print(lines[k])
	var ok: bool = wet == 0 and dead == 0 and pts.size() > 0
	print("[shore] hub %d: %d pushes along the edge after pressing into it" % [hi, along_n])
	print("[shore] hub %d: %d pushes, %d boost runs, %d wanders: %d times in the lake, %d dead pushes: %s" % [hi, pushes, runs, wanders, wet, dead, "PASS" if ok else "FAIL"])
	if DevHooks.has("feel-quit"):
		get_tree().quit(0 if ok else 1)
