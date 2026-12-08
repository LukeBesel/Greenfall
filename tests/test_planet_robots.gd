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


## Every workbench type that names a planet in data/robots.json.
func _planet_types() -> Array[String]:
	var out: Array[String] = []
	for id: String in Economy.robot_order:
		if PlanetRobots.planet_of(id) != "":
			out.append(id)
	return out


func _method_names(s: Script) -> Array[String]:
	var out: Array[String] = []
	for m: Dictionary in s.get_script_method_list():
		out.append(str(m["name"]))
	return out


# --- Data and registry -----------------------------------------------------------------------

func test_the_four_planet_robots_are_in_the_data() -> void:
	var types: Array[String] = _planet_types()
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
	for t: String in _planet_types() + [PlanetRobots.KEEPER]:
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
	for t: String in _planet_types():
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
	var types: Array[String] = _planet_types()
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
	var types: Array[String] = _planet_types()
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
	var types: Array[String] = _planet_types()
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
	for t: String in _planet_types() + [PlanetRobots.KEEPER]:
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
		pending("frost_plow body not written yet")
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
	for t: String in _planet_types() + [PlanetRobots.KEEPER]:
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
