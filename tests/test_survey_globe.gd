extends GutTest
## The survey globe has the shape and colours that SphereMapMesh.build makes, after any change on the
## planet, and stays one mesh.


func _shares(n: int) -> Image:
	@warning_ignore("integer_division")
	var img := Image.create(SphereShell.TEX_W, (n + SphereShell.TEX_W - 1) / SphereShell.TEX_W, false, Image.FORMAT_RGBA8)
	for c: int in n:
		@warning_ignore("integer_division")
		img.set_pixel(c % SphereShell.TEX_W, c / SphereShell.TEX_W, [Color(1, 0, 0, 0), Color(0.4, 0.4, 0.2, 0), Color(0, 0, 0, 1)][c % 3])
	return img


## The colours go to the mesh as bytes, and without a picture (the tests) the engine drops them. So this
## compares what is sent, byte by byte, with what the engine itself makes of a full build.
func _assert_colours(globe: SurveyGlobe, grid: SphereGrid, img: Image) -> void:
	var want: ArrayMesh = _full(grid, img)
	var bytes: PackedByteArray = RenderingServer.mesh_get_surface(want.get_rid(), 0)["attribute_data"]
	assert_eq(bytes.size(), want.surface_get_array_len(0) * 4, "a colour is four bytes and nothing is stored beside it")
	assert_true(globe.colour_bytes() == bytes, "the colours of a full build")


func _full(grid: SphereGrid, img: Image) -> ArrayMesh:
	return SphereMapMesh.build(grid, func(c: int) -> Color: return SphereMapMesh.survey_color(SphereMapMesh.shares(img, c)).srgb_to_linear(), 1.004, 1.0)


func _assert_same(got: ArrayMesh, grid: SphereGrid, img: Image) -> void:
	var want: ArrayMesh = _full(grid, img)
	var a: Array = got.surface_get_arrays(0)
	var b: Array = want.surface_get_arrays(0)
	assert_eq(a[Mesh.ARRAY_COLOR], b[Mesh.ARRAY_COLOR])
	for part: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		assert_eq(a[part].size(), b[part].size())
		var worst: float = 0.0
		for i: int in mini(a[part].size(), b[part].size()):
			worst = maxf(worst, (a[part][i] as Vector3).distance_to(b[part][i]))
		assert_lt(worst, 0.0001)


func test_the_same_globe_as_a_full_build_and_one_mesh_for_good() -> void:
	var grid := SphereGrid.cached(3)
	var img := _shares(grid.cell_count())
	var globe := SurveyGlobe.new(grid)
	globe.prepare(img.duplicate())
	var first: ArrayMesh = globe.mesh(img)
	_assert_same(first, grid, img)
	_assert_colours(globe, grid, img)
	assert_same(globe.mesh(img), first, "nothing changed")
	img.set_pixel(3, 0, Color(0, 1, 0, 0))
	img.set_pixel(7, 0, Color(0, 0, 1, 0))
	assert_same(globe.mesh(img), first, "only its colours are sent again")
	_assert_colours(globe, grid, img)


func test_the_colours_stay_right_through_many_changes() -> void:
	var grid := SphereGrid.cached(3)
	var img := _shares(grid.cell_count())
	var globe := SurveyGlobe.new(grid)
	globe.mesh(img)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for turn: int in 8:
		for k: int in [1, 5, 60, 600][turn % 4]:
			var c: int = rng.randi_range(0, grid.cell_count() - 1)
			var water: float = rng.randf()
			var junk: float = rng.randf() * (1.0 - water)
			@warning_ignore("integer_division")
			img.set_pixel(c % SphereShell.TEX_W, c / SphereShell.TEX_W, Color(junk, (1.0 - water - junk) * 0.5, (1.0 - water - junk) * 0.5, water))
		globe.mesh(img)
		_assert_colours(globe, grid, img)


func test_the_colour_blind_setting_repaints_it() -> void:
	var grid := SphereGrid.cached(2)
	var img := _shares(grid.cell_count())
	var globe := SurveyGlobe.new(grid)
	var first: ArrayMesh = globe.mesh(img)
	var was: int = Settings.colorblind_mode
	Settings.colorblind_mode = 1 if was == 0 else 0
	var plain: PackedByteArray = globe.colour_bytes()
	assert_same(globe.mesh(img), first)
	assert_false(globe.colour_bytes() == plain, "other colours")
	_assert_colours(globe, grid, img)
	Settings.colorblind_mode = was
	globe.mesh(img)
	_assert_colours(globe, grid, img)
