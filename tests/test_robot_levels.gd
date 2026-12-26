extends GutTest
## A robot kind starts as garbage nobody can paint and looks better with every upgrade. From the first
## upgrade on it has its own colour, until the Locker gives the whole kind another.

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


func test_the_colour_of_a_kind_is_the_same_from_the_first_upgrade_on() -> void:
	for type_id: String in Economy.robot_order:
		var first := _colour(_head_paint(_robot(type_id, "restored")))
		assert_ne(_colour(_head_paint(_robot(type_id, "salvage"))), first, "%s starts as bare scrap" % type_id)
		for look: String in LOOKS.slice(1):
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


func test_garbage_takes_no_paint_and_the_chosen_colour_shows_after_the_first_upgrade() -> void:
	var scrap: Dictionary = {}
	for type_id: String in Economy.robot_order:
		scrap[type_id] = _colour(_head_paint(_robot(type_id, "salvage")))
	GameState.flags = {"locker_owned": true, "skins_unlocked": ["sprout"], "livery": "livery_neon"}
	for type_id: String in Economy.robot_order:
		GameState.flags["robot_designs"] = {type_id: {"theme": "sprout"}}
		var v := _robot(type_id, "salvage")
		assert_eq(_colour(_head_paint(v)), scrap[type_id], type_id)
		assert_eq(v.theme_id, "")
		assert_eq(RobotDesign.livery_for(type_id, "salvage"), "")
		assert_eq(RobotDesign.livery_for(type_id, "restored"), "livery_neon")
		assert_eq(RobotPicture.clothes(type_id, "salvage"), "", "the shop picture is the plain one")
	GameState.flags["robot_designs"] = {}
	var fleet := Fleet.new()
	add_child_autofree(fleet)
	var old := fleet.spawn("scoopie", 0, Vector3.ZERO, 0.0, "Old")
	var other := fleet.spawn("haulbug", 0, Vector3.RIGHT, 0.0, "Other")
	assert_true(RobotDesign.set_theme(fleet, "scoopie", "sprout"), "it can be chosen already")
	var fresh := fleet.spawn("scoopie", 0, Vector3.LEFT, 0.0, "Fresh")
	for r: Robot in [old, fresh]:
		assert_eq(_colour(_head_paint(r.visual)), scrap["scoopie"], "still garbage")
	GameState.add_currency("cubes", BigNum.from_float(1e9))
	GameState.add_currency("parts", BigNum.from_float(1e9))
	assert_true(fleet.upgrade_tier("scoopie"))
	var want: Color = PatchModel.VARIANTS["sprout"]["paint"]
	for r: Robot in [old, fresh, fleet.spawn("scoopie", 1, Vector3.BACK, 0.0, "New")]:
		assert_eq(r.visual.look, "restored")
		assert_eq(_colour(_head_paint(r.visual)), want, "old and new ones alike")
	assert_eq(_colour(_head_paint(other.visual)), scrap["haulbug"], "no other kind")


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
	var was: Dictionary = {}
	for part: String in ["sc_bucket_salvage", "seedling_drum_salvage"]:
		was[part] = [RobotVisual._wparts[part], RobotVisual._mids[part]]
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
	for part: String in was:
		RobotVisual._wparts[part] = was[part][0]
		RobotVisual._mids[part] = was[part][1]


func test_every_kind_wears_its_scrap_as_garbage_only() -> void:
	RobotVisual._load_wparts()
	RobotVisual.load_mids()
	var scrap: Array = RobotVisual._wparts.keys().filter(func(p: String) -> bool: return p.ends_with("_salvage") and not p.begins_with("sk"))
	assert_gt(scrap.size(), 25)
	var worn: Dictionary = {}
	for type_id: String in Economy.robot_order:
		for look: String in LOOKS:
			for part: Array in _robot(type_id, look)._mid_parts:
				var own := "%s_%s" % [part[1], look]
				# On Low a specialist already wears its light mesh and retains the full original.
				var mesh: Mesh = part[2] if part[2] != null else (part[0] as MeshInstance3D).mesh
				for name: String in [own, str(part[1])]:
					if name in scrap and mesh == RobotVisual._wparts[name]:
						assert_eq(look, "salvage", "%s wears %s" % [type_id, name])
						worn[name] = true
	for part: String in scrap:
		assert_true(worn.has(part), "some robot wears %s" % part)
		assert_true(RobotVisual._mids.has(part), "%s has a lighter version" % part)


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
