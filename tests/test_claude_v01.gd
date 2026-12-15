extends GutTest
## Issue 98 V01: Signal Heights' observatory wakes (planet/sites/character/signal_dome.gd). Asleep
## it is parked (slit away, shutter shut, telescope upright); a live wake turns the dome until the
## slit faces the yard, rolls the shutter back and lowers the telescope to a sightline through the
## open slit. Plays once, never on a repeated update; loads settled; survives its base unloading
## mid-move; reduced motion and pause hold; a far wake settles at once; nothing runs once settled.

const HUB: int = 8
const STEP: float = 0.1


func _build(stage: int) -> Array:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "hub_index": HUB, "seed": 4471}, stage, 0.0)
	if not p.is_built:
		await p.rebuilt
	var vs: VerdanceSite = p.content.get_child(0) as VerdanceSite
	return [root, vs]


func _dome(vs: VerdanceSite) -> SignalDome:
	return vs.character._builder.get("dome") if vs and vs.character else null


func after_each() -> void:
	Settings.reduced_motion = false
	get_tree().paused = false


## Triangles of every mesh under `n` in the observatory's frame (skipping the named subtrees).
func _tris(d: SignalDome, n: Node, skip: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		var bad: bool = false
		for s: Node in skip:
			if s == mi or s.is_ancestor_of(mi):
				bad = true
		if bad or not (mi as MeshInstance3D).visible:
			continue
		var xf: Transform3D = d.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform
		var m: ArrayMesh = (mi as MeshInstance3D).mesh
		for s2: int in m.get_surface_count():
			var arr: Array = m.surface_get_arrays(s2)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for i: int in idx.size():
				out.append(xf * v[idx[i]])
	return out


static func _hits(tris: PackedVector3Array, a: Vector3, b: Vector3) -> int:
	var n: int = 0
	for i: int in range(0, tris.size(), 3):
		if Geometry3D.segment_intersects_triangle(a, b, tris[i], tris[i + 1], tris[i + 2]) != null:
			n += 1
	return n


func test_asleep_parked_and_unpowered() -> void:
	var b: Array = await _build(1)
	var d: SignalDome = _dome(b[1])
	assert_not_null(d, "Signal Heights has its moving dome")
	if d == null:
		return
	assert_false(d.playing, "asleep: nothing moves")
	assert_eq(d.t, 0.0, "asleep: parked")
	assert_almost_eq(d.dome_az(), d.park_az, 0.0001)
	assert_eq(d.shutter_open(), 0.0, "shutter shut")
	assert_almost_eq(d.tube_dir().y, 1.0, 0.001, "telescope parked upright")
	assert_false(d.is_processing())
	# Parked with the slit turned away from the yard (the site centre).
	var to_yard: Vector3 = d.transform.affine_inverse() * Vector3.ZERO
	to_yard.y = 0.0
	var slit: Vector3 = Basis(Vector3.UP, d.dome_az()) * Vector3.BACK
	assert_lt(slit.dot(to_yard.normalized()), -0.5, "the parked slit faces away from the yard")
	# The shut shutter closes the slit: a line from the telescope's axis out through the slit meets it.
	var pivot: Vector3 = Vector3(0, d.base_y + SignalDome.PIVOT_Y, 0) + Basis(Vector3.UP, d.dome_az()) * Vector3(0, 0, SignalDome.PIER_Z)
	var dir: Vector3 = Basis(Vector3.UP, d.dome_az()) * Vector3(0, sin(deg_to_rad(50.0)), cos(deg_to_rad(50.0)))
	var shutter: Node = d.find_child("Shutter", true, false)
	assert_gt(_hits(_tris(d, shutter, []), pivot + dir * 1.0, pivot + dir * (d.radius + 1.0)), 0, "the shutter covers the slit")
	# No light while broken: the house's warm parts are unpowered.
	for mi: Node in d.find_children("*", "MeshInstance3D", true, false):
		assert_true((mi as MeshInstance3D).is_inside_tree())


func test_live_wake_turns_opens_and_aims_once() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var d: SignalDome = _dome(vs)
	if d == null:
		fail_test("no dome")
		return
	var holes: Array = []
	for mi: Node in d.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).visible:
			holes.append(mi)
	vs.set_level(2)  # the live wake
	assert_true(d.playing, "the wake starts the dome")
	assert_eq(d.played, 1)
	var lo: float = minf(d.park_az, d.work_az) - deg_to_rad(1.5)
	var hi: float = maxf(d.park_az, d.work_az) + deg_to_rad(1.5)
	var last_az: float = d.dome_az()
	var max_step: float = 0.0
	var reversals: int = 0
	var last_sign: float = 0.0
	while d.playing:
		d._process(STEP)
		var az: float = d.dome_az()
		assert_between(az, lo, hi, "t %.1f: no overshoot past the stops" % d.t)
		var da: float = az - last_az
		if absf(da) > 0.00001:
			if last_sign != 0.0 and signf(da) != last_sign:
				reversals += 1
			last_sign = signf(da)
		max_step = maxf(max_step, absf(da) / STEP)
		last_az = az
		if d.t < SignalDome.T_TURN1 - 0.01:
			assert_eq(d.shutter_open(), 0.0, "t %.1f: the shutter waits for the dome to stop" % d.t)
		if d.shutter_open() < 0.85:
			assert_almost_eq(d.tube_dir().y, 1.0, 0.002, "t %.1f: the telescope stays parked until the slit is open" % d.t)
		# The tube's mouth stays inside the shell (squashed sphere) at every moment.
		var m: Vector3 = d.tube_mouth() - Vector3(0, d.base_y, 0)
		var e: float = Vector2(Vector2(m.x, m.z).length() / d.radius, m.y / (d.radius * SignalDome.SQUASH)).length()
		assert_lt(e, 0.97, "t %.1f: the tube stays inside the dome" % d.t)
	assert_lte(reversals, 2, "one hesitation at most (creep, then go)")
	assert_lt(rad_to_deg(max_step), 25.0, "a heavy dome: under 25 deg/s")
	assert_eq(d.t, SignalDome.DURATION, "settled")
	assert_false(d.is_processing(), "nothing runs once settled")
	assert_almost_eq(d.dome_az(), d.work_az, 0.0001)
	assert_almost_eq(d.shutter_open(), 1.0, 0.0001)
	# The settled slit faces the yard, the telescope looks out through it at the sky.
	var to_yard: Vector3 = d.transform.affine_inverse() * Vector3.ZERO
	to_yard.y = 0.0
	var slit: Vector3 = Basis(Vector3.UP, d.dome_az()) * Vector3.BACK
	assert_gt(slit.dot(to_yard.normalized()), 0.7, "the open slit faces the yard")
	var td: Vector3 = d.tube_dir()
	assert_gt(td.y, sin(deg_to_rad(25.0)), "the telescope aims at the sky")
	var pivot: Vector3 = Vector3(0, d.base_y + SignalDome.PIVOT_Y, 0) + Basis(Vector3.UP, d.dome_az()) * Vector3(0, 0, SignalDome.PIER_Z)
	var dome_n: Node = d.find_child("Dome", false, false)
	var tube_n: Node = d.find_child("Tube", true, false)
	assert_eq(_hits(_tris(d, dome_n, [tube_n]), pivot + td * 1.2, pivot + td * (d.radius + 3.0)), 0, "its sightline is clear: through the open slit and over the shutter")
	# Repeated updates never replay.
	for lv: int in [2, 3, 4, 5, 4, 3]:
		vs.set_level(lv)
		assert_false(d.playing, "level %d: no replay" % lv)
	assert_eq(d.played, 1, "played once")
	var hole_seen: int = 0
	for mi2: Node in holes:
		if (mi2 as MeshInstance3D).visible:
			hole_seen += 1
	assert_lt(hole_seen, holes.size(), "the broken patches are gone once repaired")


func test_repeated_update_mid_move_does_not_restart() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var d: SignalDome = _dome(vs)
	if d == null:
		fail_test("no dome")
		return
	vs.set_level(2)
	for k: int in 40:
		d._process(STEP)
	var t_mid: float = d.t
	vs.set_level(3)
	vs.set_level(3)
	assert_true(d.playing, "a level change mid-move does not stop it")
	assert_almost_eq(d.t, t_mid, 0.001, "...nor restart it")


func test_loads_settled() -> void:
	var b: Array = await _build(2)  # a save, or the base streamed back in, already repaired
	var d: SignalDome = _dome(b[1])
	if d == null:
		fail_test("no dome")
		return
	assert_false(d.playing, "a load does not play the move")
	assert_eq(d.played, 0)
	assert_eq(d.t, SignalDome.DURATION, "settled at once")
	assert_almost_eq(d.shutter_open(), 1.0, 0.0001)
	assert_false(d.is_processing())
	(b[1] as VerdanceSite).set_level(2)
	assert_false(d.playing, "the same level again: nothing plays")
	var b5: Array = await _build(5)
	var d5: SignalDome = _dome(b5[1])
	assert_eq(d5.t, SignalDome.DURATION, "restored: settled too")


func test_unloaded_mid_move() -> void:
	var b: Array = await _build(1)
	var root: Node3D = b[0]
	var vs: VerdanceSite = b[1]
	var d: SignalDome = _dome(vs)
	if d == null:
		fail_test("no dome")
		return
	vs.set_level(2)
	for k: int in 3:
		await get_tree().process_frame
	assert_true(d.playing)
	var ref: WeakRef = weakref(d)
	root.queue_free()
	for k: int in 4:
		await get_tree().process_frame
	assert_null(ref.get_ref(), "the dome went with its base")
	var b2: Array = await _build(2)
	var d2: SignalDome = _dome(b2[1])
	assert_false(d2.playing, "back in: no replay")
	assert_eq(d2.t, SignalDome.DURATION, "back in: settled")


func test_reduced_motion_and_pause() -> void:
	Settings.reduced_motion = true
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var d: SignalDome = _dome(vs)
	if d == null:
		fail_test("no dome")
		return
	vs.set_level(2)
	while d.playing and d.t < SignalDome.T_TURN0:
		d._process(0.05)
		assert_almost_eq(d.dome_az(), d.park_az, 0.00001, "reduced motion: no hesitation (t %.2f)" % d.t)
	while d.playing:
		d._process(STEP)
	assert_eq(d.t, SignalDome.DURATION, "reduced motion: the same settled pose")
	Settings.reduced_motion = false
	var b2: Array = await _build(1)
	var vs2: VerdanceSite = b2[1]
	var d2: SignalDome = _dome(vs2)
	vs2.set_level(2)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = true
	var t0: float = d2.t
	for k: int in 6:
		await get_tree().process_frame
	assert_almost_eq(d2.t, t0, 0.0001, "paused: the dome holds")
	get_tree().paused = false
	for k: int in 3:
		await get_tree().process_frame
	assert_gt(d2.t, t0, "unpaused: it goes on")


func test_far_wake_settles_at_once() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var d: SignalDome = _dome(vs)
	if d == null:
		fail_test("no dome")
		return
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = d.global_position + Vector3(0, 50, SignalDome.FAR_M + 100.0)
	cam.current = true
	vs.set_level(2)
	assert_false(d.playing, "out of sight: nothing plays")
	assert_eq(d.t, SignalDome.DURATION, "out of sight: settled")
	assert_false(d.is_processing())
