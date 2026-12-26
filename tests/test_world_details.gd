extends GutTest
## What the player sees when a base wakes, an item is found or a work is built.

const WakeGround := preload("res://planet/sites/wake/wake_ground.gd")
const ActKit := preload("res://planet/sites/wake/act_kit.gd")
const RoadProps := preload("res://planet/sites/road_folk_props.gd")
const Nell := preload("res://story/things/verdance.gd")
const Worn := preload("res://systems/camp/worn_finish.gd")
const GlimParts := preload("res://systems/glim/glim_parts.gd")


func test_museum_places_reuse_the_right_find_but_sets_keep_their_own_picture() -> void:
	var keys := {
		"tin_rocket": "treasure:tin_rocket",
		"biscuit": "egg:lost_cat",
		"gnomes": "egg:gnomes",
		"ochre_glass": "relic:ochre_glass",
		"curiosities": "exhibit:curiosities"
	}
	for id: String in keys:
		assert_eq(CodexArt._own("exhibit:" + id), keys[id], id)
	assert_eq(CodexArt._own("animals:fox"), "animals:fox")
	assert_null(CodexArt.picture("exhibit:missing_for_test"))


func test_board_names_the_next_stage_and_stops_when_complete() -> void:
	for planet: String in ["ochre", "tidewell", "rime", "anvil"]:
		var works := LateWorks.defs(planet)
		assert_gt(works.size(), 0, planet)
		for work: Dictionary in works:
			var board: LateBoard = autofree(LateBoard.new())
			var stages: Array = work["stages"]
			assert_gt(stages.size(), 0)
			for i: int in stages.size():
				board.show_stage(work, i)
				assert_eq(board._name.text, tr(str(work["name"])))
				var next := tr(str(stages[i]["name"]))
				assert_eq(board._stage.text, "%d / %d\n%s" % [i + 1, stages.size(), next])
			board.show_stage(work, stages.size())
			assert_eq(board._stage.text, "")


func test_wake_gathers_below_the_crown_until_the_console_is_far_away() -> void:
	var act: WakeAct = autofree(WakeAct.new())
	act.up = Vector3.RIGHT
	act.foot = Vector3(12, 4, 0)
	act.top = Vector3(20, 4, 7)
	assert_eq(WakeGround.heart(act), Vector3(12, 4, 7))
	act.top.z = 7.5
	assert_eq(WakeGround.heart(act), act.foot)


func test_wake_attachment_faces_the_console_on_a_side_of_the_globe() -> void:
	var act: WakeAct = autofree(WakeAct.new())
	act.up = Vector3.RIGHT
	act.foot = Vector3(12, 4, 0)
	act.top = Vector3(20, 4, 7)
	var frame := ActKit.frame(act, null)
	assert_eq(frame.origin, Vector3(12, 4, 7))
	assert_eq(frame.basis.y, Vector3.RIGHT)
	assert_eq(frame.basis.z, Vector3.FORWARD)


func test_worn_paint_follows_heat_without_covering_the_lamp() -> void:
	var root: Node3D = autofree(Node3D.new())
	var shell := MeshInstance3D.new()
	root.add_child(shell)
	var mesh := ArrayMesh.new()
	var cube := BoxMesh.new()
	for key: String in ["paint", "steel", "pad:ffffff", "lamp"]:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cube.surface_get_arrays(0))
		mesh.surface_set_name(mesh.get_surface_count() - 1, key)
	shell.mesh = mesh
	shell.set_meta("kit_state", "broken")
	var lamp := StandardMaterial3D.new()
	shell.set_surface_override_material(3, lamp)
	for heat: float in [0.75, 0.25]:
		Worn.dress(root, heat)
		var paint := shell.get_surface_override_material(0) as ShaderMaterial
		var metal := shell.get_surface_override_material(1) as ShaderMaterial
		var pad := shell.get_surface_override_material(2) as ShaderMaterial
		assert_true(paint != null and paint.get_shader_parameter("kit_vertex") == true)
		assert_true(paint != null and paint.get_shader_parameter("heat") == heat)
		assert_true(metal != null and metal.get_shader_parameter("bare") == 1.0)
		assert_true(pad != null and pad.shader == Worn.CLOTH)
		assert_same(shell.get_surface_override_material(3), lamp)


func test_road_sign_names_garden_row_only_while_waiting_for_a_lift() -> void:
	assert_eq(RoadProps.site_id(), 9, "Garden Row is second on the route, at site 9")
	var waiting: Node3D = autofree(RoadProps.gnome(true))
	var home: Node3D = autofree(RoadProps.gnome(false))
	assert_false(home.has_node("Card"))
	var labels := waiting.find_children("*", "Label3D", true, false)
	assert_eq(labels.size(), 1)
	if labels.size() == 1:
		assert_eq((labels[0] as Label3D).text, HubPlan.hub_name("verdance", 9).to_upper())


func test_nells_things_convert_decimetres_to_metres() -> void:
	var finds := Treasures.list("verdance")
	assert_eq(finds.size(), 6)
	for item: Dictionary in finds:
		var base: Node3D = autofree(Node3D.new())
		var kind := str(item["kind"])
		assert_true(Nell.build(kind, base), kind)
		assert_eq(base.get_child_count(), 1, kind)
		var tenth := base.get_node_or_null("Tenth") as Node3D
		assert_true(tenth != null and tenth.scale.is_equal_approx(Vector3.ONE * 0.1), kind)
		assert_between(Nell.height(kind), 0.05, 0.6, kind)
	var empty: Node3D = autofree(Node3D.new())
	assert_false(Nell.build("unknown", empty))
	assert_eq(empty.get_child_count(), 0)


func test_second_accessory_mesh_does_not_keep_the_first_ones_thread() -> void:
	var kit := GlimParts.new()
	kit.thread(Color.WHITE, Vector3(1, 2, 3), Vector3(5, 2, 3), 0.1)
	var first := kit.bake().get_aabb()
	assert_true(first.get_center().is_equal_approx(Vector3(3, 2, 3)))
	assert_almost_eq(first.size.x, 4.045, 0.001)
	kit.add(BoxMesh.new(), Color.WHITE, Vector3(-4, 0, 0))
	var second := kit.bake().get_aabb()
	assert_true(second.get_center().is_equal_approx(Vector3(-4, 0, 0)))
	assert_true(second.size.is_equal_approx(Vector3.ONE))
