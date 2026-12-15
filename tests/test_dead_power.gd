extends GutTest
## [world3] Owner rule: "When you land there can't be working things like streetlamps. Only
## broken-down things you fix with parts and cubes." A fresh district has no lit light; street
## lights come back by hex (Sustained) or round the base (hub level 3), and old saves keep theirs.

var root: Node3D
var layout: CityLayout
var field: HexField
var levels: HexLevels
var power: StreetPower
var dressing: StreetDressing


func before_all() -> void:
	layout = CityLayout.new(4471, 150.0, false)
	field = HexField.new(4, 10.0, 4471, layout)
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	field.generate(types, Vector2i(30, 40))


func _build(hub_level: int, sustained: Array = []) -> void:
	root = Node3D.new()
	add_child_autofree(root)
	var city := CityView.new()
	root.add_child(city)
	city.build(layout, StandardMaterial3D.new())
	dressing = StreetDressing.new()
	root.add_child(dressing)
	dressing.build(layout, field, 0, "Old Town", "", hub_level)
	levels = HexLevels.new()  # not set up: just the level table
	autofree(levels)
	for id: int in field.hex_count():
		if field.hex_hub[id] == 0:
			levels.levels[id] = 4 if id in sustained else 0
	power = StreetPower.new()
	root.add_child(power)
	power.setup(field, levels, hub_level)
	power.add_bulbs(city.lamp_bulbs)
	power.add_groups(dressing.power_groups)
	power.apply(false)
	await wait_physics_frames(2)


func _lit() -> Array:
	return LightAudit.scan(root)


func test_street_lantern_panes_fit_between_the_iron_rims() -> void:
	var casing: ArrayMesh = CityView.StreetLantern.casing()
	var panes: ArrayMesh = CityView.StreetLantern.panes()
	assert_eq(casing.get_surface_count(), 1, "cast iron and brass share a batch")
	assert_eq(panes.get_surface_count(), 1)
	var glass := panes.get_aabb()
	var center: float = CityView.StreetLantern.HEAD_Y
	assert_almost_eq(center + glass.position.y, CityView.StreetLantern.FOOT.y, 0.001)
	assert_almost_eq(center + glass.end.y, CityView.StreetLantern.RIM.y, 0.001)
	assert_lte(casing.surface_get_array_index_len(0) + panes.surface_get_array_index_len(0), 888 * 3)
	var arrays := panes.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	assert_eq(vertices.size(), 6 * 4, "one quad per pane")
	for i: int in vertices.size():
		assert_gt(vertices[i].dot(normals[i]), 0.0, "daylight hits the outside of each face")
		assert_almost_eq(normals[i].dot(normals[i - i % 4]), 1.0, 0.001)
		assert_eq(uv[i].y, 1.0 if vertices[i].y > 0.0 else 0.0, "hood shade faces up")


func test_only_powered_posts_reflect_at_twilight_and_midday_is_clear() -> void:
	var grid := StreetPower.new()
	autofree(grid)
	var sky := SkyDirector.new()
	autofree(sky)
	grid._sky = sky
	grid._sky_looked = true
	var bulb := [Transform3D(Basis.IDENTITY, Vector3(5, 3, -9)), Color.WHITE]
	grid.add_bulbs([bulb])
	var panes := CityView.StreetLantern.panes()
	var head: ShaderMaterial = grid._groups[0]["mats"][0]
	assert_eq(head.shader.resource_path, LightAudit.LAMP_GLASS)
	assert_eq(LightAudit._mat_glow(head, panes), "", "daylight in the panes is not powered")
	var asphalt := SphereLitter._street(Vector3(0, 0, 18), 72.0, {}).x
	assert_between(StreetPower.POOL_Y - asphalt, 0.001, 0.01, "shine behind thin road litter")
	sky.daylight = 1.0
	sky.time_of_day = 0.75
	grid._process(0.1)
	var reflection: ShaderMaterial = grid._pool_mats[0]
	assert_eq(reflection.get_shader_parameter("power"), 0.0, "a deserted street is dark")
	grid.set_hub_level(3, false)
	assert_ne(LightAudit._mat_glow(head, panes), "", "audit recognizes the repaired street lamps")
	assert_eq(reflection.get_shader_parameter("power"), 1.0)
	assert_almost_eq(float(reflection.get_shader_parameter("night")), 0.32, 0.001)
	assert_eq(grid._night(), 0.0, "daylight still controls the real lights")
	sky.time_of_day = 0.5
	grid._process(0.1)
	assert_eq(reflection.get_shader_parameter("night"), 0.0)
	grid.add_bulbs([bulb])
	grid._process(0.1)
	assert_eq(grid._pool_mats[-1].get_shader_parameter("night"), 0.0, "new posts get the current sky")
	sky.daylight = 0.0
	sky.time_of_day = 0.0
	grid._process(0.1)
	assert_eq(reflection.get_shader_parameter("night"), 1.0)
	grid.set_hub_level(1, false)
	assert_eq(LightAudit._mat_glow(head, panes), "", "unpowered glass at night stays cold")


func _prop_positions(city: CityView, mesh: Mesh) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for batch: Dictionary in city._props._inst.values():
		if batch.mesh == mesh:
			for xf: Transform3D in batch.xfs:
				result.append(Vector2(xf.origin.x, xf.origin.z))
	return result


func test_utility_boxes_leave_room_for_actual_lamp_posts_without_rerolling_the_street() -> void:
	var street := CityLayout.new(4471, 48.0)
	var box := AssetLib.lite(AssetLib.model_mesh("utility_box_01"), 2500)
	var skipped := 0
	var kept := 0
	for seed_v in [4471, 4490, 4568, 4741]:
		var city: CityView = add_child_autofree(CityView.new())
		var control: CityView = add_child_autofree(CityView.new())
		# Exclude just the east row of lamps so every proposed box is present.
		control.road_clear = func(p: Vector2, _radius: float) -> bool:
			return absf(wrapf(p.x, -18.0, 18.0) - 12.8) < 0.01
		for view: CityView in [city, control]:
			view.layout = street
			view._rng.seed = seed_v
			await view._build_street_props()
		assert_eq(city._rng.state, control._rng.state)
		var posts := _prop_positions(city, CityView.StreetLantern.casing())
		var boxes := _prop_positions(city, box)
		for at in _prop_positions(control, box):
			if posts.any(func(post: Vector2) -> bool: return post.distance_to(at) < 1.6):
				skipped += 1
				assert_false(at in boxes, "no cabinet inside a post at %s" % at)
			else:
				kept += 1
				assert_true(at in boxes)
	assert_gt(skipped, 0)
	assert_gt(kept, 0)


func test_street_bulbs_stand_on_posts_and_the_service_lane_stays_clear() -> void:
	var street := CityLayout.new(4471, 48.0, false)
	var seeded: int = 0
	for blocked: bool in [false, true]:
		var city := CityView.new()
		add_child_autofree(city)
		city.layout = street
		city._rng.seed = 4471
		city.road_clear = func(_p: Vector2, _radius: float) -> bool: return blocked
		await city._build_street_props()
		if blocked:
			assert_true(city.lamp_bulbs.is_empty(), "no bulb, light or pool without its post")
			assert_null(city._prop_body, "manhole covers stay non-solid")
			assert_eq(city._rng.state, seeded, "skipping a post leaves the rest of the street in place")
			continue
		seeded = city._rng.state
		var covers := _prop_positions(city, AssetLib.lite(AssetLib.model_mesh("water_manhole_cover"), 2500))
		assert_eq(covers.size(), 5, "one cover in the running lane of each block")
		for at in covers:
			var offset := absf(wrapf(at.y - CityLayout.PITCH * 0.5, -18.0, 18.0))
			assert_almost_eq(offset, 1.1, 0.001)
		assert_gt(city.lamp_bulbs.size(), 2)
		for item: Array in city.lamp_bulbs:
			assert_gt((item[0] as Transform3D).origin.y, 3.0, "the wall bracket was at knee height")
		var short := 0
		var tall := 0
		for prop: Node in city._prop_body.get_children():
			if prop is CollisionShape3D and prop.shape is CylinderShape3D:
				var post := prop.shape as CylinderShape3D
				# Physics uses pooled radii in 2.5 cm steps. Junk placement keeps the exact radius.
				assert_almost_eq((prop.get_meta("foot") as Vector3).z, 0.12, 0.001)
				assert_almost_eq(post.radius, 0.125, 0.001)
				short += 1 if is_equal_approx(post.height, 1.30) else 0
				tall += 1 if is_equal_approx(post.height, 3.85) else 0
		assert_gt(short, 0, "the old short collision footprint is preserved")
		assert_gt(tall, 0)


func test_fresh_district_has_no_lit_lights() -> void:
	await _build(1)
	assert_gt(power.group_count(), 6, "street lamps, neon signs and string lights are on the grid")
	assert_eq(power.lit_count(), 0)
	var lit: Array = _lit()
	for l: Dictionary in lit:
		gut.p("lit: %s" % str(l))
	assert_eq(lit.size(), 0, "nothing glows as working when you land")


func test_some_signs_hang_askew_until_powered() -> void:
	await _build(1)
	var hanging: int = 0
	for g: Dictionary in dressing.power_groups:
		if g.has("tilt") and not (g["tilt"] as Transform3D).is_equal_approx(g["home"]):
			hanging += 1
			assert_true((g["node"] as Node3D).transform.is_equal_approx(g["tilt"]))
	assert_gt(hanging, 0, "a broken sign or two dangles off one bracket")


func test_a_sustained_hex_flickers_its_lights_on() -> void:
	await _build(1)
	var g: Dictionary = {}
	for x: Dictionary in dressing.power_groups:
		if int(x["hex"]) >= 0:
			g = x
			break
	assert_false(g.is_empty())
	var h: int = g["hex"]
	levels.levels[h] = 4
	EventBus.hex_level_changed.emit(h, 4)
	assert_true(g["on"], "switched on")
	await wait_seconds(3.0)
	assert_almost_eq(float((g["mats"][0] as ShaderMaterial).get_shader_parameter("power")), 1.0, 0.01, "lit after the flicker")
	assert_true((g["node"] as Node3D).transform.is_equal_approx(g["home"]), "a hanging sign swings back level")
	for x: Dictionary in power._groups:
		if int(x["hex"]) != h and not power.powered(x):
			assert_false(x["on"], "other hexes stay dead")


func test_old_save_keeps_what_it_earned() -> void:
	# Hub level 3 rewires the block round the base; a Sustained hex has its own street lit.
	var far_hex: int = -1
	for id: int in field.hex_count():
		if field.hex_hub[id] == 0 and field.hex_center(id).length() > StreetPower.HUB_RADIUS + 15.0:
			far_hex = id
			break
	await _build(3, [far_hex])
	assert_gt(power.lit_count(), 0)
	var near_on: int = 0
	for g: Dictionary in power._groups:
		var near: bool = Vector2(g["at"].x, g["at"].z).length() <= StreetPower.HUB_RADIUS
		if near:
			assert_true(g["on"], "round the base at hub level 3")
			near_on += 1
		elif int(g["hex"]) == far_hex:
			assert_true(g["on"], "the Sustained hex's own lights")
		else:
			assert_false(g["on"])
		assert_almost_eq(float((g["mats"][0] as ShaderMaterial).get_shader_parameter("power")), 1.0 if g["on"] else 0.0, 0.01, "no flicker on load")
	assert_gt(near_on, 0)


func test_restored_kit_lights_follow_their_rotated_planet_sites() -> void:
	# A newly streamed site can already be in the tree during construction.
	# Both the general kit and Rime's extra lights use the same local frame.
	for site: TidewellEnv in [TideSite.new(), RimeHubSite.new()]:
		add_child_autofree(site)
		site.transform = Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(233.0, 850.0, -1821.0))
		for group: String in ["ruin", "green", "future"]:
			var parent := Node3D.new()
			site.add_child(parent)
			site._groups[group] = parent
			var kit := KitMesh.Builder.new()
			var post := Transform3D(Basis(Vector3.UP, 0.9), Vector3(4.5, 0, 7))
			KitProps.lamp_post(kit, post)
			var lamp: Vector3 = kit.lights[0]["pos"]
			var second := Vector3(-8, 6, 2)
			if site is RimeHubSite:
				RimeBases._light(kit, second, 8, 1)
			TideProps.flush(site, kit, group)
			var lights := parent.find_children("*", "OmniLight3D", false, false)
			if group == "ruin":
				assert_true(lights.is_empty(), "an unpowered site never gets a pool of light")
				continue
			assert_eq(lights.size(), 2 if site is RimeHubSite else 1)
			if lights.is_empty():
				continue
			var last := lights.back() as OmniLight3D
			assert_true(last.position.is_equal_approx(lamp))
			assert_true(last.global_position.is_equal_approx(site.to_global(lamp)))
			if site is RimeHubSite:
				assert_true((lights[0] as OmniLight3D).position.is_equal_approx(second))
			parent.visible = false
			assert_false(last.is_visible_in_tree(), "the light switches off with its restored group")


## [claude Q03] A light freed while its flicker runs (the town rebuilt or let go while the tween
## waits): PowerFx stepped it with `l is Light3D`, a script error on a freed instance (63 of them in
## a Q03 census run that restored the bases one after another). It is passed over.
func test_a_light_freed_mid_flicker_is_passed_over() -> void:
	var gone := OmniLight3D.new()
	var kept := OmniLight3D.new()
	kept.light_energy = 2.0
	add_child_autofree(kept)
	var lights: Array = [gone, kept]
	gone.free()
	PowerFx._step([], lights, 0.5)
	PowerFx.set_power([], lights, true)
	assert_almost_eq(kept.light_energy, 2.0, 0.001, "the live light still follows the power")
	assert_true(kept.visible)
