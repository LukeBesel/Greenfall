extends GutTest
## [fx] The feel of the job (track A5): the clean trail's map, and the effects' palette (nothing
## cyan by default: docs/HELPERS.md, the owner's direction of 8 Dec).


func test_stamp_is_a_soft_disc_kept_with_max() -> void:
	var d := PackedByteArray()
	d.resize(CleanTrail.TEX * CleanTrail.TEX)
	CleanTrail.stamp(d, Vector2(3.0, -2.0), 0.9)
	var k: float = float(CleanTrail.TEX) / CleanTrail.SIZE_M
	var cx: int = int(3.0 * k + CleanTrail.TEX * 0.5)
	var cy: int = int(-2.0 * k + CleanTrail.TEX * 0.5)
	assert_eq(d[cy * CleanTrail.TEX + cx], 255, "swept at the piece")
	assert_eq(d[cy * CleanTrail.TEX + cx + int(2.5 * k)], 0, "untouched 2.5 m away")
	var edge: int = d[cy * CleanTrail.TEX + cx + int(0.9 * k)]
	assert_between(edge, 30, 225, "a soft edge at the radius")
	# A smaller stamp on top never takes swept ground back.
	CleanTrail.stamp(d, Vector2(3.0, -2.0), 0.3)
	assert_eq(d[cy * CleanTrail.TEX + cx + int(0.9 * k)], edge)
	# Off the map: nothing written, no error.
	CleanTrail.stamp(d, Vector2(CleanTrail.SIZE_M, 0.0), 1.0)
	CleanTrail.stamp(d, Vector2(-CleanTrail.SIZE_M * 0.5, CleanTrail.SIZE_M * 0.5), 1.0)
	assert_eq(d.size(), CleanTrail.TEX * CleanTrail.TEX)


func test_map_point_lookup() -> void:
	var t := CleanTrail.new()
	assert_eq(t.swept_at(Vector3(0, 100, 0)), -1.0, "no map yet")
	t._dir = Vector3.UP
	t._ax = Vector3.RIGHT
	t._az = Vector3.BACK
	t._data.resize(CleanTrail.TEX * CleanTrail.TEX)
	CleanTrail.stamp(t._data, Vector2(5.0, 7.0), 1.0)
	assert_almost_eq(t.swept_at(Vector3(5.0, 300.0, 7.0)), 1.0, 0.01)
	assert_almost_eq(t.swept_at(Vector3(-5.0, 300.0, 7.0)), 0.0, 0.01)
	assert_eq(t.swept_at(Vector3(5.0, -300.0, 7.0)), -1.0, "the far side of the planet is not on the map")
	assert_eq(t.swept_at(Vector3(60.0, 300.0, 0.0)), -1.0, "off the map")
	t.free()


func test_palette_is_not_cyan() -> void:
	for c: Color in [FxPalette.WORK, FxPalette.MARK, FxPalette.DUST, FxPalette.PAY, FxPalette.DANGER]:
		assert_true(c.b <= c.r + 0.001 and c.b <= c.g + 0.001, "a warm or neutral colour, not blue or cyan: %s" % str(c))


func test_pickup_light_is_the_palette_unless_the_player_chose() -> void:
	var fx := PickupFx.new()
	assert_eq(fx._glow(), FxPalette.WORK, "no model: the tool's warm white")
	var m := Node3D.new()
	assert_eq(FxPalette.work_of(m), FxPalette.WORK, "a model without a Locker laser colour")
	m.set_meta("lumi_laser", PatchModel.glow_of("aurora"))
	assert_eq(FxPalette.work_of(m), FxPalette.WORK, "an untouched style (laser = the design's cyan glow) is not a choice")
	m.set_meta("lumi_laser", Color("#ff6a3d"))
	assert_eq(FxPalette.work_of(m), Color("#ff6a3d"), "the Locker's laser colour is the player's choice")
	fx.free()
	m.free()


func test_ground_shader_reads_the_trail() -> void:
	var code: String = (load("res://planet/sphere/sphere_ground.gdshader") as Shader).code
	for u: String in ["trail_tex", "trail_ax", "trail_az", "trail_dir", "trail_size", "reveal_cell", "reveal_from", "reveal_r"]:
		assert_true(code.contains("uniform") and code.contains(u), "sphere_ground.gdshader has %s (art/clean_trail.gd sets it)" % u)
