extends GutTest
## The job robots' own bodies and the Skimmer's fittings (assets/helpers), and how a boat floats.

const LOOKS: Array[String] = ["salvage", "restored", "modern", "hover"]
const Skimmer := preload("res://robots/kinds/skimmer.gd")


func _bot(kind: String, look: String) -> RobotVisual:
	var v := RobotVisual.new()
	add_child_autofree(v)
	v.build(kind, look)
	return v


## A part under its own name, or the one its level wears in its place (`<part>_<look>`).
func _part(v: RobotVisual, part: String) -> MeshInstance3D:
	part = v._part_at(part)
	for n: Node in v.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).mesh == RobotVisual._wparts[part]:
			return n
	return null


func test_each_job_has_its_own_shell() -> void:
	for look: String in LOOKS:
		for row: Array in [["scoopie", "sc_body"], ["seedling", "sc_body_seedling"], ["finder", "sc_body_finder"],
				["multibot", "sc_body_multibot"], ["drip", "sc_body_drip_" + look], ["haulbug", "hb_body"]]:
			var v := _bot(row[0], look)
			assert_not_null(_part(v, row[1]), "%s/%s wears %s" % [row[0], look, row[1]])
			if row[1] != "sc_body":
				assert_null(_part(v, "sc_body"), "and no second shell")
			assert_eq(_part(v, "sc_guard") != null, row[0] == "scoopie", "the head guard is the Scoopie's")


## Every crew part draws with the one atlas: the same three pictures, once in memory.
func test_the_whole_crew_shares_one_atlas() -> void:
	var maps: Dictionary = {}
	RobotVisual._load_wparts()
	for part: String in RobotVisual._wparts:
		var mesh: Mesh = RobotVisual._wparts[part]
		for s: int in mesh.get_surface_count():
			var m := mesh.surface_get_material(s) as BaseMaterial3D
			if m != null and m.resource_name == "Forge":
				maps[[m.albedo_texture.resource_path, m.normal_texture.resource_path, m.roughness_texture.resource_path]] = part
	assert_eq(maps.size(), 1, str(maps))


func test_the_hose_stays_below_the_visor() -> void:
	for look: String in ["salvage", "restored", "modern"]:
		var v := _bot("drip", look)
		var head := v._body.global_transform.affine_inverse() * v._head.global_transform.origin
		assert_lt(v.nozzle_point.y, head.y - 0.1, "%s nozzle %.2f, head %.2f" % [look, v.nozzle_point.y, head.y])


func test_the_skimmer_wears_its_fittings_near_and_far() -> void:
	for look: String in LOOKS:
		var v := _bot("skimmer", look)
		var kit: String = look if look in ["salvage", "hover"] else "restored"
		for part: String in ["sk_" + kit, "sk_head", "sk_lift", "sk_hoop"]:
			var mi := _part(v, part)
			assert_not_null(mi, "%s has %s" % [look, part])
			assert_eq(mi.visibility_range_end, RobotVisual.FAR_M)
			assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if look == "salvage":
			assert_ne(v._far.mesh, RobotVisual._wparts["sk_far_salvage"], "scrap has a far mesh of its own colours")
		else:
			assert_eq(v._far.mesh, RobotVisual._wparts["sk_far_" + kit])
		var paint := v._far.get_active_material(0) as BaseMaterial3D
		assert_true(paint.vertex_color_use_as_albedo, "in its own colours, not white")
		assert_eq(v._far.get_active_material(1), v._eye_mat, "and its own eyes")


## The wet catch goes over the deck without passing through the head.
func test_the_catch_clears_the_head() -> void:
	for look: String in LOOKS:
		var v := _bot("skimmer", look)
		var d: Dictionary = v.get_meta("sk")
		var least: float = INF
		for i: int in int(Skimmer.CYCLE_S * 60.0) * 2:
			v.animate(0.0, true, 1.0 / 60.0)
			if not (d["catch"] as Node3D).visible:
				continue
			var inv: Transform3D = v._head.global_transform.affine_inverse()
			for n: Node in (d["catch"] as Node).find_children("*", "MeshInstance3D", true, false) + [d["catch"]]:
				var mi := n as MeshInstance3D
				if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
					continue
				var p: Vector3 = inv * (mi.global_transform * mi.get_aabb().get_center())
				least = minf(least, Vector2(p.x, p.z).length() if absf(p.y) < 0.2 else INF)
		gut.p("[skim] %s: the catch passes %.0f mm from the middle of the head" % [look, least * 1000.0])
		assert_gt(least, 0.2, look)


func test_a_boat_comes_down_to_the_water_and_up_on_the_bank() -> void:
	var bot := SphereBot.new()
	add_child_autofree(bot)
	bot.add_visual("skimmer", "restored")
	SphereRobotKinds.float_on(bot, true, 0.0)
	assert_almost_eq(bot.hover, -SphereWater.BELOW_LAND - SphereRobotKinds.DRAUGHT_M, 0.001)
	SphereRobotKinds.float_on(bot, false, 0.1)
	assert_between(bot.hover, -0.27, -0.24, "it climbs the bank, it does not jump")
	for i: int in 30:
		SphereRobotKinds.float_on(bot, false, 0.1)
	assert_almost_eq(bot.hover, 0.0, 0.001)
