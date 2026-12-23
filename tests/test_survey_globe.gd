extends GutTest
## The survey globe is the same mesh as SphereMapMesh.build makes, after any change on the planet.


func _shares(n: int) -> Image:
	@warning_ignore("integer_division")
	var img := Image.create(SphereShell.TEX_W, (n + SphereShell.TEX_W - 1) / SphereShell.TEX_W, false, Image.FORMAT_RGBA8)
	for c: int in n:
		@warning_ignore("integer_division")
		img.set_pixel(c % SphereShell.TEX_W, c / SphereShell.TEX_W, [Color(1, 0, 0, 0), Color(0.4, 0.4, 0.2, 0), Color(0, 0, 0, 1)][c % 3])
	return img


func _assert_same(got: ArrayMesh, grid: SphereGrid, img: Image) -> void:
	var want: ArrayMesh = SphereMapMesh.build(grid, func(c: int) -> Color: return SphereMapMesh.survey_color(SphereMapMesh.shares(img, c)).srgb_to_linear(), 1.004, 1.0)
	var a: Array = got.surface_get_arrays(0)
	var b: Array = want.surface_get_arrays(0)
	assert_eq(a[Mesh.ARRAY_COLOR], b[Mesh.ARRAY_COLOR])
	for part: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		assert_eq(a[part].size(), b[part].size())
		var worst: float = 0.0
		for i: int in mini(a[part].size(), b[part].size()):
			worst = maxf(worst, (a[part][i] as Vector3).distance_to(b[part][i]))
		assert_lt(worst, 0.0001)


func test_the_same_globe_as_a_full_build_and_only_made_again_when_it_changed() -> void:
	var grid := SphereGrid.cached(3)
	var img := _shares(grid.cell_count())
	var globe := SurveyGlobe.new(grid)
	globe.prepare(img.duplicate())
	var first: ArrayMesh = globe.mesh(img)
	_assert_same(first, grid, img)
	assert_same(globe.mesh(img), first, "nothing changed")
	img.set_pixel(3, 0, Color(0, 1, 0, 0))
	img.set_pixel(7, 0, Color(0, 0, 1, 0))
	var second: ArrayMesh = globe.mesh(img)
	assert_not_same(second, first)
	_assert_same(second, grid, img)


func test_the_colour_blind_setting_repaints_it() -> void:
	var grid := SphereGrid.cached(2)
	var img := _shares(grid.cell_count())
	var globe := SurveyGlobe.new(grid)
	var first: ArrayMesh = globe.mesh(img)
	var was: int = Settings.colorblind_mode
	Settings.colorblind_mode = 1 if was == 0 else 0
	assert_not_same(globe.mesh(img), first)
	_assert_same(globe.mesh(img), grid, img)
	Settings.colorblind_mode = was
	_assert_same(globe.mesh(img), grid, img)
