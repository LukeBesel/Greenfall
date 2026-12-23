extends GutTest
## Every robot kind at every upgrade level, stock and in every Locker design: each drawn mesh has a
## mesh and a material on every surface, near, at the middle distance and far.

const LOOKS: Array[String] = ["salvage", "restored", "modern", "hover"]

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {"locker_owned": true, "skins_unlocked": PatchModel.VARIANTS.keys()}


func after_each() -> void:
	GameState.flags = _flags


func _bad(v: Node3D) -> Array:
	var out: Array = []
	for n: Node in v.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			out.append("%s: no mesh" % mi.get_path())
			continue
		if mi.material_override != null:
			continue
		for i: int in mi.mesh.get_surface_count():
			if mi.get_active_material(i) == null:
				out.append("%s: surface %d has no material" % [v.get_path_to(mi), i])
	return out


func test_every_kind_at_every_level_has_meshes_and_materials() -> void:
	RobotVisual._load_wparts()
	RobotVisual.load_mids()
	var kinds: Array = Economy.robots.keys()
	for k: String in PlanetRobots.BODIES:
		if k not in kinds:
			kinds.append(k)
	var n := 0
	for type_id: String in kinds:
		for look: String in LOOKS:
			for theme: String in [""] + PatchModel.VARIANTS.keys():
				GameState.flags["robot_designs"] = {type_id: {"theme": theme, "glow": "rose"}} if theme != "" else {}
				var v := RobotVisual.new()
				add_child(v)
				v.build(type_id, look)
				RobotDesign.apply_glow(v, "rose" if theme != "" else "")
				var bad := _bad(v)
				v.show_middle(true)
				bad.append_array(_bad(v))
				v.show_middle(false)
				v.animate(1.0, true, 0.1)
				v.animate(0.0, false, 0.1)
				if look == "salvage":
					assert_eq(v.theme_id, "", "%s garbage wears no design" % type_id)
				assert_eq(bad, [], "%s %s %s" % [type_id, look, theme])
				n += 1
				v.free()
	assert_gt(n, 100)
