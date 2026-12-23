extends GutTest
## [orbE] Maps of the round planet: globe sizes follow the owner's decision (or data), the big-hex
## colours follow the cell shares (junk, cleaned, green, water), the PlanetGlobe overlay leaves
## untouched junk to the procedural look, and the map mesh has one fan per big hex.


func test_globe_sizes() -> void:
	assert_almost_eq(GlobeSize.scale_of("verdance"), 1.0, 0.001)
	assert_lt(GlobeSize.scale_of("ochre"), 1.0)
	assert_gt(GlobeSize.scale_of("anvil"), GlobeSize.scale_of("rime"))
	assert_eq(GlobeSize.cells_of("anvil"), 655362, "Anvil is the largest globe (2x radius, 655k hexes)")
	assert_eq(GlobeSize.cells_of("verdance"), 163842)
	assert_almost_eq(GlobeSize.radius_m("verdance"), 1840.0, 0.5)


func test_survey_colours_follow_shares() -> void:
	var junk: Color = SphereMapMesh.survey_color(Color(1, 0, 0, 0))
	var clean: Color = SphereMapMesh.survey_color(Color(0, 1, 0, 0))
	var water: Color = SphereMapMesh.survey_color(Color(0, 0, 0, 1))
	assert_gt(clean.g, junk.g, "cleaned land reads greener than junk")
	assert_gt(water.b, water.r, "water reads blue")


func test_overlay_leaves_junk_alone() -> void:
	assert_almost_eq(PlanetGlobe.overlay_color(Color(1, 0, 0, 0)).a, 0.0, 0.001)
	assert_gt(PlanetGlobe.overlay_color(Color(0, 0.2, 0.8, 0)).a, 0.4)
	assert_almost_eq(PlanetGlobe.overlay_color(Color(0, 0, 0, 1)).a, 0.0, 0.001, "water stays the planet's own")


func test_map_mesh_one_fan_per_hex() -> void:
	var g: SphereGrid = SphereGrid.cached(2)
	var m: ArrayMesh = SphereMapMesh.build(g, func(_c: int) -> Color: return Color.WHITE)
	var tris: int = m.surface_get_array_len(0) / 3
	var want: int = 0
	for c: int in g.cell_count():
		want += g.corners(c).size()
	assert_eq(tris, want)


func test_world_up_flat_and_sphere() -> void:
	assert_eq(WorldUp.at(null, Vector3(5, 0, 0)), Vector3.UP)
	var w := Node.new()
	assert_eq(WorldUp.at(w, Vector3(5, 0, 0)), Vector3.UP, "no surface: flat game")
	w.free()


## A new mesh at every opening sent the whole globe to the graphics card again: 30 to 70 ms on a laptop.
func test_the_open_map_keeps_the_globes_mesh() -> void:
	var fine: SphereGrid = SphereGrid.cached(4)
	var shell := SphereShell.new(fine, SphereCells.new(fine.cell_count()), SphereTerrain.new(fine, 7), 3)
	var map := GlobeView.new()
	map.planet = PlanetData.new()
	map.cells = shell.cells
	map.shell = shell
	add_child_autofree(map)
	map.survey()
	var globe: Mesh = map._globe.mesh
	var shares: PackedByteArray = map._shell_snap.get_data()
	for i: int in 40:
		shell.cells.set_state(i, 4)
	map.survey()
	assert_false(map._shell_snap.get_data() == shares, "the planet did change")
	assert_same(map._globe.mesh, globe)


## Painting them took 55 ms of the first opening.
func test_the_maps_glyphs_are_painted_while_it_is_shut() -> void:
	var kept: Dictionary = MapGlyphs._cache.duplicate()
	var fine: SphereGrid = SphereGrid.cached(4)
	var shell := SphereShell.new(fine, SphereCells.new(fine.cell_count()), SphereTerrain.new(fine, 7), 3)
	var map := GlobeView.new()
	map.planet = PlanetData.new()
	map.cells = shell.cells
	map.shell = shell
	map.areas_fn = func() -> Array: return []
	add_child(map)
	for kind: String in ["lumi", "locked", "plume", "spot"]:
		MapGlyphs._cache.erase(kind)
	await wait_process_frames(3)
	map.free()  # as an opening does, it takes over what the worker has painted
	for kind: String in ["lumi", "locked", "plume", "spot"]:
		assert_true(MapGlyphs._cache.has(kind), kind)
	MapGlyphs._cache = kept


## Each glyph counted every base's hexes again for the state of its own base.
func test_the_maps_glyphs_count_the_bases_once() -> void:
	var asked: Array[int] = [0]
	var map := GlobeView.new()
	map.planet = PlanetData.new()
	map.areas_fn = func() -> Array:
		asked[0] += 1
		return [{"name": "A", "ok": 5, "n": 5, "kind": "home"}, {"name": "B", "ok": 1, "n": 5, "kind": "awake"}, {"name": "C", "ok": 0, "n": 5, "kind": "awake"}]
	map.hub_dirs = func() -> Array: return [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.LEFT]
	map.hub_names = func() -> Array: return ["A", "B", "C", ""]
	add_child_autofree(map)
	asked[0] = 0
	map._place_glyphs()
	assert_eq(asked[0], 1)
	var kinds: Array = ["sprout", "progress", "dirty", "locked"]
	for i: int in kinds.size():
		assert_same((map._glyphs.get_child(i) as Sprite3D).texture, MapGlyphs.texture(kinds[i]), "base %d" % i)
