extends GutTest
## [tw-sea] The sea round Tidewell's outskirts (planet/planets/tidewell/sea_looks.gd, and RIDE and WET in
## outskirts_meshes.gd): white water and mirrored lamps lie on the water and nowhere else, there is only so
## much of them and less on Low, what floats rides and what is aground does not.

const Plan := preload("res://planet/planets/tidewell/outskirts_plan.gd")
const Meshes := preload("res://planet/planets/tidewell/outskirts_meshes.gd")
const Field := preload("res://planet/planets/tidewell/outskirts_field.gd")
const Looks := preload("res://planet/planets/tidewell/sea_looks.gd")

var _quality: int


func before_each() -> void:
	_quality = Settings.quality


func after_each() -> void:
	Settings.quality = _quality


func _world(clean: bool = false) -> Dictionary:
	var grid := SphereGrid.for_freq(40, GlobeSpec.HEX_M)
	var terrain := SphereTerrain.new(grid, 4471)
	var cells := SphereCells.new(grid.cell_count())
	var noise := FastNoiseLite.new()
	noise.seed = 4471
	noise.frequency = 2.2
	for c: int in grid.cell_count():
		cells.state[c] = 5 if noise.get_noise_3dv(grid.centers[c]) < 0.06 else (1 if clean else 0)
		if clean:
			cells.junk[c] = 0
	var hubs: Array[Vector3] = [Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0.2, 0).normalized()]
	return {"planet": null, "grid": grid, "terrain": terrain, "cells": cells, "hubs": hubs, "seed": 4471, "keep_out": null, "focus": null}


func _plan(w: Dictionary) -> Plan:
	var p := Plan.new()
	p.setup(w["grid"], w["terrain"], w["cells"], w["hubs"], 4471)
	return p


## The field settled round the first pier of the plan.
func _field_by_a_pier(clean: bool) -> Node3D:
	var w: Dictionary = _world(clean)
	var p: Plan = _plan(w)
	var at := Vector3.INF
	for c: int in p.grid.cell_count():
		for e: Array in p.decide(c):
			if int(e[0]) == Plan.K_PIER and at == Vector3.INF:
				at = (e[1] as Transform3D).origin
	assert_ne(at, Vector3.INF, "a pier stands somewhere")
	var focus := Node3D.new()
	add_child_autofree(focus)
	focus.global_position = at
	w["focus"] = focus
	return _settled_field(w)


func _settled_field(w: Dictionary) -> Node3D:
	var field: Node3D = Field.new()
	add_child_autofree(field)
	field.call("setup", w)
	for _i: int in 600:
		field.call("_process", 0.02)
	assert_true(bool(field.call("is_settled")))
	return field


func _uniforms(s: Shader) -> Array:
	return s.get_shader_uniform_list().map(func(u: Dictionary) -> String: return u["name"])


func test_the_shaders_hold_together() -> void:
	var code: String = Meshes.kit_shader().code
	for part: String in [Meshes.RIDE_VARS, Meshes.RIDE, Meshes.WET, Meshes.SKIN]:
		assert_eq(code.count(part), 1, "went into the kit's shader once: " + part.left(40).strip_edges())
	# A shader that does not compile has no uniforms.
	assert_has(_uniforms(Meshes.kit_shader()), "skin_on")
	assert_has(_uniforms(Meshes.kit_shader()), "base_alb")
	assert_has(_uniforms(Looks.FOAM), "light")
	assert_has(_uniforms(Looks.LAMPS), "tones")


func test_all_of_a_floating_piece_moves_as_one() -> void:
	for k: int in Field.RIDES:
		for v: int in Plan.VARIANTS[k]:
			for look: int in 4:
				var m: ArrayMesh = Meshes.build(k, v, look & 1 == 1, look & 2 == 2)
				for s: int in m.get_surface_count():
					var mat := m.surface_get_material(s) as ShaderMaterial
					assert_true(mat != null and mat.shader == Meshes.kit_shader(), "%s %d %d: surface %s rides with the rest" % [Plan.NAMES[k], v, look, m.surface_get_name(s)])


func test_a_scanned_model_can_wear_the_same_shader() -> void:
	var pic := GradientTexture2D.new()
	var m := StandardMaterial3D.new()
	m.albedo_texture = pic
	assert_null(Meshes._skinned(m), "not without all three pictures")
	m.normal_texture = pic
	m.roughness_texture = pic
	m.albedo_color = Color(0.5, 0.6, 0.7)
	var worn: ShaderMaterial = Meshes._skinned(m)
	assert_eq(worn.shader, Meshes.kit_shader())
	assert_true(worn.get_shader_parameter("skin_on"))
	assert_eq(worn.get_shader_parameter("base_tint"), Color(0.5, 0.6, 0.7))
	assert_eq(Meshes._skinned(m), worn, "one material for one model")
	# The shader leaves out what faces away; a model seen from both sides gets its inside as well.
	var box := BoxMesh.new()
	var inside: Array = Meshes._inside_out(box, 0).surface_get_arrays(0)
	var a: Array = box.surface_get_arrays(0)
	assert_eq((inside[Mesh.ARRAY_INDEX] as PackedInt32Array).size(), (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size())
	for t: int in range(0, (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size(), 3):
		var faces: Array[Vector3] = []
		for from: Array in [a, inside]:
			var v: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
			var i: PackedInt32Array = from[Mesh.ARRAY_INDEX]
			faces.append((v[i[t + 1]] - v[i[t]]).cross(v[i[t + 2]] - v[i[t]]).normalized())
		assert_almost_eq(faces[0].dot(faces[1]), -1.0, 0.001, "triangle %d faces the other way" % (t / 3))


func test_what_floats_rides_and_what_is_aground_does_not() -> void:
	var field: Node3D = _field_by_a_pier(false)
	var p: Plan = field.get("plan")
	var seen: Dictionary = {}
	var wrong: int = 0
	var off: float = 0.0
	for c: int in p.grid.cell_count():
		for e: Array in p.decide(c):
			var k: int = e[0]
			var own: Color = field.call("_custom_of", e, c)
			var wet: bool = p.is_water(c) and Plan.WHERE[k] != 0 and not int(e[5]) & Plan.F_WRECKED
			if (own.b > 0.0) != wet:
				wrong += 1
			if wet:  # the wet edge is drawn at the piece's own zero: the waterline must be there
				var at: Vector3 = (e[1] as Transform3D).origin
				off = maxf(off, absf(at.length() - p.terrain.R - p.sea_h(at.normalized())))
			if own.r > 0.0:
				seen[k] = true
	assert_eq(wrong, 0, "in the sea or not, afloat or a wreck")
	assert_lt(off, 0.13, "each stands in the water up to its own zero")
	for k: int in [Plan.K_BUOY, Plan.K_BOAT, Plan.K_FLOATS]:
		assert_has(seen, k, "a %s rides the waves" % Plan.NAMES[k])


## Measured against the hexes of water the game itself lays, not against this file's own sums.
func test_the_surface_is_the_one_the_game_draws() -> void:
	var w: Dictionary = _world()
	var p: Plan = _plan(w)
	var looks: Node3D = autofree(Looks.new())
	looks.plan = p
	var sea: SphereWater = autofree(SphereWater.new())
	sea.grid = w["grid"]
	sea.terrain = w["terrain"]
	sea.cells = w["cells"]
	var done: int = 0
	var worst: float = 0.0
	for c: int in range(0, p.grid.cell_count(), 97):
		if not p.is_water(c) or done >= 25:
			continue
		done += 1
		sea._build(c)
		var hex: MeshInstance3D = sea._cell[c]
		var mine: PackedVector3Array = looks.surface(c)
		for at: Vector3 in hex.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var best: float = INF
			for m: Vector3 in mine:
				best = minf(best, m.distance_to(hex.transform * at))
			worst = maxf(worst, best)
	assert_gt(done, 10)
	assert_lt(worst, 0.01, "corner on corner")


func test_white_water_lies_on_the_water() -> void:
	var p: Plan = _plan(_world())
	var looks: Node3D = Looks.new()
	add_child_autofree(looks)
	looks.call("setup", p)
	var seen: Dictionary = {}
	var on_land: int = 0
	var off: float = 0.0
	var outside: int = 0
	for c: int in p.grid.cell_count():
		if not p.is_water(c):
			continue
		for e: Array in p.decide(c):
			var k: int = e[0]
			for s: Array in Looks.shapes_of(e):
				if int(seen.get(k, 0)) >= 8:
					continue
				var half: Vector2 = s[2]
				var margin: float = Looks.margin_of(s[1], half)
				var made: Dictionary = looks.call("cut", s[0], half, margin)
				var v: PackedVector3Array = made["v"]
				var uv: PackedVector2Array = made["uv"]
				if v.is_empty():
					continue
				seen[k] = int(seen.get(k, 0)) + 1
				for i: int in range(0, v.size(), 3):
					if not p.is_water(p.grid.cell_at((v[i] + v[i + 1] + v[i + 2]).normalized())):
						on_land += 1
				for i: int in v.size():
					off = maxf(off, absf(v[i].length() - p.terrain.R - p.sea_h(v[i].normalized())))
					if absf(uv[i].x) > half.x + margin + 0.01 or absf(uv[i].y) > half.y + margin + 0.01:
						outside += 1
	gut.p("cut for %s, at most %.2f m off the noise between two of the water's corners" % [seen, off])
	for k: int in [Plan.K_PIER, Plan.K_CAUSEWAY, Plan.K_BOAT, Plan.K_BUOY, Plan.K_DOLPHIN, Plan.K_STACK]:
		assert_has(seen, k, "the sea laps at a %s" % Plan.NAMES[k])
	assert_eq(on_land, 0, "none on land")
	assert_eq(outside, 0, "none beyond its piece")
	assert_lt(off, 0.5, "on the sea's own surface")


func test_there_is_only_so_much_and_less_on_low() -> void:
	var tris: Dictionary = {}
	var far: Dictionary = {}
	for q: int in [Settings.Quality.LOW, Settings.Quality.HIGH]:
		Settings.quality = q
		var field: Node3D = _field_by_a_pier(true)
		var looks: Node3D = field.get("_sea")
		looks.call("light", 0.0, 0.0)
		looks.call("finish")
		var st: Dictionary = looks.get("stats")
		gut.p("preset %d: %s" % [q, st])
		tris[q] = int(st["foam_tris"])
		far[q] = float((looks.get("_foam_mat") as ShaderMaterial).get_shader_parameter("far_m"))
		assert_gt(int(st["foam_tris"]), 0, "white water at the pier")
		assert_lt(int(st["foam_tris"]), 6000)
		assert_true(int(st["pieces"]) <= Looks.MAX_PIECES)
		assert_eq(looks.get_child_count(), 2, "two draws, however much stands there")
		var glow: MeshInstance3D = looks.get("_glow")
		if q == Settings.Quality.LOW:
			assert_eq(int(st["lamps"]), 0, "no lamps in the water on Low")
			assert_false(glow.visible)
			continue
		assert_between(int(st["lamps"]), 1, 8, "the pier's lamp is mirrored")
		assert_true(glow.visible)
		for c: int in looks.get("_cells"):
			assert_true((field.get("plan") as Plan).is_water(c), "in the water only")
		# Both are made ready for just the kind of vertices they are drawn with, or the first sight of them
		# holds the game up.
		var ready: Dictionary = PlanetFiles.read("tidewell", "preload.json")["later_layouts"]
		for layer: MeshInstance3D in [looks.get("_foam"), glow]:
			var drawn: String = "%x" % ((layer.mesh as ArrayMesh).surface_get_format(0) & 0x7ffffffff)
			assert_has(ready.get((layer.material_override as ShaderMaterial).shader.resource_path, []), drawn, str(layer.name))
		looks.call("light", 1.0, 0.5)
		assert_false(glow.visible, "not by day")
	assert_true(int(tris[Settings.Quality.LOW]) <= int(tris[Settings.Quality.HIGH]), "no more on Low")
	assert_lt(float(far[Settings.Quality.LOW]), float(far[Settings.Quality.HIGH]), "and it ends nearer")


func test_a_ruin_has_no_lamp_in_the_water() -> void:
	Settings.quality = Settings.Quality.HIGH
	var looks: Node3D = _field_by_a_pier(false).get("_sea")
	looks.call("light", 0.0, 0.0)
	looks.call("finish")
	assert_eq(int((looks.get("stats") as Dictionary)["lamps"]), 0)
	assert_false((looks.get("_glow") as MeshInstance3D).visible)


## The sea by night round one field: the numbers and the meshes.
func _seen(field: Node3D) -> Array:
	var looks: Node3D = field.get("_sea")
	looks.call("light", 0.0, 0.0)
	looks.call("finish")
	var st: Dictionary = (looks.get("stats") as Dictionary).duplicate()
	st.erase("cut_ms")
	var out: Array = [st]
	for layer: String in ["_foam", "_glow"]:
		var mi: MeshInstance3D = looks.get(layer)
		out.append(mi.position)
		out.append((mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if mi.mesh.get_surface_count() > 0 else null)
	return out


## Cleaned up in play, walked away from and come back to, or loaded from the save of that: the same sea.
func test_the_same_after_a_load_as_before() -> void:
	Settings.quality = Settings.Quality.HIGH
	var played: Node3D = _field_by_a_pier(false)
	var focus: Node3D = played.get("focus")
	var cells: SphereCells = played.get("_cells")
	var p: Plan = played.get("plan")
	var home: Vector3 = focus.global_position
	for c: int in p.grid.cells_within(home.normalized(), 200.0):
		if p.is_water(c):
			cells.set_junk(c, 0.0)
		else:
			cells.set_state(c, 1)
	for at: Vector3 in [p.terrain.ground(home.rotated(home.normalized().cross(Vector3.UP).normalized(), 0.2)), home]:
		focus.global_position = at
		for _i: int in 400:
			played.call("_process", 0.02)
	var before: Array = _seen(played)
	assert_gt(int(before[0]["lamps"]), 0, "his clean pier has its lamp in the water")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(cells.to_dict()))
	var w: Dictionary = _world()
	assert_true((w["cells"] as SphereCells).apply_dict(saved))
	w["focus"] = focus
	assert_true(before == _seen(_settled_field(w)), "the same pieces, the same water, the same lamps")


func test_a_mirrored_lamp_is_where_the_lamp_is() -> void:
	for k: int in Looks.LIT:
		for v: int in Plan.VARIANTS[k]:
			var m: ArrayMesh = Meshes.build(k, v, true)
			var spot: Vector3 = Looks.lamps_of(k, v)[0][0]
			var best: float = INF
			for s: int in m.get_surface_count():
				if m.surface_get_name(s).begins_with("trim"):
					for at: Vector3 in m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
						best = minf(best, at.distance_to(spot))
			assert_lt(best, 0.95 if k == Plan.K_SEAMARK else 0.2, "%s %d" % [Plan.NAMES[k], v])
