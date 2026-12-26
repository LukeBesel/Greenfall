extends GutTest
## [planets] One robot per later planet (docs/ROBOTS_LATER_PLANETS.md): data/robots.json "planet",
## robots/kinds/planet_robots.gd (PlanetRobots), the workbench gate (Fleet, BenchBots, the Locker,
## the Fabricator) and the procedural bodies in robots/kinds/ built through RobotVisual.

const LOOKS: Array[String] = ["salvage", "restored", "modern", "hover"]

var _planet: String
var _flags: Dictionary


func before_each() -> void:
	_planet = PlanetCfg.current
	_flags = GameState.flags.duplicate(true)
	PlanetCfg.current = "verdance"


func after_each() -> void:
	PlanetCfg.current = _planet
	GameState.flags = _flags


## Every specialist with a later planet body in data/robots.json.
func _later_planet_types() -> Array[String]:
	var out: Array[String] = []
	for id: String in Economy.robot_order:
		if PlanetRobots.planet_of(id) not in ["", "verdance"]:
			out.append(id)
	return out


func _method_names(s: Script) -> Array[String]:
	var out: Array[String] = []
	for m: Dictionary in s.get_script_method_list():
		out.append(str(m["name"]))
	return out


# --- Data and registry -----------------------------------------------------------------------

func test_the_four_planet_robots_are_in_the_data() -> void:
	var types: Array[String] = _later_planet_types()
	for t: String in ["frost_plow", "sand_sifter", "dredger", "scrap_cutter"]:
		assert_true(t in types, "%s names its planet in data/robots.json" % t)
	assert_eq(PlanetRobots.planet_of("frost_plow"), "rime")
	assert_eq(PlanetRobots.planet_of("sand_sifter"), "ochre")
	assert_eq(PlanetRobots.planet_of("dredger"), "tidewell")
	assert_eq(PlanetRobots.planet_of("scrap_cutter"), "anvil")
	assert_eq(PlanetRobots.planet_of("scoopie"), "", "Verdance's crew is built on every planet")
	assert_false(PlanetRobots.KEEPER in Economy.robot_order, "the Keeper is not a workbench type")


func test_every_planet_robot_has_a_profile_a_body_and_a_real_planet() -> void:
	var planets: Array[String] = PlanetCfg.ids(true)
	for t: String in _later_planet_types() + [PlanetRobots.KEEPER]:
		assert_true(SphereRobotKinds.PROFILES.has(t), "%s has its own movement profile" % t)
		assert_true(PlanetRobots.BODIES.has(t), "%s is in PlanetRobots.BODIES" % t)
		var path: String = str(PlanetRobots.BODIES.get(t, ""))
		assert_true(ResourceLoader.exists(path), "%s body script %s exists" % [t, path])
		var s: Script = PlanetRobots.body(t)
		assert_not_null(s, "%s body script loads" % t)
		if s != null:
			var names: Array[String] = _method_names(s)
			assert_true("build" in names, "%s body has build()" % t)
			assert_true("animate" in names, "%s body has animate()" % t)
		if t != PlanetRobots.KEEPER:
			var p: String = PlanetRobots.planet_of(t)
			assert_true(p in planets, "%s is made for %s, a planet in data/planets.json" % [t, p])
			assert_true(t in PlanetRobots.types_for(p), "types_for(%s) lists %s" % [p, t])
	assert_true(PlanetRobots.floats("dredger"), "the Dredger floats")
	assert_false(PlanetRobots.floats("frost_plow"))


func test_allowed_here() -> void:
	for t: String in _later_planet_types():
		var p: String = PlanetRobots.planet_of(t)
		assert_false(PlanetRobots.allowed_here(t), "%s is not built on Verdance" % t)
		assert_false(PlanetRobots.allowed_here(t, 0, "verdance"))
		assert_true(PlanetRobots.allowed_here(t, 0, p), "%s is built on %s" % [t, p])
		assert_true(PlanetRobots.allowed_here(t, 1), "%s stays on the bench once you own one" % t)
		for other: String in PlanetCfg.ids():
			if other != p:
				assert_false(PlanetRobots.allowed_here(t, 0, other), "%s is not built on %s" % [t, other])
		PlanetCfg.current = p
		assert_eq(PlanetRobots.here(), p)
		assert_true(PlanetRobots.allowed_here(t), "%s is built here on %s" % [t, p])
		PlanetCfg.current = "verdance"
	PlanetCfg.current = ""
	assert_eq(PlanetRobots.here(), "verdance", "Verdance before any globe is up")
	assert_false(PlanetRobots.allowed_here("frost_plow"))
	for t: String in ["scoopie", "haulbug", "skimmer"]:
		assert_true(PlanetRobots.allowed_here(t), "%s is built everywhere" % t)
		assert_true(PlanetRobots.allowed_here(t, 0, "rime"))


# --- The workbench gate ----------------------------------------------------------------------

func test_types_for_role_on_verdance_has_no_planet_robots() -> void:
	var types: Array[String] = _later_planet_types()
	for role: String in ["clean", "skim", "haul"]:
		for t: String in Fleet.types_for_role(role):
			assert_false(t in types, "%s is not a %s robot on Verdance" % [t, role])
	assert_true("scoopie" in Fleet.types_for_role("clean"))
	PlanetCfg.current = "rime"
	assert_true("frost_plow" in Fleet.types_for_role("clean"), "Rime's workbench builds the Frost Plow")
	assert_false("sand_sifter" in Fleet.types_for_role("clean"), "but not Ochre's Sand Sifter")
	PlanetCfg.current = "tidewell"
	assert_true("dredger" in Fleet.types_for_role("skim"))


func test_bench_rows_on_verdance_hold_no_planet_robot() -> void:
	var f := Fleet.new()
	add_child_autofree(f)
	var types: Array[String] = _later_planet_types()
	for r: Dictionary in BenchBots.rows(f, Callable()):
		var id: String = str(r.get("id", ""))
		for t: String in types:
			assert_false(id.ends_with("_" + t), "row %s on Verdance names another planet's robot" % id)
	assert_false(BenchBots.rows(f, Callable()).filter(func(r: Dictionary) -> bool: return str(r["id"]) == "build_scoopie").is_empty())
	PlanetCfg.current = "rime"
	var ids: Array = BenchBots.rows(f, Callable()).map(func(r: Dictionary) -> String: return str(r["id"]))
	assert_true("build_frost_plow" in ids, "Rime's bench offers the Frost Plow")
	assert_false("build_sand_sifter" in ids, "but not the Sand Sifter")


func test_build_block_reason_names_the_planet() -> void:
	var f := Fleet.new()
	add_child_autofree(f)
	var why: String = f.build_block_reason("frost_plow")
	assert_string_contains(why, "Rime", "on Verdance: \"Built on Rime\"")
	assert_false(f.can_build("frost_plow"), "the Frost Plow can't be built on Verdance")
	assert_false(f.build_block_reason("scrap_cutter").is_empty())
	PlanetCfg.current = "rime"
	assert_false(f.build_block_reason("frost_plow").contains("Rime"), "on Rime it is not blocked for its planet")


func test_locker_and_fabricator_leave_planet_robots_out() -> void:
	var f := Fleet.new()
	add_child_autofree(f)
	var types: Array[String] = _later_planet_types()
	var locker: Array[String] = LockerEditors.bot_types(f)
	assert_eq(locker.filter(func(t: String) -> bool: return t in types), [], "the Locker on Verdance lists no planet robot")
	if not DevHooks.has("fabricator"):
		var fab: Array[String] = BotFabricator.types()
		assert_eq(fab.filter(func(t: String) -> bool: return t in types), [], "the Fabricator on Verdance builds no planet robot")
	PlanetCfg.current = "rime"
	assert_true("frost_plow" in LockerEditors.bot_types(f), "Rime's Locker has the Frost Plow")
	assert_false("dredger" in LockerEditors.bot_types(f))


# --- Bodies ----------------------------------------------------------------------------------

func test_every_planet_body_builds_and_animates_in_every_look() -> void:
	for t: String in _later_planet_types() + [PlanetRobots.KEEPER]:
		if PlanetRobots.body(t) == null:
			fail_test("%s has no body script" % t)
			continue
		for look: String in LOOKS:
			var v := RobotVisual.new()
			add_child(v)
			v.build(t, look)
			assert_not_null(v._body, "%s/%s has a body" % [t, look])
			if v._body != null:
				var meshes: Array[Node] = v._body.find_children("*", "MeshInstance3D", true, false)
				assert_gt(meshes.size(), 0, "%s/%s body has meshes" % [t, look])
			assert_eq(v.floats, PlanetRobots.floats(t), "%s floats only when it should" % t)
			for i: int in 12:
				v.animate(1.2 if i < 6 else 0.0, i % 4 < 2, 1.0 / 30.0)
			for i: int in 6:
				v.animate(0.0, false, 0.25)
			remove_child(v)
			v.free()


func test_rebuild_to_a_verdance_type_drops_the_body_script() -> void:
	if PlanetRobots.body("frost_plow") == null:
		fail_test("the Frost Plow body is missing")
		return
	var v := RobotVisual.new()
	add_child(v)
	v.build("frost_plow", "restored")
	assert_not_null(v._kind)
	v.build("scoopie", "restored")
	assert_null(v._kind, "a Scoopie is built from RobotVisual's own models")
	v.animate(1.0, true, 0.05)
	remove_child(v)
	v.free()
	await wait_process_frames(1)  # the Frost Plow's nodes were queue_freed by the rebuild


## Budget: a later planet's robot costs well under a Verdance worker's near budget
## (tests/test_worker_visual.gd: under 15000 triangles and 50 draws).
func test_every_planet_body_stays_in_budget() -> void:
	for t: String in _later_planet_types() + [PlanetRobots.KEEPER]:
		for look: String in LOOKS:
			var v := RobotVisual.new()
			add_child(v)
			v.build(t, look)
			var tris: int = 0
			var meshes: int = 0
			for n: Node in v.find_children("*", "MeshInstance3D", true, false):
				var mi: MeshInstance3D = n
				if mi.mesh == null:
					continue
				meshes += 1
				for s: int in mi.mesh.get_surface_count():
					var a: Array = mi.mesh.surface_get_arrays(s)
					var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
					tris += (idx.size() if idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			gut.p("[budget] %s %s: %d triangles, %d meshes" % [t, look, tris, meshes])
			assert_lt(tris, 9000, "%s/%s under 9000 triangles" % [t, look])
			assert_lt(meshes, 50, "%s/%s under 50 meshes" % [t, look])
			remove_child(v)
			v.free()


func test_keeper_post_stands_on_the_planet_normal_and_animates() -> void:
	var root := Node3D.new()
	add_child(root)
	var up := Vector3(0.3, 0.9, -0.2).normalized()
	var k: KeeperPost = KeeperPost.place(root, up * 300.0, up, Vector3(1, 0, 0), "restored")
	assert_not_null(k.visual, "a Keeper visual")
	assert_true(k.visual._kind != null, "built from the keeper body script")
	assert_almost_eq(k.global_transform.basis.y.normalized().dot(up), 1.0, 0.001, "stands on the normal")
	assert_almost_eq(k.global_transform.basis.z.dot(up), 0.0, 0.001, "faces along the ground")
	for i: int in 40:
		k._process(0.1)
	assert_true(k.visual._body.transform.is_finite(), "animates without blowing up")
	remove_child(root)
	root.free()


# --- Expressions (the family face's eyes) ------------------------------------------------------

func _face_bot(t: String = "frost_plow") -> RobotVisual:
	var v := RobotVisual.new()
	add_child(v)
	v.build(t, "restored")
	v._blink_phase = 2.0  # its own blinks fall clear of the checks below
	return v


func _run_face(v: RobotVisual, secs: float, working: bool = false, dt: float = 0.05) -> void:
	for i: int in int(ceil(secs / dt)):
		v.animate(0.0, working, dt)


func _eye_mesh_is(v: RobotVisual, ex: String) -> bool:
	for e: MeshInstance3D in v.get_meta("face_eyes", []):
		if e.mesh != (e.get_meta("shapes") as Dictionary)[ex]:
			return false
	return true


func test_family_face_eyes_follow_nod_work_and_rest() -> void:
	if PlanetRobots.body("frost_plow") == null:
		fail_test("the Frost Plow body is missing")
		return
	var v: RobotVisual = _face_bot()
	var eyes: Array = v.get_meta("face_eyes", [])
	assert_eq(eyes.size(), 2, "the face keeps its two eyes on the robot")
	for ex: String in PlanetRobots.EXPRESSIONS:
		assert_true((eyes[0].get_meta("shapes") as Dictionary).has(ex), "a %s shape is built" % ex)
	var shapes: Dictionary = eyes[0].get_meta("shapes")
	assert_ne(shapes["happy"], shapes["open"], "happy is its own shape")
	assert_ne(shapes["sleepy"], shapes["focus"], "sleepy is its own shape")
	_run_face(v, 1.0)
	assert_eq(PlanetRobots.expression(v), "open", "awake and idle: open eyes")
	assert_true(_eye_mesh_is(v, "open"))
	# A nod (a job done, a hello): happy for about HAPPY_S, then open again.
	v.nod()
	v.animate(0.0, false, 1.0 / 60.0)
	assert_lt(v._eye.scale.y, 0.5, "the change rides on a blink")
	_run_face(v, 0.2)
	assert_eq(PlanetRobots.expression(v), "happy", "a nod shows happy eyes")
	assert_gt(v._eye.scale.y, 0.9, "and the eyes open on the new shape")
	assert_true(_eye_mesh_is(v, "happy"), "the eye meshes are swapped")
	_run_face(v, PlanetRobots.HAPPY_S + PlanetRobots.SWITCH_S + 0.2)
	assert_eq(PlanetRobots.expression(v), "open", "and they open again")
	# Work: focus.
	_run_face(v, 0.6, true)
	assert_eq(PlanetRobots.expression(v), "focus", "at work: focused eyes")
	assert_true(_eye_mesh_is(v, "focus"))
	_run_face(v, 0.6)
	assert_eq(PlanetRobots.expression(v), "open")
	# Rest: sleepy, the lids drawn by the shape, and it still blinks.
	v.mood = RobotVisual.MOOD_REST
	_run_face(v, 4.0)
	assert_gt(v._rest, 0.9, "settled")
	assert_eq(PlanetRobots.expression(v), "sleepy", "resting: sleepy eyes")
	assert_true(_eye_mesh_is(v, "sleepy"))
	var lo: float = 9.0
	var hi: float = 0.0
	for i: int in 100:
		v.animate(0.0, false, 0.05)
		lo = minf(lo, v._eye.scale.y)
		hi = maxf(hi, v._eye.scale.y)
	assert_lt(lo, hi * 0.5, "it still blinks (eye scale %.2f..%.2f)" % [lo, hi])
	v.mood = RobotVisual.MOOD_READY
	_run_face(v, 1.5)
	assert_eq(PlanetRobots.expression(v), "open", "awake again: open eyes")
	assert_true(_eye_mesh_is(v, "open"))
	for e: MeshInstance3D in eyes:
		assert_almost_eq(e.scale.y, 1.0, 0.001, "no lid scale left on an open eye")
	# express() by hand, held against the automatic choice.
	assert_true(PlanetRobots.express(v, "happy", 1.0))
	_run_face(v, 0.5, true)
	assert_eq(PlanetRobots.expression(v), "happy", "a held expression stays")
	_run_face(v, 1.0, true)
	assert_eq(PlanetRobots.expression(v), "focus", "then the robot's own state takes over")
	assert_false(PlanetRobots.express(v, "grumpy"), "an unknown expression changes nothing")
	remove_child(v)
	v.free()


func test_family_face_eyes_look_with_the_head() -> void:
	if PlanetRobots.body("frost_plow") == null:
		fail_test("the Frost Plow body is missing")
		return
	var v: RobotVisual = _face_bot()
	var eye: Node3D = (v.get_meta("face_eyes")[0] as Node3D).get_parent()
	v.attend = v.global_position + Vector3(-7.0, 1.0, -6.0)  # off to its left (it faces -Z), too far for a hello
	_run_face(v, 1.5)
	assert_gt(v._head_yaw, 0.3, "the head turns to it")
	assert_gt(eye.rotation.y, 0.02, "the eyes turn a little further the same way")
	assert_lte(absf(eye.rotation.y), PlanetRobots.LOOK_MAX + 0.001, "only a few mm on the visor")
	assert_eq(PlanetRobots.expression(v), "open", "a look from afar is not a hello")
	remove_child(v)
	v.free()


func test_a_robot_without_the_family_face_is_untouched() -> void:
	# An old-style robot: round eyes, no family face.
	var v := RobotVisual.new()
	add_child(v)
	v._body = Node3D.new()
	v.add_child(v._body)
	v._head = v._node(v._body, Vector3(0, 0.5, 0))
	v._round_eye(v._head, Vector3(0, 0, -0.1), 0.05, Color(1.0, 0.6, 0.2), Mats.metal("steel"))
	var before: Array = []
	for n: Node in v._eye.get_children():
		before.append((n as MeshInstance3D).mesh)
	assert_false(PlanetRobots.express(v, "happy"), "no face: express() does nothing")
	assert_eq(PlanetRobots.expression(v), "", "no face: no expression")
	v.nod()
	v.mood = RobotVisual.MOOD_REST
	_run_face(v, 3.0)
	var after: Array = []
	for n: Node in v._eye.get_children():
		after.append((n as MeshInstance3D).mesh)
	assert_eq(after, before, "its eye meshes are its own")
	assert_eq(v._eye.rotation, Vector3.ZERO, "its eye does not move")
	assert_false(v.has_meta("face_eyes"))
	remove_child(v)
	v.free()


func test_rebuild_drops_a_stale_face() -> void:
	if PlanetRobots.body("frost_plow") == null:
		fail_test("the Frost Plow body is missing")
		return
	var v: RobotVisual = _face_bot()
	var old: Array = v.get_meta("face_eyes")
	v.build("sand_sifter" if PlanetRobots.body("sand_sifter") != null else "frost_plow", "modern")
	_run_face(v, 0.2)
	for e: Variant in v.get_meta("face_eyes", []):
		assert_false(old.has(e), "the new body's eyes, not the old ones")
		assert_true(v.is_ancestor_of(e as Node))
	remove_child(v)
	v.free()
	await wait_process_frames(1)


# --- Far view (robots/kinds/far_proxy.gd) -------------------------------------------------------

## Every procedural body (the planet robots, the Keeper and any Verdance type rebuilt in the family
## look) has one cheap far mesh from RobotVisual.FAR_M on, like the workers: under 1500 triangles,
## one draw plus at most the eye dots, and every near mesh ends at FAR_M.
func _far_types() -> Array[String]:
	var out: Array[String] = []
	for t: String in PlanetRobots.BODIES:
		if PlanetRobots.body(t) != null:
			out.append(t)
	return out


func _tris_of(m: Mesh) -> int:
	var tris: int = 0
	for s: int in m.get_surface_count():
		var a: Array = m.surface_get_arrays(s)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		tris += (idx.size() if idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return tris


func test_every_procedural_body_has_a_cheap_far_mesh() -> void:
	assert_gt(_far_types().size(), 4, "the planet robots and the Keeper have body scripts")
	for t: String in _far_types():
		for look: String in LOOKS:
			var v := RobotVisual.new()
			add_child(v)
			v.build(t, look)
			assert_not_null(v._far, "%s/%s has a far mesh" % [t, look])
			if v._far == null:
				remove_child(v)
				v.free()
				continue
			var far: int = _tris_of(v._far.mesh)
			var near: int = 0
			for mi: MeshInstance3D in v._near:
				if mi.mesh != null:
					near += _tris_of(mi.mesh)
			gut.p("[far] %s %s: near %d triangles in %d meshes, far %d triangles in %d surfaces" % [t, look, near, v._near.size(), far, v._far.mesh.get_surface_count()])
			assert_lt(far, 1500, "%s/%s far mesh under 1500 triangles (%d)" % [t, look, far])
			assert_gt(far, 100, "%s/%s far mesh is a robot, not a dot (%d)" % [t, look, far])
			assert_lte(v._far.mesh.get_surface_count(), 2, "%s/%s far: one draw plus the eye dots" % [t, look])
			assert_eq(v._far.visibility_range_begin, RobotVisual.FAR_M, "%s/%s far mesh begins at FAR_M" % [t, look])
			assert_eq(v._far.get_parent(), v, "%s/%s far mesh hangs on the visual" % [t, look])
			var bb: AABB = v._far.mesh.get_aabb()
			assert_between(bb.end.y, 0.4, 2.4, "%s/%s far mesh is robot-sized (top %.2f)" % [t, look, bb.end.y])
			var count: int = 0
			for n: Node in v._body.find_children("*", "GeometryInstance3D", true, false):
				var gi: GeometryInstance3D = n
				count += 1
				assert_true(gi.visibility_range_end > 0.0 and gi.visibility_range_end <= RobotVisual.FAR_M,
					"%s/%s near %s %s ends at FAR_M (%.1f)" % [t, look, gi.get_class(), gi.name, gi.visibility_range_end])
			assert_gt(count, 0)
			for mi2: MeshInstance3D in v._near:
				assert_true(v._body.is_ancestor_of(mi2), "%s/%s near list holds body meshes only" % [t, look])
			remove_child(v)
			v.free()


func test_far_mesh_keeps_the_paint_and_the_eyes() -> void:
	for t: String in _far_types():
		var v := RobotVisual.new()
		add_child(v)
		v.build(t, "restored")
		var cols: PackedColorArray = v._far.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		# The head's shell colour and the colour of the biggest painted part both show far away.
		var want: Array[Color] = []
		if v._head != null:
			for n: Node in v._head.get_children():
				if n is MeshInstance3D:
					want.append(RobotFarProxy._look_of(RobotFarProxy._mat_of(n as MeshInstance3D, 0)).get("col", Color.BLACK))
					break
		var big: float = 0.0
		var big_col := Color.BLACK
		for mi: MeshInstance3D in v._near:
			var lk: Dictionary = RobotFarProxy._look_of(RobotFarProxy._mat_of(mi, 0))
			var vol: float = mi.get_aabb().size.x * mi.get_aabb().size.y * mi.get_aabb().size.z
			if str(lk["kind"]) == "paint" and vol > big:
				big = vol
				big_col = lk["col"]
		want.append(big_col)
		# The Skimmer's far mesh is the art team's, painted in the clean role colour: a mended hull's
		# rust shifts the near one a little.
		var near_enough: float = 0.22 if t == "skimmer" else 0.03
		for w: Color in want:
			var found: bool = false
			for c: Color in cols:
				if absf(c.r - w.r) + absf(c.g - w.g) + absf(c.b - w.b) < near_enough:
					found = true
					break
			assert_true(found, "%s far mesh keeps the colour %s" % [t, w])
		if v._eye_mat != null:
			assert_eq(v._far.mesh.get_surface_count(), 2, "%s far mesh has eye dots" % t)
			assert_eq(v._far.get_surface_override_material(1), v._eye_mat, "%s eye dots glow in the robot's own eye material" % t)
		remove_child(v)
		v.free()


func test_verdance_workers_keep_their_own_far_mesh() -> void:
	var v := RobotVisual.new()
	add_child(v)
	v.build("scoopie", "restored")
	assert_not_null(v._far)
	assert_eq(v._far.mesh, RobotVisual._wparts["sc_far"], "the Scoopie's Blender far mesh, not a proxy")
	remove_child(v)
	v.free()


func test_finder_uses_a_worker_body_and_is_available_on_each_planet() -> void:
	assert_eq(PlanetRobots.planet_of("finder"), "")
	for planet: String in PlanetCfg.ids():
		assert_true(PlanetRobots.allowed_here("finder", 0, planet))
	assert_true(SphereRobotKinds.PROFILES.has("finder"))
	for look in ["salvage", "restored", "modern", "hover"]:
		var v := RobotVisual.new()
		add_child_autofree(v)
		v.build("finder", look)
		assert_gt(v.find_children("*", "MeshInstance3D", true, false).size(), 5)
