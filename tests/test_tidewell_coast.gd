extends GutTest
## [tw-sea] The rocks and coast pieces of Tidewell's outskirts: how many triangles each look costs,
## that nothing hangs in the air, that rocks keep off the boat lanes and leave the middle of
## every water hex free, and that the pieces' light turns with them.

const Plan := preload("res://planet/planets/tidewell/outskirts_plan.gd")
const Meshes := preload("res://planet/planets/tidewell/outskirts_meshes.gd")
const Field := preload("res://planet/planets/tidewell/outskirts_field.gd")
const FREQ: int = 60

const AT_SEA: Array[int] = [Plan.K_STACK, Plan.K_SKERRY, Plan.K_SEAMARK, Plan.K_PONTOON]
const ON_LAND: Array[int] = [Plan.K_MARK, Plan.K_ROCKS, Plan.K_RIBS, Plan.K_DRIFT, Plan.K_FENCE, Plan.K_POTS, Plan.K_MARRAM]

static var _plan_made: Plan


func _plan() -> Plan:
	if _plan_made != null:
		return _plan_made
	var grid := SphereGrid.for_freq(FREQ, GlobeSpec.HEX_M)
	var terrain := SphereTerrain.new(grid, 4471)
	var cells := SphereCells.new(grid.cell_count())
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 1.6
	for c: int in grid.cell_count():
		cells.state[c] = 5 if noise.get_noise_3dv(grid.centers[c]) < 0.08 else 0
	var hubs: Array[Vector3] = [Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0.2, 0).normalized()]
	_plan_made = Plan.new()
	_plan_made.setup(grid, terrain, cells, hubs, 4471)
	return _plan_made


func _tris(m: ArrayMesh) -> int:
	var n: int = 0
	for s: int in m.get_surface_count():
		var a: Array = m.surface_get_arrays(s)
		n += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


func test_every_look_builds_and_the_far_one_is_light() -> void:
	for k: int in AT_SEA + ON_LAND + [Plan.K_SHACK, Plan.K_SHED]:
		for v: int in Plan.VARIANTS[k]:
			for restored: bool in [false, true]:
				var near: ArrayMesh = Meshes.build(k, v, restored)
				var far: ArrayMesh = Meshes.build(k, v, restored, true)
				var what: String = "%s %d %s" % [Plan.NAMES[k], v, "restored" if restored else "ruin"]
				assert_gt(_tris(near), 100, what + " is there")
				assert_lt(_tris(near), 16000, what + ": near triangles")
				assert_lt(_tris(far), 1500, what + ": far triangles")
				assert_lt(near.get_aabb().position.y, 0.0, what + " reaches into the ground or the water")
				# The far build has the same outline, or it would jump as Lumi walks up.
				assert_almost_eq(far.get_aabb().end.y, near.get_aabb().end.y, 1.2, what + ": as tall far off")


func test_every_new_kind_stands_somewhere_on_the_ground_or_the_sea() -> void:
	var p: Plan = _plan()
	var seen: Dictionary = {}
	var floating: int = 0
	var in_lane: int = 0
	var blocked_middle: int = 0
	var half_on_land: int = 0
	var free_m: float = float((p.cfg["sea"] as Dictionary)["lane_free_m"])
	for c: int in p.grid.cell_count():
		for e: Array in p.decide(c):
			var k: int = e[0]
			if k not in AT_SEA and k not in ON_LAND:
				continue
			seen[k] = int(seen.get(k, 0)) + 1
			var at: Vector3 = (e[1] as Transform3D).origin
			var d: Vector3 = at.normalized()
			var ground: float = p.sea_h(d) if k in AT_SEA else p.terrain.height(d)
			if absf(at.length() - p.terrain.R - ground) > (0.2 if k in AT_SEA else 0.75):
				floating += 1
			if k not in AT_SEA:
				continue
			for o: int in p.grid.cells_around(p.grid.cell_at(d), 1):
				var to_middle: float = p.grid.centers[o].angle_to(d) * p.terrain.R
				if k == Plan.K_STACK and int(e[3]) == Plan.ARCH:
					continue
				if to_middle < (e[2] as Vector2).x * 0.5 + 2.0:
					blocked_middle += 1
			if p.lane_m(d) < free_m:
				in_lane += 1
			if not p.is_water(p.grid.cell_at(d)):
				half_on_land += 1
	for k: int in AT_SEA + ON_LAND:
		assert_gt(int(seen.get(k, 0)), 0, "%s stands somewhere" % Plan.NAMES[k])
	gut.p(str(seen))
	assert_eq(floating, 0, "nothing hangs over the ground or the water")
	assert_eq(in_lane, 0, "no rock in a channel or on the way between two bases")
	assert_eq(blocked_middle, 0, "the trash in the middle of a water hex can be reached")
	assert_eq(half_on_land, 0, "sea rocks stand in the sea")


func test_an_arch_has_two_legs_and_a_way_through() -> void:
	var legs: Array = Field._solid_parts([Plan.K_STACK, Transform3D.IDENTITY, Vector2(27, 10), Plan.ARCH, 14.0, 0])
	assert_eq(legs.size(), 2)
	var free: float = float(legs[1][0]) - float(legs[0][0]) - ((legs[0][1] as Vector2).x + (legs[1][1] as Vector2).x) * 0.5
	assert_gt(free, 8.0, "a boat goes through")


func test_the_light_turns_with_each_piece() -> void:
	# In fragment() MODEL_MATRIX leaves out a MultiMesh instance's turn: the kit's shader is changed
	# by its text, so a new wording there must not slip by unseen.
	var code: String = Meshes.kit_shader().code
	assert_true("to_world = mat3(MODEL_MATRIX);" in code, "the turn is taken in vertex()")
	assert_true("vec4(to_world * on, 0.0)" in code, "and used for the light")
	assert_eq(code.count("MODEL_MATRIX"), 1, "nothing else reads it")
