extends GutTest
## Ochre's cacti and their flowers, the sand that runs over the haul roads and the furrow behind Lumi
## (planet/planets/ochre/ochre_hinter_cacti.gd, ochre_land_blooms.gd, ochre_land_air.gd,
## ochre_land_marks.gd): in their places, few and cheap, and right after a load. How they look can only
## be seen in the drawn game.

const DIR: String = "res://planet/planets/ochre/"

static var land: OchreHinter
static var world: Node3D


func before_all() -> void:
	world = Node3D.new()
	add_child(world)
	var grid := SphereGrid.for_freq(40, 20.0)
	var terrain := SphereTerrain.new(grid)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var step: float = 620.0 / terrain.R
	var hubs: Array[Vector3] = [Vector3.UP, Vector3(sin(step), cos(step), 0), Vector3(0, cos(step), sin(step))]
	land = OchreHinter.new()
	world.add_child(land)
	land.setup(grid, terrain, cells, hubs, 4471, null)
	land._finish_plan()
	land.set_process(false)


func after_all() -> void:
	world.free()
	land = null


func after_each() -> void:
	land.focus = null
	_all_clean(true)


func _all_clean(clean: bool) -> void:
	land.cells.state.fill(1 if clean else 0)
	land.cells.junk.fill(0.0 if clean else 1.0)


func _cacti() -> PackedInt32Array:
	var out := PackedInt32Array()
	for id: int in land._kt.size():
		if land._kinds[land._kt[id]] in [OchreHinterCacti.TALL, OchreHinterCacti.PEAR]:
			out.append(id)
	return out


func _fill(at: Vector3) -> void:
	land._begin_fill(at)
	for k: int in 20000:
		if land._phase == 0:
			return
		land._fill_step()


func _blooms() -> OchreLandBlooms:
	return land.get_node("Blooms") as OchreLandBlooms


func _marks() -> OchreLandMarks:
	return land.get_node("Marks") as OchreLandMarks


# --- Cacti -------------------------------------------------------------------------------------

func test_cacti_stand_beside_the_roads_and_nothing_older_has_moved_for_them() -> void:
	var ids: PackedInt32Array = _cacti()
	assert_gt(ids.size(), 8)
	assert_eq(ids[0], land._kt.size() - ids.size(), "planned after everything else")
	var r: float = land.terrain.R
	var nearest: float = INF
	var furthest: float = 0.0
	var off_ground: float = 0.0
	var camp: float = INF
	for id: int in ids:
		var at: Vector3 = land._xt[id].origin
		var dir: Vector3 = at.normalized()
		var road: float = INF
		for line: PackedVector3Array in land.roads:
			for p: Vector3 in line:
				road = minf(road, p.distance_to(dir) * r)
		nearest = minf(nearest, road)
		furthest = maxf(furthest, road)
		off_ground = maxf(off_ground, absf(at.length() - land.mesh_ground(dir).length()))
		for c: Array in land.places("camp", dir):
			camp = minf(camp, (c[0] as Vector3).angle_to(dir) * r)
		assert_false(land._is_shore(land.grid.cell_at(dir)))
		assert_gt(land._pad_gap(dir), 20.0, "off a base's pad")
		assert_true(id in land._solid_by_cell[land._cell[id]], "Lumi and the junk go round it")
	assert_between(nearest, 6.0, 12.0, "clear of a haul truck and in sight of the road")
	assert_lt(furthest, 26.0)
	assert_lt(off_ground, 0.02)
	assert_gt(camp, OchreHinterCacti.CAMP_CLEAR_M - 8.0, "the camps keep their free ground")


func test_a_cactus_is_one_cheap_draw_call() -> void:
	for kind: String in [OchreHinterCacti.TALL, OchreHinterCacti.PEAR]:
		for tidy: bool in [true, false]:
			var m: ArrayMesh = OchreHinterProps.mesh(kind, tidy)
			assert_eq(m.get_surface_count(), 1, kind)
			assert_eq(m.surface_get_material(0), OchreHinterKit.material("bone", false), "no material of its own")
			@warning_ignore("integer_division")
			assert_between(m.surface_get_array_index_len(0) / 3, 300, 2300, "%s near" % kind)
			@warning_ignore("integer_division")
			assert_between(OchreHinterProps.mesh_far(kind, tidy).surface_get_array_index_len(0) / 3, 20, 200, "%s far" % kind)
		var clean: AABB = OchreHinterProps.mesh(kind, true).get_aabb()
		assert_gt(clean.end.y, OchreHinterProps.mesh(kind, false).get_aabb().end.y - 0.02, "%s stands no lower once it is clean" % kind)
		assert_almost_eq(OchreHinterProps.mesh_far(kind, true).get_aabb().end.y, clean.end.y, 0.3, "%s does not shrink from afar" % kind)


func test_every_flower_grows_on_its_plant() -> void:
	for kind: String in [OchreHinterCacti.TALL, OchreHinterCacti.PEAR]:
		var v: PackedVector3Array = OchreHinterProps.mesh(kind, true).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var spots: Array = OchreHinterCacti.blooms(kind)
		assert_between(spots.size(), 6, 30, kind)
		var worst: float = 0.0
		for s: Array in spots:
			var t: Transform3D = s[0]
			var best: float = INF
			for p: Vector3 in v:
				best = minf(best, p.distance_to(t.origin))
			worst = maxf(worst, best)
			assert_gt(t.basis.y.normalized().y, -0.3, "it looks up or out")
		assert_lt(worst, 0.09, kind)


# --- Flowers -----------------------------------------------------------------------------------

func test_flowers_open_where_the_ground_turns_clean_and_are_open_after_a_load() -> void:
	var b: OchreLandBlooms = _blooms()
	var at: Vector3 = land._xt[_cacti()[0]].origin
	_all_clean(false)
	_fill(at)
	assert_eq(b.multimesh.instance_count, 0, "none on dirty ground")
	assert_false(b.visible, "and nothing is drawn for them")
	assert_false(b.is_processing())
	_all_clean(true)
	_fill(at)
	var n: int = b.multimesh.instance_count
	assert_between(n, 6, OchreLandBlooms.MOST)
	assert_true(b.visible)
	assert_true(b.is_processing(), "it opens them")
	assert_gte(b._begins[0], 0.0, "they begin as buds")
	for k: int in 40:
		if b.is_processing():
			b._process(0.5)
	assert_false(b.is_processing(), "open for good: no more work")
	assert_eq(b.multimesh.instance_count, n)
	for t: float in b._begins:
		assert_lt(t, 0.0)
		if t >= 0.0:
			break
	# A load: a new set of flowers on ground that was clean before it looked.
	var again := OchreLandBlooms.make(land)
	add_child_autofree(again)
	again.lay()
	assert_eq(again.multimesh.instance_count, n)
	assert_eq(again._begins, b._begins, "open at once")
	assert_eq(again._xf, b._xf, "and in the same places")


func test_flowers_near_lumi_only() -> void:
	var b: OchreLandBlooms = _blooms()
	var at: Vector3 = land._xt[_cacti()[0]].origin
	_fill(at)
	var far: float = 0.0
	for t: Transform3D in b._xf:
		far = maxf(far, t.origin.distance_to(at))
	assert_lt(far, OchreLandBlooms.NEAR_M + 4.0)
	assert_gt(OchreLandBlooms.NEAR_LOW_M, OchreHinter.REBUILD_M + 15.0, "laid anew before he could stand beside a bare one")
	@warning_ignore("integer_division")
	assert_lt(OchreLandBlooms.flower().surface_get_array_index_len(0) / 3, 40)


# --- Sand on the wind --------------------------------------------------------------------------

func test_the_weather_decides_how_the_sand_blows() -> void:
	assert_almost_eq(OchreLandAir.strength(1.0, 1.0), OchreLandAir.BREEZE, 0.001)
	assert_almost_eq(OchreLandAir.goal(null), OchreLandAir.BREEZE, 0.001)
	var winds: Dictionary = {}
	for s: Dictionary in PlanetWeather.load_cfg("ochre")["spells"]:
		winds[s["id"]] = OchreLandAir.strength(float(s.get("wind", 1.0)), 1.0)
	assert_almost_eq(float(winds["sand_drift"]), 1.0, 0.01)
	assert_almost_eq(float(winds["heat_still"]), OchreLandAir.STILL, 0.001)


func test_the_wind_reaches_the_roads_and_is_sent_only_when_it_changes() -> void:
	var lumi := Node3D.new()
	world.add_child(lumi)
	var line: PackedVector3Array = land.roads[0]
	@warning_ignore("integer_division")
	lumi.global_position = land.mesh_ground(line[line.size() / 2])
	_fill(lumi.global_position)
	land.focus = lumi
	var air := land.get_node("Air") as OchreLandAir
	air.step(0.25)
	var mat := land._road_mm.multimesh.mesh.surface_get_material(0) as ShaderMaterial
	assert_almost_eq(float(mat.get_shader_parameter("blow")), OchreLandAir.BREEZE * (0.5 if Settings.reduced_motion else 1.0), 0.01)
	var wind: Vector3 = mat.get_shader_parameter("wind")
	assert_almost_eq(wind.length(), 1.0, 0.001)
	assert_lt(absf(wind.dot(lumi.global_position.normalized())), 0.001, "level with the ground")
	var was: int = air.sent
	for k: int in 20:
		air.step(0.25)
	assert_eq(air.sent, was, "steady air costs nothing")
	land.focus = null
	lumi.free()


## The road's shader leaves out work it cannot show, and these names are what the scripts send.
func test_the_shaders_compile_and_know_what_is_sent() -> void:
	var want: Dictionary = {"ochre_haul_road": ["blow", "wind", "pace", "fine_sand"], "ochre_land_plain": ["bloom", "now", "awake"],
		"ochre_land_mark": ["now", "life", "head", "count"]}
	for file: String in want:
		var sh: Shader = load(DIR + file + ".gdshader")
		var names: Array = sh.get_shader_uniform_list().map(func(u: Dictionary) -> String: return str(u["name"]))
		for u: String in want[file]:
			assert_has(names, u, file)
	assert_string_contains((load(DIR + "ochre_land_plain.gdshader") as Shader).code, "OPEN_S = %.1f;" % OchreLandBlooms.OPEN_S)
	assert_has(PlanetFiles.read("ochre", "preload.json").get("shaders", []), DIR + "ochre_land_mark.gdshader", "made ready behind the loading screen")


# --- The furrow behind Lumi --------------------------------------------------------------------

## Lumi goes along the middle of road 0 from point i to point j, `up_m` over the ground.
func _walk(m: OchreLandMarks, i: int, j: int, up_m: float = 0.1, dt: float = 1.0 / 30.0) -> Vector3:
	var line: PackedVector3Array = land.roads[0]
	var pos := Vector3.ZERO
	for k: int in range(i, j):
		for s: int in 10:
			var dir: Vector3 = line[k].lerp(line[k + 1], s / 10.0).normalized()
			pos = land.mesh_ground(dir) + dir * up_m
			m.follow(pos, dt)
	return pos


func test_lumi_leaves_a_furrow_that_the_wind_fills() -> void:
	var m: OchreLandMarks = OchreLandMarks.make(land, null)
	add_child_autofree(m)
	m.set_process(false)
	assert_false(m.visible)
	var pos: Vector3 = _walk(m, 20, 25)
	assert_between(m.made, 32, 46, "one every half metre of 20")
	assert_true(m.visible)
	assert_eq(m._alive, mini(m.made, m._n))
	var up: Vector3 = m._at.origin.normalized()
	assert_almost_eq(m._at.origin.length(), land.mesh_ground(up).length(), 0.08, "on the ground")
	assert_gt(m._at.basis.y.normalized().dot(up), 0.8, "and flat on it")
	var made: int = m.made
	for k: int in int(OchreLandMarks.LIFE_S) + 4:
		m.follow(pos, 1.0)
	assert_eq(m.made, made, "none while he stands")
	assert_eq(m._alive, 0)
	assert_false(m.visible, "nothing left to draw")
	_walk(m, 25, 27)
	assert_true(m.visible, "and it begins again")


func test_the_furrow_stays_short() -> void:
	var m: OchreLandMarks = OchreLandMarks.make(land, null)
	add_child_autofree(m)
	m.set_process(false)
	_walk(m, 10, 40)
	assert_gt(m.made, m._n)
	assert_eq(m._alive, m._n, "a ring: the oldest gives its place")
	assert_eq(m.multimesh.instance_count, m._n)
	var was: int = Settings.quality
	Settings.quality = 0
	var low: OchreLandMarks = OchreLandMarks.make(land, null)
	Settings.quality = was
	assert_eq(low._n, OchreLandMarks.COUNT_LOW)
	low.free()


## The marks keep their seconds in half floats, which grow coarse: the clock must start anew on the way.
func test_a_long_walk_keeps_the_marks_clock_small() -> void:
	var m: OchreLandMarks = OchreLandMarks.make(land, null)
	add_child_autofree(m)
	m.set_process(false)
	for k: int in 2:  # five minutes at a metre a second, never standing still
		_walk(m, 10, 50, 0.1, 0.4)
	assert_gt(m._alive, 0)
	assert_lt(m._now, OchreLandMarks.WRAP_S + 1.0, "wound back")
	assert_between(m._now - m._born[m._tail], 0.0, OchreLandMarks.LIFE_S + 1.0, "the oldest mark has kept its age")
	assert_between(m._now - m._born[m._head], -0.01, 2.0, "and so has the newest")  # kept in 32 bits: a hair of rounding


func test_no_furrow_in_the_air_on_a_pad_on_water_or_after_a_jump() -> void:
	var m: OchreLandMarks = OchreLandMarks.make(land, null)
	add_child_autofree(m)
	m.set_process(false)
	_walk(m, 20, 24, 3.0)
	assert_eq(m.made, 0, "in the air")
	var line: PackedVector3Array = land.roads[0]
	m.follow(land.mesh_ground(line[40]), 0.03)
	m.follow(land.mesh_ground(line[60]), 0.03)
	assert_eq(m.made, 0, "he was put somewhere else")
	assert_eq(m._depth(land.hub_dirs[1]), 0.0, "a base's pad")
	var c: int = land.grid.cell_at(line[30])
	var was: int = land.cells.state[c]
	land.cells.state[c] = OchreHinter.WATER
	assert_eq(m._depth(line[30]), 0.0, "water")
	land.cells.state[c] = was
	assert_eq(m._depth(line[30]), 1.0, "the road's dust")
	var off: Vector3 = land._off(line[30], line[30].cross(line[31] - line[30]).normalized() * 14.0)
	assert_lt(m._depth(off), 1.0, "clean ground holds better")
