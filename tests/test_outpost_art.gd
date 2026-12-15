extends GutTest
## [art4] The start yard's quay (planet/sites/outpost_pad.gd) and the aged yard models
## (systems/camp/yard_art.gd): the names, sizes and switches other code relies on.


func test_pad_keeps_its_node_names_and_has_no_collider() -> void:
	var pad: Node3D = VerdanceSite.clean_pad(21.0)
	add_child_autofree(pad)
	assert_eq(str(pad.name), "YardPad")
	var mi: MeshInstance3D = pad.get_node_or_null("CleanPad") as MeshInstance3D
	assert_not_null(mi, "YardPad > CleanPad")
	assert_true(mi.has_meta("no_collide"), "the pad is drawn, not walked on: the site's own ground carries Lumi")
	assert_eq(pad.find_children("*", "CollisionShape3D", true, false).size(), 0)
	assert_not_null(mi.mesh, "the mesh from art/models/outpost/outpost_pad.glb")
	assert_eq(mi.mesh.get_surface_count(), 2, "two draw calls: the deck and the light lenses")
	assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow pass for a flat quay")


func test_pad_is_the_size_and_height_the_yard_was_built_round() -> void:
	var ab: AABB = OutpostPad.mesh().get_aabb()
	assert_almost_eq(ab.size.x, 21.0, 0.3, "21 m across (the junk starts 0.3 m off its edge)")
	assert_almost_eq(ab.size.z, 21.0, 0.3)
	assert_almost_eq(ab.get_center().x, 0.0, 0.1)
	assert_lt(ab.end.y, 0.2, "kerb and all under 20 cm: nothing to trip a bale or a robot")


func test_pad_lights_are_dark_until_powered() -> void:
	var pad: Node3D = OutpostPad.build()
	add_child_autofree(pad)
	var mi: MeshInstance3D = pad.get_node("CleanPad")
	var lens: int = -1
	for s: int in mi.mesh.get_surface_count():
		if mi.get_surface_override_material(s) is StandardMaterial3D:
			lens = s
	assert_gt(lens, -1, "a lens surface")
	assert_false((mi.get_surface_override_material(lens) as StandardMaterial3D).emission_enabled, "nothing is lit when you land")
	OutpostPad.set_powered(get_tree(), true)
	assert_true((mi.get_surface_override_material(lens) as StandardMaterial3D).emission_enabled, "lit once the yard has power")
	OutpostPad.set_powered(get_tree(), false)
	assert_false((mi.get_surface_override_material(lens) as StandardMaterial3D).emission_enabled)


func test_bench_keeps_the_parts_camp_moves() -> void:
	var bench := Node3D.new()
	add_child_autofree(bench)
	var body := MeshInstance3D.new()
	bench.add_child(body)
	YardArt.dress_bench(bench)
	for nm: String in ["Upper", "Drawer", "Scraps"]:
		assert_not_null(body.get_node_or_null(nm), "bench part " + nm)
	var ab: AABB = body.mesh.get_aabb()
	assert_almost_eq(ab.size.x, 2.4, 0.25, "the bench is as wide as its collider and E spot expect")
	assert_lt(ab.end.z, 0.75, "nothing sticks far out of the front (the E spot is there)")
	YardArt.bench_state(bench, false, false)
	assert_true((body.get_node("Scraps") as Node3D).visible, "broken: scraps on the floor")
	assert_eq(str(body.get_meta("kit_state")), "broken")
	YardArt.bench_state(bench, true, false)
	assert_false((body.get_node("Scraps") as Node3D).visible)
	assert_eq(str(body.get_meta("kit_state")), "repaired", "a fixed bench is a used bench, not a new one")
	assert_true(bool(body.get_meta("kit_powered")))


func test_bin_levels_keep_their_sizes_and_mouths() -> void:
	var want: Dictionary = {1: [Vector3(0.96, 1.25, 1.02), 1.43], 2: [Vector3(2.6, 1.45, 1.6), 1.65], 4: [Vector3(2.6, 2.8, 1.6), 1.65]}
	for l: int in want:
		var b: Dictionary = YardArt.bin_body(l)
		assert_almost_eq((b["size"] as Vector3).x, (want[l][0] as Vector3).x, 0.001, "bin L%d width" % l)
		assert_almost_eq((b["size"] as Vector3).y, (want[l][0] as Vector3).y, 0.001, "bin L%d height" % l)
		assert_almost_eq((b["size"] as Vector3).z, (want[l][0] as Vector3).z, 0.001, "bin L%d depth" % l)
		assert_almost_eq(float(b["mouth_y"]), float(want[l][1]), 0.001, "bin L%d mouth" % l)
		assert_eq(b["ram"] != null, l >= 4, "the ram comes with the compactor")
		(b["root"] as Node).free()


func test_lamp_head_and_wear_states() -> void:
	assert_almost_eq(YardArt.LAMP_HEAD_Y, 3.62, 0.001, "the yard lights hang under this height")
	var lamp: MeshInstance3D = YardArt.street_lamp().mi(0.15)
	add_child_autofree(lamp)
	assert_almost_eq(lamp.mesh.get_aabb().end.y, YardArt.LAMP_HEAD_Y + 0.37, 0.15)
	assert_eq(YardArt.state_for(0.72), "broken")
	assert_eq(YardArt.state_for(0.15), "repaired", "working yard machines are used, not showroom-new")
	assert_eq(YardArt.state_for(0.05), "restored")


func test_bin_bay_keeps_its_own_lens_and_switches_with_the_bench() -> void:
	var bay := YardSite.bin_bay(Vector3(-8, 0, 2), Vector3(-8, 0, -1.3))
	add_child_autofree(bay)
	var post := bay.get_node("BayLamp/Post") as MeshInstance3D
	var light := bay.get_node("BayLamp/BayLight") as SpotLight3D
	var mesh := post.mesh as ArrayMesh
	var trim := mesh.surface_find_by_name("trim")
	var paint := mesh.surface_find_by_name("paint")
	assert_same(post.get_surface_override_material(paint), CityView.StreetLantern.enamel())
	var cold := post.get_surface_override_material(trim) as ShaderMaterial
	assert_eq(cold.shader.resource_path, LightAudit.LAMP_GLASS)
	assert_almost_eq(float(cold.get_shader_parameter("drum_center")), YardArt.LAMP_HEAD_Y + 0.01, 0.001)
	assert_eq(LightAudit._mat_glow(cold, mesh), "")
	assert_false(light.visible)
	YardSite.bay_power(bay, true)
	var live := post.get_surface_override_material(trim) as ShaderMaterial
	assert_ne(LightAudit._mat_glow(live, mesh), "")
	assert_true(light.visible)
	var other := YardArt.street_lamp().mi()
	add_child_autofree(other)
	var lens := (other.mesh as ArrayMesh).surface_find_by_name("trim")
	assert_same(other.get_surface_override_material(lens), cold, "other lamp remains off")
	YardArt.set_wear(post, 0.72)
	assert_ne(post.get_surface_override_material(paint), CityView.StreetLantern.enamel())
	assert_same(post.get_surface_override_material(trim), cold, "a broken lens stays dark")
	YardArt.set_wear(post, 0.15)
	assert_same(post.get_surface_override_material(trim), live)
	YardSite.bay_power(bay, false)
	assert_same(post.mesh, mesh, "no new surface or mesh on a power change")
	assert_same(post.get_surface_override_material(trim), cold)
	assert_false(light.visible)


func _tris(m: Mesh) -> int:
	var t: int = 0
	for s: int in m.get_surface_count():
		var idx: Variant = m.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
		if idx is PackedInt32Array:
			@warning_ignore("integer_division")
			t += (idx as PackedInt32Array).size() / 3
	return t


func test_remodelled_structures_stay_inside_their_footprints() -> void:
	# [art4b] The lean-to, generator, Bot Bay and signal tower were remodelled: their colliders and
	# E spots did not move, so the models must still stand where those are.
	var gen: MeshInstance3D = YardArt.generator().mi(0.15)
	add_child_autofree(gen)
	var g: AABB = gen.mesh.get_aabb()
	assert_gt(g.position.z, -0.45, "generator back (collider 0.85 deep; only its cable trails out in front)")
	assert_lt(g.end.y, 1.6, "generator height")
	assert_gt(g.position.x, -1.7, "only its cable runs off toward the lean-to")
	var bay: MeshInstance3D = YardArt.bot_bay().mi(0.12)
	add_child_autofree(bay)
	var b: AABB = bay.mesh.get_aabb()
	assert_almost_eq(b.size.x, 3.25, 0.2, "Bot Bay width (BotBay.SIZE.x 3.2)")
	assert_lt(b.end.z, 1.35, "nothing past the console at the bay's mouth")
	assert_gt(b.position.z, -1.5)
	var parts: Array = [YardArt.shack_frame(), YardArt.shack_roof(), YardArt.shack_side(), YardArt.shack_bulb()]
	for kit: YardArt.Kit in parts:
		var mi: MeshInstance3D = kit.mi(0.2)
		add_child_autofree(mi)
		assert_gt(mi.mesh.get_surface_count(), 0, "a lean-to part")
	var back: MeshInstance3D = YardArt.shack_back().mi(0.18)
	add_child_autofree(back)
	assert_almost_eq(back.mesh.get_aabb().size.x, 3.4, 0.15, "the back wall is as wide as its collider (3.3)")
	var total: int = _tris(gen.mesh) + _tris(bay.mesh)
	assert_lt(_tris(gen.mesh), 30000, "generator under the machine budget")
	assert_lt(_tris(bay.mesh), 32000, "Bot Bay triangles")
	gut.p("generator %d tris, Bot Bay %d tris (%d)" % [_tris(gen.mesh), _tris(bay.mesh), total])


func test_signal_tower_tiers_grow_and_keep_their_tip() -> void:
	var last: float = 0.0
	for t: int in [1, 2, 3, 4]:
		var d: Dictionary = YardArt.signal_tower(t)
		var mi: MeshInstance3D = (d["kit"] as YardArt.Kit).mi(0.15)
		add_child_autofree(mi)
		var tip: Vector3 = d["tip"]
		assert_gt(tip.y, last - 0.001, "tier %d is no shorter than the one before" % t)
		last = tip.y
		assert_almost_eq(tip.x, 0.0, 0.001)
		var ab: AABB = mi.mesh.get_aabb()
		assert_lt(absf(ab.position.x), 1.5, "tier %d stays on its plinth (dishes aside)" % t)
		assert_lt(_tris(mi.mesh), 34000, "tier %d triangles" % t)
	assert_almost_eq((YardArt.signal_tower(1)["tip"] as Vector3).y, 0.265 + 3.0 + 0.3, 0.01)


func test_far_base_quay_shares_the_mesh_and_stays_dark() -> void:
	var start: Node3D = OutpostPad.build()
	var far: Node3D = OutpostPad.build("generic")
	add_child_autofree(start)
	add_child_autofree(far)
	var a: MeshInstance3D = start.get_node("CleanPad")
	var b: MeshInstance3D = far.get_node("CleanPad")
	assert_eq(a.mesh, b.mesh, "one mesh for every base")
	assert_ne(OutpostPad.deck_material("start"), OutpostPad.deck_material("generic"), "its own maps: no landing ring or bin bay on a far base")
	var deck := -1
	for s: int in a.mesh.get_surface_count():
		if a.get_surface_override_material(s) is ShaderMaterial:
			deck = s
	assert_gte(deck, 0, "the concrete surface has its own material")
	if deck >= 0:
		var here := a.get_surface_override_material(deck) as ShaderMaterial
		var away := b.get_surface_override_material(deck) as ShaderMaterial
		assert_true(here.get_shader_parameter("patched_apron"), "the bitumen repairs use filtered gravel")
		assert_false(away.get_shader_parameter("patched_apron"), "leave the far base concrete alone")
	assert_true(b.has_meta("no_collide"))
	OutpostPad.set_powered(get_tree(), true)
	assert_true(bool(a.get_meta("pad_powered")), "the start yard's generator lights the start pad")
	assert_false(bool(b.get_meta("pad_powered")), "and no other base's")
	OutpostPad.set_powered(get_tree(), false)


func test_lantern_shaft_follows_the_lamp() -> void:
	var lamp: MeshInstance3D = YardArt.street_lamp().mi(0.15)
	add_child_autofree(lamp)
	var shaft: MeshInstance3D = YardArt.lamp_shaft()
	lamp.add_child(shaft)
	assert_false(shaft.visible, "no shaft from a dark lamp")
	YardArt.set_powered(lamp, true)
	assert_true(shaft.visible)
	YardArt.set_powered(lamp, false)
	assert_false(shaft.visible)
	assert_true(shaft.has_meta("no_collide"))
	assert_eq(shaft.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func test_core_power_is_local_and_respects_reduced_motion() -> void:
	var previous := Settings.reduced_motion
	var a: YardArt.CoreChamber = YardArt.bin_body(1).root
	var b: YardArt.CoreChamber = YardArt.bin_body(5).root
	add_child_autofree(a)
	add_child_autofree(b)
	b.position.x = 9
	Settings.reduced_motion = false
	a._intake(BigNum.zero(), b.to_global(Vector3.UP * b.mouth_y))
	assert_null(a.surge)
	var spot := a.to_global(Vector3.UP * a.mouth_y)
	a._intake(BigNum.zero(), spot)
	var first := a.surge
	assert_true(first.is_valid())
	a._intake(BigNum.zero(), spot)
	assert_false(first.is_valid())
	assert_ne(a.plasma, b.plasma)
	Settings.reduced_motion = true
	a._intake(BigNum.zero(), spot)
	assert_false(a.surge.is_valid())
	assert_almost_eq(a.plasma.emission_energy_multiplier, 1.4, 0.001)
	Settings.reduced_motion = previous
