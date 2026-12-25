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


func test_what_floats_rides_and_what_is_aground_does_not() -> void:
	var field: Node3D = _field_by_a_pier(false)
	var p: Plan = field.get("plan")
	var seen: Dictionary = {}
	for c: int in p.grid.cell_count():
		for e: Array in p.decide(c):
			var k: int = e[0]
			var own: Color = field.call("_custom_of", e, c)
			var wet: bool = p.is_water(c) and Plan.WHERE[k] != 0
			assert_eq(own.b > 0.0, wet, "%s knows whether it stands in the sea" % Plan.NAMES[k])
			if own.r > 0.0:
				seen[k] = true
				assert_true(wet and not int(e[5]) & Plan.F_WRECKED, "%s floats" % Plan.NAMES[k])
	for k: int in [Plan.K_BUOY, Plan.K_BOAT, Plan.K_FLOATS]:
		assert_has(seen, k, "a %s rides the waves" % Plan.NAMES[k])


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
	for q: int in [Settings.Quality.LOW, Settings.Quality.HIGH]:
		Settings.quality = q
		var field: Node3D = _field_by_a_pier(true)
		var looks: Node3D = field.get("_sea")
		looks.call("light", 0.0, 0.0)
		looks.call("finish")
		var st: Dictionary = looks.get("stats")
		gut.p("preset %d: %s" % [q, st])
		tris[q] = int(st["foam_tris"])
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
		looks.call("light", 1.0, 0.5)
		assert_false(glow.visible, "not by day")
	assert_true(int(tris[Settings.Quality.LOW]) <= int(tris[Settings.Quality.HIGH]), "no more on Low")


func test_a_ruin_has_no_lamp_in_the_water() -> void:
	Settings.quality = Settings.Quality.HIGH
	var looks: Node3D = _field_by_a_pier(false).get("_sea")
	looks.call("light", 0.0, 0.0)
	looks.call("finish")
	assert_eq(int((looks.get("stats") as Dictionary)["lamps"]), 0)
	assert_false((looks.get("_glow") as MeshInstance3D).visible)


## Nothing here is saved: after a load it is made from where Lumi stands and what is clean.
func test_the_same_again_after_a_load() -> void:
	Settings.quality = Settings.Quality.HIGH
	var made: Array = []
	for _i: int in 2:
		var looks: Node3D = _field_by_a_pier(true).get("_sea")
		looks.call("light", 0.0, 0.0)
		looks.call("finish")
		var st: Dictionary = (looks.get("stats") as Dictionary).duplicate()
		st.erase("cut_ms")
		made.append(st)
	assert_eq(made[0], made[1])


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
