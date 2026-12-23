extends GutTest
## Follow the visual tools through a complete shift without advancing any job simulation.

const DT := 1.0 / 30.0
const BOATS := {"skimmer": "sk", "dredger": "dr"}
var _reduced: bool
var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}
	_reduced = Settings.reduced_motion
	Settings.reduced_motion = false


func after_each() -> void:
	GameState.flags = _flags
	Settings.reduced_motion = _reduced


func _bot(kind: String, look: String = "restored", theme: String = "") -> RobotVisual:
	var v := RobotVisual.new()
	add_child_autofree(v)
	v.build(kind, look, theme)
	v._seed = 0.0
	return v


func test_water_tools_drop_exactly_one_catch_into_their_own_moving_hold() -> void:
	for kind: String in BOATS:
		var v := _bot(kind)
		var rig: Dictionary = v.get_meta(BOATS[kind])
		var cargo: MeshInstance3D = rig["catch"]
		assert_eq(v.find_children("WetSalvage", "MeshInstance3D", true, false).size(), 1)
		assert_eq(cargo.get_parent(), v._body)
		assert_false(cargo.visible)
		var carry_height := -1.0
		var falling := false
		for i: int in 190:
			v.animate(0.2, true, DT)
			if cargo.visible:
				if float(cargo.get("_age")) < 0.0:
					carry_height = maxf(carry_height, cargo.position.y)
				else:
					falling = true
			elif falling:
				break
		assert_gt(carry_height, v.hopper_point.y + 0.05, kind)
		assert_true(falling, kind)
		assert_false(cargo.visible, kind)
		assert_lt(cargo.position.distance_to(v.hopper_point), 0.035, kind)


func test_work_interruption_and_reduced_motion_cancel_the_tumble() -> void:
	for kind: String in BOATS:
		var v := _bot(kind)
		var cargo: MeshInstance3D = v.get_meta(BOATS[kind])["catch"]
		for i: int in 56:
			v.animate(0.0, true, DT)
		assert_true(cargo.visible, kind)
		v.animate(0.0, false, DT)
		assert_false(cargo.visible, kind)
		Settings.reduced_motion = true
		# After both tools have opened, before the faster boat starts its next sweep.
		for i: int in 150:
			v.animate(0.0, true, DT)
		assert_false(cargo.visible, kind)
		assert_lt(float(cargo.get("_age")), 0.0, kind)
		Settings.reduced_motion = false


func test_sifter_painted_ribs_and_hull_react_to_the_same_drum_speed() -> void:
	var v := _bot("sand_sifter")
	var b := v._body
	var drum: Node3D = b.get_meta("sf_drum")
	var cage := drum.get_node("SieveCage") as MeshInstance3D
	assert_eq(cage.mesh.get_surface_count(), 1)
	assert_true((cage.material_override as StandardMaterial3D).vertex_color_use_as_albedo)
	var colors: PackedColorArray = cage.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	assert_gt(colors.size(), colors.count(colors[0]))
	v.animate(0.0, true, DT)
	assert_lt(b.rotation.z, -0.02)
	for i: int in 75:
		v.animate(0.0, true, DT)
	assert_gt(float(b.get_meta("sf_rate")), 1.8)
	assert_true(b.get_meta("sf_trickles")[0].visible)
	v.animate(0.0, false, DT)
	assert_gt(b.rotation.z, 0.02)
	Settings.reduced_motion = true
	v.animate(0.0, false, DT)
	assert_almost_eq(b.rotation.z, 0.0, 0.001)


func test_plow_heats_and_sheds_ice_but_keeps_steady_lights_in_reduced_motion() -> void:
	var v := _bot("frost_plow")
	var heat: StandardMaterial3D = v.get_meta("fp_heat")
	var blade: Node3D = v.get_meta("fp_blade")
	var chips: Array = v.get_meta("fp_chips")
	assert_eq(heat.emission_energy_multiplier, 0.0)
	var height := -1.0
	for i: int in 60:
		v.animate(0.4, true, DT)
		for flake: Node3D in chips:
			if flake.visible:
				height = maxf(height, flake.position.y)
	assert_gt(height, 0.04)
	assert_gt(heat.emission_energy_multiplier, 0.65)
	assert_lt(blade.rotation.x, 0.0)
	Settings.reduced_motion = true
	v.animate(0.4, true, DT)
	for flake: Node3D in chips:
		assert_false(flake.visible)
	assert_almost_eq(heat.emission_energy_multiplier, 0.9, 0.001)
	for i: int in 35:
		v.animate(0.0, false, DT)
	assert_gt(blade.rotation.x, 0.1)
	assert_eq(heat.emission_energy_multiplier, 0.0)


func test_scrap_cutter_has_a_steady_contact_light_without_sparks_in_reduced_motion() -> void:
	var v := _bot("scrap_cutter")
	var rig: Dictionary = v.get_meta("sc")
	for i: int in 90:
		v.animate(0.0, true, DT)
	assert_gt(float(rig["spin"]), 16.0)
	assert_true(rig["hot"].visible)
	Settings.reduced_motion = true
	v.animate(0.0, true, DT)
	assert_almost_eq(rig["hot"].scale.x, 0.9, 0.001)
	for spark: MeshInstance3D in rig["sparks"]:
		assert_false(spark.visible)
	v.animate(0.0, false, DT)
	assert_false(rig["hot"].visible)
	assert_gt(float(rig["spin"]), 0.0, "the wheel coasts after work stops")


func test_themed_specialists_keep_the_planet_robot_budgets() -> void:
	GameState.flags = {"locker_owned": true, "skins_unlocked": ["bolt"]}
	for kind: String in ["skimmer", "dredger", "sand_sifter", "frost_plow", "scrap_cutter"]:
		var v := _bot(kind, "salvage", "bolt")
		var faces := 0
		var count := 0
		for n: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
			if n.mesh != null:
				faces += n.mesh.get_faces().size() / 3
				count += 1
		# (22 Dec: the Skimmer wears the approved crew fittings; the cap in robots/near_crew.gd counts it.)
		assert_lt(faces, 12000 if kind == "skimmer" else 9000, kind)
		assert_lt(count, 50, kind)
		assert_lt(v._far.mesh.get_faces().size() / 3, 1500, kind)
		assert_lte(v._far.mesh.get_surface_count(), 2, kind)
