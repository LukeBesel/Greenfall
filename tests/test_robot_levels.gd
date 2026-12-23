extends GutTest
## A robot kind starts as junk and looks better with every upgrade. Its colour is its own at every
## level, until the Locker gives the whole kind another.

const LOOKS: Array[String] = ["salvage", "restored", "modern", "hover"]

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = _flags


func _robot(type_id: String, look: String) -> RobotVisual:
	var v := RobotVisual.new()
	add_child_autofree(v)
	v.build(type_id, look)
	return v


## The paint of a robot's head: the biggest painted thing in its kind's colour.
func _head_paint(v: RobotVisual) -> Material:
	return ((v._eye.get_parent() as Node3D).get_child(0) as MeshInstance3D).material_override


func _colour(m: Material) -> Color:
	return m.get_shader_parameter("paint_color") if m is ShaderMaterial else (m as StandardMaterial3D).albedo_color


func test_the_colour_of_a_kind_is_the_same_at_every_level() -> void:
	for type_id: String in Economy.robot_order:
		var first := _colour(_head_paint(_robot(type_id, "salvage")))
		for look: String in LOOKS:
			assert_eq(_colour(_head_paint(_robot(type_id, look))), first, "%s %s" % [type_id, look])


func test_every_kind_starts_as_junk_and_each_upgrade_leaves_less_wear() -> void:
	for type_id: String in Economy.robot_order:
		var cover := 0.0
		for look: String in LOOKS:
			var m := _head_paint(_robot(type_id, look))
			var now: float = m.get_shader_parameter("paint_coverage") if m is ShaderMaterial else 1.0
			if look == "salvage":
				assert_lt(now, 0.7, "%s starts rusty" % type_id)
			else:
				assert_true(now > cover or now == 1.0, "%s %s has more paint than before" % [type_id, look])
			cover = now


func test_a_locker_design_covers_the_whole_kind_and_outlives_an_upgrade() -> void:
	GameState.flags = {"locker_owned": true, "skins_unlocked": ["sprout"]}
	var fleet := Fleet.new()
	add_child_autofree(fleet)
	var old := fleet.spawn("scoopie", 0, Vector3.ZERO, 0.0, "Old")
	var other := fleet.spawn("haulbug", 0, Vector3.RIGHT, 0.0, "Other")
	var stock := _colour(_head_paint(other.visual))
	assert_true(RobotDesign.set_theme(fleet, "scoopie", "sprout"))
	var fresh := fleet.spawn("scoopie", 0, Vector3.LEFT, 0.0, "Fresh")
	var want: Color = PatchModel.VARIANTS["sprout"]["paint"]
	assert_eq(_colour(_head_paint(old.visual)), want, "the one already working")
	assert_eq(_colour(_head_paint(fresh.visual)), want, "and a new one")
	assert_eq(_colour(_head_paint(other.visual)), stock, "no other kind")
	GameState.add_currency("cubes", BigNum.from_float(1e9))
	GameState.add_currency("parts", BigNum.from_float(1e9))
	assert_true(fleet.upgrade_tier("scoopie"))
	for r: Robot in [old, fresh]:
		assert_eq(r.visual.look, "restored")
		assert_eq(_colour(_head_paint(r.visual)), want, "an upgrade never changes the colour")


func test_a_saved_robot_shows_the_level_it_was_saved_with() -> void:
	for tier: int in LOOKS.size():
		var fleet := Fleet.new()
		add_child_autofree(fleet)
		assert_eq(fleet.spawn("drip", tier, Vector3.ZERO, 0.0, "Saved").visual.look, LOOKS[tier])


func test_a_part_made_for_one_level_stands_in_at_that_level_only() -> void:
	RobotVisual._load_wparts()
	RobotVisual.load_mids()
	var own := BoxMesh.new()
	var light := BoxMesh.new()
	for part: String in ["sc_bucket_salvage", "seedling_drum_salvage"]:
		assert_false(RobotVisual._wparts.has(part), "the art now has %s: check a robot wears it, then drop this" % part)
		RobotVisual._wparts[part] = own
		RobotVisual._mids[part] = light
	var junk := _robot("seedling", "salvage")
	var mended := _robot("seedling", "restored")
	var bucket := junk._bucket.get_child(0) as MeshInstance3D
	assert_eq(bucket.mesh, own)
	assert_eq(junk._mid_parts.filter(func(p: Array) -> bool: return p[1] == "seedling_drum")[0][0].mesh, own, "a job's fitting too")
	assert_eq((mended._bucket.get_child(0) as MeshInstance3D).mesh, RobotVisual._wparts["sc_bucket"])
	junk.show_middle(true)
	assert_eq(bucket.mesh, light, "and its light version further off")
	for part: String in ["sc_bucket_salvage", "seedling_drum_salvage"]:
		RobotVisual._wparts.erase(part)
		RobotVisual._mids.erase(part)


func test_the_shop_has_a_picture_of_every_kind_at_every_level() -> void:
	var seen: Dictionary = {}
	for type_id: String in Economy.robot_order:
		for tier: int in LOOKS.size():
			var id := ItemPicture.robot(type_id, tier)
			assert_not_null(ItemPicture.texture(id), id)
			seen[id] = true
	assert_eq(seen.size(), Economy.robot_order.size() * LOOKS.size())
	assert_eq(ItemPicture._robot_of("frost_plow_hover"), ["frost_plow", "hover"])
	assert_eq(ItemPicture._robot_of("bot_bay"), [])


func test_a_robot_without_lighter_eyes_keeps_its_own() -> void:
	RobotVisual._load_wparts()
	RobotVisual.load_mids()
	for type: String in ["frost_plow", "sand_sifter", "dredger", "scrap_cutter"]:
		var v := _robot(type, "salvage")
		var eyes: Array = PlanetRobots._face_eyes(v)
		var had: Array = eyes.map(func(e: MeshInstance3D) -> Mesh: return e.mesh)
		assert_gt(eyes.size(), 0, type)
		v.show_middle(true)
		assert_eq(eyes.map(func(e: MeshInstance3D) -> Mesh: return e.mesh), had, type)
		assert_true(PlanetRobots.express(v, "open"), type)
