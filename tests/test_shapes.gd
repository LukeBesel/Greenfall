extends GutTest
## Shapes beside colours (Settings.show_shapes, docs/ACCESS.md): every job has a mark of its own,
## nothing changes while the setting is off, and what shows follows the setting at once.

var _shapes: bool
var _mode: int
var _planet: float
var _upgrades: Dictionary


func before_each() -> void:
	_shapes = Settings.shape_cues
	_mode = Settings.colorblind_mode
	_planet = JunkCube.planet_radius
	_upgrades = GameState.upgrades.duplicate()
	_set_look(false, 0)


func after_each() -> void:
	GameState.upgrades = _upgrades
	JunkCube.planet_radius = _planet
	_set_look(_shapes, _mode)


func _set_look(shapes: bool, mode: int = 0) -> void:
	Settings.shape_cues = shapes
	Settings.colorblind_mode = mode
	Settings.changed.emit()


func test_every_job_has_a_mark_and_a_hatch_of_its_own() -> void:
	var marks: Array = []
	var angles: Array = []
	for role: String in BotBadge.ROLE_COL:
		var polys: Array[PackedVector2Array] = RoleMark.polygons(role)
		assert_false(polys.is_empty(), role)
		assert_false(marks.has(polys), "%s looks like another job" % role)
		marks.append(polys)
		assert_true(RoleMark.HATCH.has(role), role)
		assert_false(angles.has(RoleMark.HATCH.get(role)), "%s is hatched like another job" % role)
		angles.append(RoleMark.HATCH.get(role))
	assert_eq(RoleMark.polygons("no such job"), RoleMark.polygons("clean"), "as BotBadge.role_color")


func test_the_marks_can_be_drawn_and_stay_in_their_box() -> void:
	for kind: String in BotBadge.ROLE_COL.keys() + ["fuel", "power"]:
		for poly: PackedVector2Array in RoleMark.polygons(kind):
			assert_gt(Geometry2D.triangulate_polygon(poly).size(), 0, kind)
			for p: Vector2 in poly:
				assert_lt(maxf(absf(p.x), absf(p.y)), 1.01, kind)


func test_the_hatch_stays_inside_the_hex() -> void:
	var hex := PackedVector2Array()
	for i: int in 6:
		hex.append(Vector2(200, 100) + Vector2.from_angle(i * TAU / 6.0 + 0.2) * 30.0)
	for role: String in RoleMark.HATCH:
		var lines: PackedVector2Array = RoleMark.hatch(hex, role)
		assert_eq(lines.size(), 4 * (RoleMark.HATCH[role] as Array).size(), role)
		for p: Vector2 in lines:
			assert_lt(p.distance_to(Vector2(200, 100)), 30.01, role)
	assert_true(RoleMark.hatch(PackedVector2Array(), "clean").is_empty())


## A resting robot's "z" lay over its mark.
func test_the_z_stands_clear_of_the_mark() -> void:
	var small_z: float = 0.5 * 96 * 0.0045 * 0.5  # half of a small letter's height
	assert_gt(BotBadge.GLYPH_UP_MARK - small_z - BotBadge.MARK_UP, BotBadge.MARK_M * 0.5)


func test_the_badge_shows_the_job_only_with_shapes_on() -> void:
	var badge := BotBadge.new()
	add_child_autofree(badge)
	badge.setup("water")
	badge.set_state(CrewTalk.WORK)
	assert_true(badge._lamp.visible)
	assert_null(badge.get_node_or_null("Mark"), "nothing is made while it is off")
	assert_eq(badge._lamp.modulate, BotBadge.role_color("water"))
	_set_look(true)
	var mark := badge.get_node("Mark") as Sprite3D
	assert_true(mark.visible)
	assert_false(badge._lamp.visible)
	assert_same(mark.texture, RoleMark.texture("water"))
	badge.set_role("haul")
	assert_same(mark.texture, RoleMark.texture("haul"), "a new job, a new mark")
	_set_look(false)
	assert_false(mark.visible)
	assert_true(badge._lamp.visible)


func test_a_piece_too_heavy_gets_a_second_flat_cap() -> void:
	JunkCube.planet_radius = 0.0
	GameState.upgrades = {}
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var field := HexField.new(3, 3.2, 99)
	field.generate(types)
	if field.piece_size.size() == field.piece_count():
		field.piece_size[0] = Pace.SIZE_LARGE  # one for certain
	var hexes: Array[int] = []
	for h: int in field.hex_count():
		hexes.append(h)
	var scan := GlimScan.new()
	add_child_autofree(scan)
	scan.set_process(false)
	scan.field = field
	assert_gt(scan.pulse(Vector3.ZERO, hexes), 0)
	assert_gt(scan.last_big, 0, "something here is too heavy")
	scan._t = scan._reach / GlimScan.RING_SPEED + 0.3
	scan._process(0.01)
	assert_eq(scan._mm.visible_instance_count, scan.last_count, "off: one cone each, as before")
	_set_look(true)
	scan._process(0.01)
	assert_eq(scan._mm.visible_instance_count, scan.last_count + scan.last_big)
	var flat: Transform3D = GlimScan.heavy_pose(Transform3D.IDENTITY)
	assert_gt(flat.basis.x.length(), 4.0 * flat.basis.y.length(), "wide and flat")


func test_the_shader_value_follows_the_setting() -> void:
	var from_project: Variant = ProjectSettings.get_setting("shader_globals/cb_pattern")
	assert_true(from_project is Dictionary)
	if from_project is Dictionary:
		assert_eq(float(from_project["value"]), 0.0, "off until the settings say so")
	assert_eq(Settings.ground_pattern, 0.0)
	_set_look(true)
	assert_eq(Settings.ground_pattern, 1.0)
	_set_look(false)
	assert_eq(Settings.ground_pattern, 0.0)
	_set_look(false, ColorblindPalette.Mode.TRITANOPIA)
	assert_eq(Settings.ground_pattern, 1.0, "part of every colour-blind mode")
	for path: String in ["res://planet/sphere/sphere_ground.gdshader", "res://planet/sphere/sphere_shell.gdshader", "res://art/shaders/hologram.gdshader"]:
		var code: String = (load(path) as Shader).code
		assert_true(code.contains("cb_hatch.gdshaderinc") and code.contains("if (cb_pattern > 0.0)"), path)


func test_the_map_knows_its_trash() -> void:
	assert_almost_eq(SphereMapMesh.survey_color(Color(1, 0, 0, 0)).a, 0.0, 0.001, "all trash")
	assert_almost_eq(SphereMapMesh.survey_color(Color(0.5, 0.5, 0, 0)).a, 0.5, 0.001)
	assert_almost_eq(SphereMapMesh.survey_color(Color(0, 1, 0, 0)).a, 1.0, 0.001)
	assert_almost_eq(SphereMapMesh.survey_color(Color(0, 0, 0, 1)).a, 1.0, 0.001, "water")


func test_world_colours_change_only_in_a_colour_blind_mode() -> void:
	for c: Color in [FxPalette.MARK, FxPalette.DANGER, BotBadge.AMBER]:
		_set_look(true)
		assert_eq(FxPalette.shown(c), c, "shapes alone leave the colours")
		for mode: int in [ColorblindPalette.Mode.PROTANOPIA, ColorblindPalette.Mode.DEUTERANOPIA, ColorblindPalette.Mode.TRITANOPIA]:
			_set_look(false, mode)
			assert_eq(FxPalette.shown(c), ColorblindPalette.remap(c, mode))


func test_a_price_says_what_is_missing() -> void:
	var row := BenchKit.CostRow.new()
	add_child_autofree(row)
	row.set_cost({"parts": 1.0e9})
	var before: int = row.get_child_count()
	_set_look(true)
	assert_eq(row.get_child_count(), before + 1, "and the row on screen follows")
	_set_look(false)
	assert_eq(row.get_child_count(), before)


func test_the_map_takes_a_new_palette_at_once() -> void:
	var map := GlobeView.new()
	add_child_autofree(map)
	var ground: Node = map._legend.get_child(0)
	assert_eq(ground.get_child_count(), 3, "trash, clean, green")
	for mode: int in [1, 0]:
		_set_look(false, mode)
		var states: Array[int] = [PlanetData.State.JUNK, PlanetData.State.CLEAN, PlanetData.State.RESTORED]
		for i: int in states.size():
			var dot := ground.get_child(i).get_child(0) as Panel
			assert_eq((dot.get_theme_stylebox("panel") as StyleBoxFlat).bg_color, map._legend_col(states[i]), "%d in mode %d" % [i, mode])


func test_the_ground_carries_the_pattern_only_while_it_is_on() -> void:
	var ground := ShaderMaterial.new()
	var plain: Shader = load("res://planet/sphere/sphere_ground.gdshader")
	ground.shader = plain
	ground.set_shader_parameter("state_w", 77)
	Hatch.follow(ground)
	assert_same(ground.shader, plain)
	_set_look(true)
	assert_ne(ground.shader, plain)
	assert_string_contains(ground.shader.code, Hatch.DEFINE)
	assert_eq(ground.get_shader_parameter("state_w"), 77, "what was set stays")
	assert_eq(ground.shader.get_shader_uniform_list().size(), plain.get_shader_uniform_list().size(), "and it compiles")
	_set_look(false)
	assert_same(ground.shader, plain)
