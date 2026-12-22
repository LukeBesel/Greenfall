extends GutTest
## [fx] The feel of the job (track A5): the clean trail's map, and the effects' palette (nothing
## cyan by default: docs/archive/HELPERS.md, the owner's direction of 8 Dec).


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


func test_palette_is_the_art_directions() -> void:
	# docs/ART_DIRECTION.md section 4: four accents, each with one meaning.
	assert_eq(FxPalette.LUMI, Color("#3fd6e6"), "cyan is Lumi's")
	assert_eq(FxPalette.MARK, Color("#ffb342"), "amber is the next step")
	assert_eq(FxPalette.DANGER, Color("#e2472f"), "signal red is no / too heavy")
	for c: Color in [FxPalette.DUST, FxPalette.PAY]:
		assert_lt(c.s, 0.25, "dust and pay are neutrals: %s" % str(c))
		assert_true(c.b <= c.r + 0.001, "and warm, not blue")
	assert_eq(Vfx.HEAVY_COL, FxPalette.DANGER)


func test_tool_light_is_lumis_or_the_worn_designs() -> void:
	var fx := PickupFx.new()
	assert_eq(fx._glow(), FxPalette.LUMI, "no model: Lumi's cyan")
	var m := Node3D.new()
	assert_eq(FxPalette.work_of(m), FxPalette.LUMI)
	m.set_meta("lumi_laser", Color("#ff6a3d"))
	assert_eq(FxPalette.work_of(m), Color("#ff6a3d"), "a Locker design recolours Lumi's tool")
	fx.free()
	m.free()


func test_no_sparkles_or_confetti() -> void:
	# docs/ART_DIRECTION.md section 8. Every such burst is drawn as a small puff of dust.
	for kind: String in ["sparkle", "big_sparkle", "confetti"]:
		assert_true(Vfx.CALMED.has(kind), "%s is calmed" % kind)
		var pool: Array = Vfx._pools[kind]
		Vfx.burst(kind, Vector3(0, 300, 0), Color(1.0, 0.9, 0.3))
		for p: CPUParticles3D in pool:
			assert_false(p.emitting, "no %s emitter runs" % kind)
	var dust_on: bool = false
	for p: CPUParticles3D in Vfx._pools["dust"]:
		dust_on = dust_on or p.emitting
	assert_true(dust_on, "a puff of dust stands in")


func test_ground_shader_reads_the_trail() -> void:
	var code: String = (load("res://planet/sphere/sphere_ground.gdshader") as Shader).code
	for u: String in ["trail_tex", "trail_ax", "trail_az", "trail_dir", "trail_size", "reveal_cell", "reveal_from", "reveal_r"]:
		assert_true(code.contains("uniform") and code.contains(u), "sphere_ground.gdshader has %s (art/clean_trail.gd sets it)" % u)


func test_sweep_draws_one_strip() -> void:
	var t := CleanTrail.new()
	t._dir = Vector3.UP
	t._ax = Vector3.RIGHT
	t._az = Vector3.BACK
	t._data.resize(CleanTrail.TEX * CleanTrail.TEX)
	CleanTrail.live = t
	CleanTrail.sweep(Vector3(-6.0, 300.0, 2.0), Vector3(6.0, 300.0, 2.0), 1.1)
	assert_almost_eq(t.swept_at(Vector3(0.0, 300.0, 2.0)), 0.0, 0.01, "not yet: the strip is laid a moment behind the scoop")
	t._clock = CleanTrail.LAG_S + 0.01
	t._process(0.0)  # (no Lumi in a unit test: _process stops early, so the due strips are laid by hand)
	while not t._pending.is_empty():
		var seg: Array = t._pending.pop_front()
		t._lay(seg[1], seg[2], seg[3])
	for x: float in [-6.0, -3.1, 0.0, 2.7, 6.0]:
		assert_almost_eq(t.swept_at(Vector3(x, 300.0, 2.0)), 1.0, 0.01, "swept all along the strip (x %.1f)" % x)
		assert_gt(t.swept_at(Vector3(x, 300.0, 2.8)), 0.8, "and across its width")
		assert_almost_eq(t.swept_at(Vector3(x, 300.0, 4.6)), 0.0, 0.01, "not beside it")
	CleanTrail.live = null
	CleanTrail.sweep(Vector3.UP, Vector3.UP)  # no trail in play: nothing happens
	t.free()


func test_a_maxed_scoop_keeps_the_first_load_in_flight_without_spawning_nodes() -> void:
	_count_scoop_arrivals(120, false)
	_count_scoop_arrivals(30, true)


func _count_scoop_arrivals(hz: int, big: bool) -> void:
	var fx := PickupFx.new()
	add_child_autofree(fx)
	fx.set_process(false)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.current = true
	var original_nodes := fx.get_child_count()
	var scrap := BoxMesh.new()
	scrap.size = Vector3.ONE * 0.16
	var dt := 1.0 / hz
	var arrived := {}
	var solid := {}
	var next := 0.0
	# Two seconds at the final five-lock, 21 Hz rate. Also let the last
	# pieces finish. These are visual deliveries only, with no XP or sale.
	for tick in 3 * hz:
		if tick < 2 * hz and tick * dt >= next:
			next += 1.0 / 21.0
			for k in 5:
				fx.launch(scrap, Transform3D(Basis.IDENTITY, Vector3(0.4 * k - 0.8, 0.0, -2.0)), 0.52 if big else 0.4, big, Color.BURLYWOOD)
		fx._process(dt)
		for s in fx._slots:
			if s.active and s.popped:
				arrived[s.seq] = true
				if s.flyer:
					solid[s.seq] = true
	assert_eq(fx._seq, 210)
	assert_eq(arrived.size(), 210, "rushes never cut off previous flights")
	for i in PickupFx.POOL:
		assert_true(solid.has(i + 1), "the first batch reaches the mouth as actual models")
	assert_eq(fx.get_child_count(), original_nodes)
	assert_eq(fx.active_count(), 0)
	assert_eq(fx._im.get_surface_count(), 0)


func test_lumi_can_keep_the_pickup_light_near_the_poles() -> void:
	var fx := PickupFx.new()
	add_child_autofree(fx)
	for axis: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD]:
		assert_true(fx._im_node.custom_aabb.has_point(axis * 1840.0))
