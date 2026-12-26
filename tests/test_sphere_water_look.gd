extends GutTest
## [v4world] Owner playtest 3 #53: the globe's lake surface reads as water. Its faces point up
## (they were wound the other way and culled from above, so only the lake bed showed), its
## vertices carry shore / depth for the shader, the sky uniforms follow the sky material, and the
## state texture carries a lake's murk to the far ground water.

var _grid: SphereGrid
var _terrain: SphereTerrain
var _cells: SphereCells
var _lake: Array[int] = []


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)
	_cells = SphereCells.new(_grid.cell_count())
	# A lake: a cell and two rings round it.
	var c0: int = _grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	for c: int in _grid.cells_around(c0, 2):
		_cells.state[c] = 5
		_cells.junk[c] = 1.0
		_lake.append(c)


func _water() -> SphereWater:
	var sw := SphereWater.new()
	sw.grid = _grid
	sw.terrain = _terrain
	sw.cells = _cells
	sw.set("_mat", ShaderMaterial.new())
	add_child_autofree(sw)
	return sw


func test_faces_point_up() -> void:
	var sw: SphereWater = _water()
	sw._build(_lake[0])
	var mi: MeshInstance3D = sw.get_child(0) as MeshInstance3D
	var arr: Array = mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	assert_gt(v.size(), 0)
	var up_ok: int = 0
	for i: int in range(0, v.size(), 3):
		# Godot's front faces are clockwise: seen from above, the winding's normal points down.
		if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).dot(Vector3.UP) < 0.0:
			up_ok += 1
	assert_eq(up_ok, v.size() / 3, "every face is a front face seen from above")


func test_shore_and_depth_in_vertex_colours() -> void:
	var sw: SphereWater = _water()
	var mid: Color = sw._shore_col(_grid.centers[_lake[0]])
	var edge_cell: int = _lake[_lake.size() - 1]  # outer ring: touches land
	var land: int = -1
	for o: int in _grid.neighbors(edge_cell):
		if _cells.state[o] != 5:
			land = o
	var near_line: Vector3 = _grid.centers[edge_cell].lerp(_grid.centers[land], 0.4).normalized()  # ~1.7 m off the waterline
	var edge: Color = sw._shore_col(near_line)
	assert_gt(edge.r, mid.r + 0.3, "foam side: nearer the shore by the lake's edge")
	assert_gt(mid.g, edge.g, "deeper in the middle")
	var line: Vector3 = (_grid.centers[edge_cell] + _grid.centers[land]).normalized()
	assert_gt(sw._shore_col(line).r, 0.9, "the waterline itself is shore")


func test_sky_params_follow_the_sky() -> void:
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://planet/orbit/orbit_sky.gdshader")
	sm.set_shader_parameter("day", 0.0)
	var night: Dictionary = SphereWater.sky_params(sm, null)
	sm.set_shader_parameter("day", 1.0)
	var day: Dictionary = SphereWater.sky_params(sm, null)
	assert_lt((night["sky_zen"] as Vector3).length(), (day["sky_zen"] as Vector3).length(), "a darker sky in the water at night")
	assert_eq(float(day["sky_day"]), 1.0)


func test_state_texture_carries_lake_murk() -> void:
	var c: int = _lake[0]
	_cells.junk[c] = 0.8
	_cells.refresh_all()
	assert_almost_eq(_cells.image.get_pixel(c % SphereCells.TEX_W, c / SphereCells.TEX_W).r, 0.8, 0.01, "a lake cell's junk is in the red channel")


func _water_life(river: Dictionary = {}) -> WaterLife:
	var sw := _water()
	sw.cells = SphereCells.new(_grid.cell_count())
	for c: int in _lake:
		sw.cells.state[c] = 5
		sw.cells.junk[c] = 0.65
	var globe := OrbitPlanet.new()
	autofree(globe)
	globe.bellford = river
	var life := WaterLife.new()
	sw.add_child(life)
	life.setup(sw, globe)
	for c: int in _lake:
		life.add_cell(c)
	return life


func test_a_sweep_opens_only_the_reeds_rooted_on_that_bank() -> void:
	var life := _water_life()
	var count := life.piece_counts()
	assert_gt(count[0], 0)
	assert_eq(count[1], 0)
	assert_gt(life._banks.size(), 1)
	var bank: int = life._banks.keys()[0]
	life.cells.set_junk(bank, 0.2)
	life._process(3.0)
	assert_eq(life.piece_counts(), count)
	life.cells.set_junk(bank, 0.0)
	life._process(0.8)
	var shoots: int = 0
	for c: int in _lake:
		for pc: WaterLife.Piece in life._cell[c]:
			if pc.bank == bank:
				shoots += 1
				assert_eq(pc.kind, WaterLife.REED)
				assert_between(pc.p, 0.1, 0.9, "sprouting while Lumi is passing")
			elif pc.thr < 0.0:
				assert_eq(pc.p, 0.0, "the opposite edge and the lilies wait")
	life._process(2.0)
	assert_gt(shoots, 0)
	assert_eq(life.piece_counts(), PackedInt32Array([count[0], shoots, 0]))
	assert_eq(life.water.fish_count(), 0)
	assert_true(life._active.is_empty())


func test_reeds_survive_streaming_and_water_cleanup_keeps_the_second_reward() -> void:
	var life := _water_life()
	var bank: int = life._banks.keys()[0]
	var layers := life._top.duplicate()
	life.cells.set_junk(bank, 0.0)
	life._process(2.0)
	var count := life.piece_counts()
	for c: int in _lake:
		life.remove_cell(c)
	assert_true(life._banks.is_empty())
	life.cells.set_flag(bank, SphereCells.F_VISITED)
	assert_true(life._active.is_empty(), "no stale water cells to animate")
	for c: int in _lake:
		life.add_cell(c)
	assert_eq(life._top, layers, "same slots on return")
	assert_eq(life.piece_counts(), count, "a cleared bank returns fully grown")
	for c: int in _lake:
		life.cells.set_junk(c, 0.0)
	life._process(7.0)
	assert_eq(life.piece_counts()[0], 0, "floating debris is gone now")
	assert_gt(life.piece_counts()[1], count[1], "lilies and the rest of the shore return")
	assert_eq(life.get_child_count(), WaterLife.KIND_COUNT, "no extra batches")
	assert_lte(life._mm[WaterLife.REED].mesh.get_faces().size(), 40 * 3, "room for the extra west bank reeds")


func test_the_site_border_can_grow_but_the_station_yard_stays_bare() -> void:
	var life := _water_life()
	var bank: int = life._banks.keys()[0]
	var yard: int = life._banks.keys()[1]
	for c: int in _lake:
		life.remove_cell(c)
	life.cells.set_flag(bank, SphereCells.F_SITE)
	life.cells.set_flag(yard, SphereCells.F_SITE)
	life.cells.set_flag(yard, SphereCells.F_HUB)
	life.cells.set_junk(bank, 0.0)
	life.cells.set_junk(yard, 0.0)
	for c: int in _lake:
		life.add_cell(c)
	assert_true(life._banks.has(bank))
	assert_false(life._banks.has(yard))
	assert_gt(life.piece_counts()[1], 0)


func test_bridge_filters_only_reeds_under_the_span() -> void:
	var lake := _water_life()
	var root: Vector3 = Vector3.ZERO
	for c: int in _lake:
		for pc: WaterLife.Piece in lake._cell[c]:
			if pc.kind == WaterLife.REED:
				root = pc.xf.origin
				break
	assert_ne(root, Vector3.ZERO)
	var river := BellfordRiver.frame(root.normalized(), _terrain.R)
	river.merge({"N": Vector2.RIGHT, "T": Vector2.DOWN, "bridge": {"a": -10.0, "b": 10.0}})
	var bridge := _water_life(river)
	assert_lt(bridge._top[WaterLife.REED], lake._top[WaterLife.REED])
	assert_gt(bridge._top[WaterLife.REED], 0)
	for k: int in WaterLife.KIND_COUNT:
		if k != WaterLife.REED:
			assert_eq(bridge._top[k], lake._top[k], "keeping the span clear leaves floating pieces in place")


func test_a_settled_river_is_visible_on_the_first_frame_of_continue() -> void:
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = _grid
	globe.terrain = _terrain
	var st: SphereStreamer = autofree(SphereStreamer.new())
	globe.streamer = st
	var first := PackedInt32Array([_lake[0], _lake[1], _lake[2]])
	var saved := _cells.to_dict()
	for after_load: bool in [false, true]:
		globe.cells = SphereCells.new(_grid.cell_count()) if after_load else _cells
		if after_load:
			assert_true(globe.cells.apply_dict(saved))
		# The landing finishes before the water and its signal listener exist.
		st._near = first
		var sw := SphereWater.new()
		add_child(sw)
		sw.setup_globe(globe)
		var life := sw.get_node("WaterLife") as WaterLife
		assert_eq(sw.count(), 3, "first frame on the bank")
		assert_eq(life.count(), 3, "floating trash arrives with its water")
		for c: int in first:
			assert_true(sw._cell.has(c))
		st.near_changed.emit(PackedInt32Array([_lake[3]]), PackedInt32Array([_lake[0]]))
		assert_eq(sw.count(), 3, "moving one cell streams one replacement")
		assert_true(sw._cell.has(_lake[3]))
		assert_false(sw._cell.has(_lake[0]))
		assert_eq(life.count(), 3)
		sw.free()


func test_loaded_water_follows_quality_without_rebuilding_the_lake() -> void:
	var sw := _water()
	var old_quality: int = Settings.quality
	sw._apply_quality(Settings.Quality.HIGH)
	sw._build(_lake[0])
	var tile := sw._cell[_lake[0]] as MeshInstance3D
	var material := tile.material_override as ShaderMaterial
	for preset: int in [Settings.Quality.ULTRA, Settings.Quality.MEDIUM, Settings.Quality.LOW, Settings.Quality.HIGH]:
		Settings.quality = preset
		sw.sync_sky()
		var path := "mirror_water" if preset >= Settings.Quality.HIGH else "sphere_water"
		assert_eq(material.shader.resource_path, "res://planet/sites/" + path + ".gdshader")
		assert_eq(material.get_shader_parameter("ripple_far"), SphereWater.RIPPLE_FAR[preset])
		assert_same(tile, sw._cell[_lake[0]])
		assert_same(material, tile.material_override)
	Settings.quality = old_quality


## [soft-edges] Clean water beside dirty water: no hard step at the edge between two hexes.
func test_neighbouring_hexes_meet_at_one_clarity() -> void:
	var sw: SphereWater = _water()
	var was: Array = _lake.map(func(c: int) -> float: return _cells.junk[c])
	for i: int in _lake.size():
		_cells.junk[_lake[i]] = float(i % 4) / 3.0
	for c: int in _lake:
		sw._build(c)
	sw._flush_rims()
	var seen: Dictionary = {}  # corner or edge middle -> the clarity the first hex shows there
	var shared: int = 0
	for c: int in _lake:
		var corners: PackedVector3Array = _grid.corners(c)
		var rim: PackedFloat32Array = sw._rim_of(c)
		for k: int in corners.size():
			var mid: Vector3 = (corners[k] + corners[(k + 1) % corners.size()]).normalized()
			for at: Array in [[corners[k], rim[2 * k]], [mid, rim[2 * k + 1]]]:
				var key: Vector3i = Vector3i(((at[0] as Vector3) * 1.0e5).round())
				if seen.has(key):
					shared += 1
					assert_almost_eq(float(at[1]), float(seen[key]), 0.0001, "both hexes show the same water there")
				seen[key] = at[1]
	assert_gt(shared, 60)
	var mi: MeshInstance3D = sw._cell[_lake[0]]
	var rim0: PackedFloat32Array = sw._rim_of(_lake[0])
	assert_eq(mi.get_instance_shader_parameter("rim_c"), Vector4(rim0[8], rim0[9], rim0[10], rim0[11]))
	assert_eq(mi.get_instance_shader_parameter("clarity"), SphereWater.clearness(_cells.junk[_lake[0]]), "its middle keeps its own")
	for i: int in _lake.size():
		_cells.junk[_lake[i]] = was[i]


func test_a_cleaned_hex_takes_its_neighbours_rims_along() -> void:
	var sw: SphereWater = _water()
	for c: int in _lake:
		sw._build(c)
	sw._flush_rims()
	var nb: MeshInstance3D = sw._cell[_lake[1]]
	var before: Array = ["rim_a", "rim_b", "rim_c"].map(func(p: String) -> Variant: return nb.get_instance_shader_parameter(p))
	var was: float = _cells.junk[_lake[0]]
	_cells.junk[_lake[0]] = 0.0
	sw._tint(_lake[0])
	for i: int in 100:
		sw._ease_clarity(0.05)
		sw._flush_rims()
	assert_ne(["rim_a", "rim_b", "rim_c"].map(func(p: String) -> Variant: return nb.get_instance_shader_parameter(p)), before)
	assert_true(sw._rims.is_empty(), "and then it rests")
	_cells.junk[_lake[0]] = was


## Ducks and turtles are set on the surface by SphereWater.fan_r: it is the one that is drawn.
func test_a_swimmer_is_set_on_the_drawn_surface() -> void:
	var sw: SphereWater = _water()
	var off_land: float = 0.0
	for c: int in _lake.slice(0, 6):
		sw._build(c)
		var mi: MeshInstance3D = sw.get_child(-1)
		var tris: TriangleMesh = mi.mesh.generate_triangle_mesh()
		var inv: Transform3D = mi.transform.affine_inverse()
		var points: PackedVector3Array = SphereWater.fan(_grid, _terrain, c)
		var up: Basis = SphereGrid.frame(_grid.centers[c])
		for k: int in 24:
			var d: Vector3 = (_grid.centers[c] * _terrain.R + (up * Vector3(cos(k * 2.4), 0, sin(k * 2.4))) * (0.4 + k * 0.17)).normalized()
			var hit: Dictionary = tris.intersect_ray(inv * (d * (_terrain.R + 50.0)), inv.basis * -d)
			assert_false(hit.is_empty())
			if hit.is_empty():
				continue
			var drawn: float = (mi.transform * (hit["position"] as Vector3)).length()
			assert_almost_eq(SphereWater.fan_r(points, d), drawn, 0.004)
			off_land = maxf(off_land, absf(_terrain.ground(d).length() - SphereWater.BELOW_LAND - drawn))
	gut.p("the land's own curve is up to %.3f m off it" % off_land)


## Rime's lakes and seas are sheets of ice: slicks of dirty foam lay on them as flat beige patches with sharp
## edges, drums bobbed in them, reeds and lily pads grew through and fish jumped out.
func test_nothing_floats_grows_or_jumps_on_ice() -> void:
	var before: String = PlanetCfg.current
	for planet: String in ["rime", "verdance", "ochre", "tidewell", "anvil"]:
		PlanetCfg.current = planet
		var frozen: bool = planet == "rime"
		assert_eq(SphereWater.ice() > 0.5, frozen, planet)
		var life := _water_life()
		assert_eq(life.piece_counts()[0] == 0, frozen, planet + ": junk afloat")
		for c: int in _lake:
			life.cells.set_junk(c, 0.0)
		life._process(7.0)
		assert_eq(life.piece_counts()[1] == 0, frozen, planet + ": reeds and lily pads")
		life.water._build(_lake[0])
		assert_eq(life.water.fish_count() == 0, frozen, planet + ": fish")
	PlanetCfg.current = before
