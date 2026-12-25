extends GutTest
## [anvil-heat] What molten slag does to the yard round it (planet/planets/anvil/anvil_heat.gd): it lights
## its banks within what the Light renderer can draw, embers and smoke fade with the heat, grass comes
## back beside the cooled slag and never in it, and a loaded game builds the same.

const O := preload("res://planet/planets/anvil/anvil_outskirts.gd")
const REST: Dictionary = {1: 0.0, 2: 0.2, 3: 0.4, 4: 0.7, 5: 1.0}
const WITH_SLAG: Array[String] = ["lava_forge", "slag_quarry", "blackglass_cut"]
const DRESSING: Array[String] = ["SlagLight0", "SlagEmbers", "FurnaceSmoke", "BankGrass", "BankFlowers"]

var _quality: int


func before_each() -> void:
	_quality = Settings.quality


func after_each() -> void:
	Settings.quality = _quality


## What a lamp without shadows gives at d metres, as Godot works it out (attenuation 1).
func _omni(d: float, reach: float, energy: float) -> float:
	return pow(maxf(1.0 - pow(d / reach, 4.0), 0.0), 2.0) / maxf(d, 0.0001) * energy


## A base's built site, as the globe builds it (hub), or as the film and the previews do (bare).
func _site(which: String, stage: int, hub: bool = true) -> Node3D:
	var host: Node3D = add_child_autofree(Node3D.new())
	var list: Array = AnvilEnv.planet_entry().get("hubs", [])
	for h: Dictionary in list:
		var id: String = str(h["prefab"])
		var look: String = AnvilHubs.look_id(id, {"hub": h})
		if (look if look != "" else id) == which:
			var opts: Dictionary = {"hub_index": int(h["site"]), "seed": 4471 + int(h["site"]) * 7919, "hub": h}
			return AnvilSites.build(host, id, stage, REST[stage], opts if hub else {})
	fail_test("no base " + which)
	return host


func _lamps(root: Node3D, slag_only: bool = false) -> Array[OmniLight3D]:
	var out: Array[OmniLight3D] = []
	for n: Node in root.find_children("*", "OmniLight3D", true, false):
		if (n as OmniLight3D).visible and (not slag_only or String(n.name).begins_with("SlagLight")):
			out.append(n)
	return out


func test_molten_slag_lights_its_banks_within_the_light_renderers_eight() -> void:
	for q: int in [Settings.Quality.LOW, Settings.Quality.HIGH]:
		Settings.quality = q
		for which: String in WITH_SLAG:
			for stage: int in REST:
				var root: Node3D = _site(which, stage)
				var slag: Array[OmniLight3D] = _lamps(root, true)
				var all: int = AnvilHeat.on_ground(root)
				print("[anvil-heat] %-14s stage %d quality %d: %d slag lights, %d lamps on the ground" % [which, stage, q, slag.size(), all])
				assert_lte(slag.size(), 2 if q == Settings.Quality.LOW else 3, which)
				if not slag.is_empty():
					assert_lte(all, AnvilHeat.SITE_LAMPS, "%s stage %d: two of the eight are left for machines and Lumi" % [which, stage])
				if stage == 1:
					assert_gt(slag.size(), 0, which + ": the ruin's slag lights the yard")
				elif stage == 5:
					assert_eq(slag.size(), 0, which + ": healed, it is cold")
				var wet: Dictionary = AnvilHeat.cells(root)
				for o: OmniLight3D in slag:
					assert_false(o.shadow_enabled)
					assert_true(o.distance_fade_enabled, "gone from afar")
					assert_true(o.is_in_group(YardArt.NIGHT_GROUP), "dimmed by day with the yard's lamps")
					assert_true(AnvilHeat.on_slag(wet, o.position.x, o.position.z), which + ": the light hangs over the slag")


## The light the slag's lamps give level ground at p.
func _on_bank(slag: Array[OmniLight3D], p: Vector3) -> float:
	var out: float = 0.0
	for o: OmniLight3D in slag:
		var d: float = o.position.distance_to(Vector3(p.x, 0.0, p.z))
		out += _omni(d, o.omni_range, o.light_energy) * o.position.y / d
	return out


## A metre out of the slag, not in the middle of it: that is where somebody walks.
func test_the_bank_itself_is_lit() -> void:
	Settings.quality = Settings.Quality.LOW
	for which: String in WITH_SLAG:
		var root: Node3D = _site(which, 1)
		var slag: Array[OmniLight3D] = _lamps(root, true)
		var wet: Dictionary = AnvilHeat.cells(root)
		for f: AnvilHeat.Flow in AnvilHeat.flows(root):
			var best: float = 0.0
			for k: int in 48:
				for left: bool in [false, true]:
					best = maxf(best, _on_bank(slag, f.at(k / 48.0, 1.0, left)))
			assert_gt(best, 0.4, "%s, %s: a metre from its edge the best lit spot gets %.2f" % [which, f.mi.name, best])
			if f.pool:
				var p: Vector3 = f.pts[0]
				while AnvilHeat.on_slag(wet, p.x, p.z):
					p += AnvilHeat.to_yard(root, f) * 0.25
				p += AnvilHeat.to_yard(root, f) * 0.6
				var got: float = _on_bank(slag, p)
				assert_gt(got, 0.4, "%s: the pool's bank towards the yard gets %.2f" % [which, got])


func test_embers_and_smoke_go_with_the_heat_and_are_few_on_low() -> void:
	var count: Dictionary = {}
	for q: int in [Settings.Quality.LOW, Settings.Quality.HIGH]:
		Settings.quality = q
		for which: String in WITH_SLAG:
			var hot: Node3D = _site(which, 1)
			var e: MultiMeshInstance3D = hot.get_node_or_null("SlagEmbers") as MultiMeshInstance3D
			assert_not_null(e, which)
			if e == null:
				continue
			count[q] = e.multimesh.instance_count
			assert_almost_eq(float((e.material_override as ShaderMaterial).get_shader_parameter("live")), 1.0, 0.001, "moves by itself")
			for f: AnvilHeat.Flow in AnvilHeat.flows(hot):
				assert_true(e.custom_aabb.has_point(f.pts[0]), which + ": drawn where the slag is")
			var smoke: Node = hot.get_node_or_null("FurnaceSmoke")
			assert_eq(smoke != null, which == "lava_forge" and q != Settings.Quality.LOW, which + ": only the last furnace smokes")
			if smoke:
				assert_true(smoke.has_meta("no_collide"), "smoke is no wall")
			var healed: Node3D = _site(which, 5)
			assert_null(healed.get_node_or_null("SlagEmbers"), which + ": no embers off cold slag")
			assert_null(healed.get_node_or_null("FurnaceSmoke"), which)
	assert_between(int(count[Settings.Quality.LOW]), 4, 16)
	assert_gt(int(count[Settings.Quality.HIGH]), int(count[Settings.Quality.LOW]))
	assert_lte(int(count[Settings.Quality.HIGH]), 60)
	# The film sets the same shader's clock itself.
	assert_string_contains(FileAccess.get_file_as_string("res://planet/planets/anvil/finish_ember.gdshader"), "uniform float live = 0.0;")


## Godot reads the shaders without a graphics card too: one with a fault in it has no settings at all.
func test_the_shaders_have_what_the_code_sets() -> void:
	for s: Array in [["anvil_lava", ["heat", "wide", "flow", "glow"]], ["anvil_land", ["crack", "crack_glow", "tint", "moss_amt"]],
			["finish_ember", ["clock", "live", "lift", "blow", "amount"]]]:
		var names: Array = (load("res://planet/planets/anvil/%s.gdshader" % s[0]) as Shader).get_shader_uniform_list().map(func(u: Dictionary) -> String: return str(u["name"]))
		for nm: String in s[1]:
			assert_has(names, nm, str(s[0]))


func test_the_films_forge_is_left_alone() -> void:
	for stage: int in [1, 5]:
		var root: Node3D = _site("lava_forge", stage, false)
		for nm: String in DRESSING:
			assert_null(root.get_node_or_null(nm), "%s at stage %d" % [nm, stage])


func test_grass_comes_back_beside_the_cooled_slag_and_not_in_it() -> void:
	for which: String in WITH_SLAG:
		var root: Node3D = _site(which, 5)
		assert_not_null(root.get_node_or_null("BankGrass"), which)
		assert_not_null(root.get_node_or_null("BankFlowers"), which)
		var hot: Node3D = _site(which, 1)
		assert_null(hot.get_node_or_null("BankGrass"), which + ": nothing grows beside molten slag")
		var bare := Node3D.new()
		var kit: AnvilEnv = AnvilEnv.kit()
		AnvilSites.ground_patch(kit, bare, 48.0, 303)
		var ground: AnvilSites.PlantingSurface = bare.get_meta("planting_surface")
		var slag: Array[AnvilHeat.Flow] = AnvilHeat.flows(root)
		assert_gt(slag.size(), 0, which)
		var wet: Dictionary = AnvilHeat.cells(root)
		for f: AnvilHeat.Flow in slag:
			assert_true(AnvilHeat.on_slag(wet, f.pts[0].x, f.pts[0].z), "the middle of the slag counts as slag")
		var yard: Vector3 = root.get_meta("yard_centre", Vector3.ZERO)
		var few: Array = AnvilHeat.growth(root, slag, slag[0].heat, 0, ground, 0)
		var many: Array = AnvilHeat.growth(root, slag, slag[0].heat, 3, ground, 0)
		print("[anvil-heat] %-14s tufts: %d on Low, %d on Ultra" % [which, few[0].size(), many[0].size()])
		assert_between((few[0] as Array).size(), 20, 150, which + ": light on Low")
		assert_between((many[0] as Array).size(), (few[0] as Array).size() + 1, 500, which)
		assert_eq(str(AnvilHeat.growth(root, slag, slag[0].heat, 0, ground, 0)), str(few), which + ": the same after a load")
		for xf: Transform3D in many[0]:
			var at: Vector3 = xf.origin
			if AnvilHeat.on_slag(wet, at.x, at.z) or Vector2(at.x - yard.x, at.z - yard.z).length() < 13.0 or absf(ground.height(at.x, at.z) - at.y) > 0.05:
				fail_test("%s: a tuft at %s stands in the slag, in the yard or off the ground" % [which, at])
				break
			if which == "lava_forge" and AnvilHeat.on_paving(at):
				fail_test("a tuft at %s grows through the paving or the furnace's foot" % at)
				break
		assert_eq((AnvilHeat.growth(root, slag, 0.95, 3, ground, 0)[0] as Array).size(), 0, "none while it runs")
		bare.free()
		kit.free()


func test_a_loaded_base_gets_the_same_dressing() -> void:
	for stage: int in [1, 4]:
		var a: Node3D = _site("lava_forge", stage)
		var b: Node3D = _site("lava_forge", stage)
		for nm: String in DRESSING:
			assert_eq(a.get_node_or_null(nm) == null, b.get_node_or_null(nm) == null, nm)
		var la: Array = _lamps(a, true).map(func(o: OmniLight3D) -> Array: return [o.position, o.light_energy])
		var lb: Array = _lamps(b, true).map(func(o: OmniLight3D) -> Array: return [o.position, o.light_energy])
		assert_eq(str(la), str(lb))


func test_a_pools_plates_are_round_and_a_runs_are_as_they_were() -> void:
	var root: Node3D = _site("lava_forge", 1)
	var run: ShaderMaterial = (root.get_node("LavaChannel") as MeshInstance3D).material_override
	var pool: ShaderMaterial = (root.get_node("LavaPool") as MeshInstance3D).material_override
	assert_null(run.get_shader_parameter("wide"), "the run keeps the shader's own width")
	assert_between(float(pool.get_shader_parameter("wide")), 12.0, 18.0, "metres across the pool")
	assert_almost_eq(float(pool.get_shader_parameter("heat")), float(run.get_shader_parameter("heat")), 0.001)


func test_the_crust_ridges_cracks_go_out_as_the_land_heals() -> void:
	var glow: Array[float] = []
	for r: float in [0.0, 0.5, 1.0]:
		var bt: AnvilOutskirts.Built = O.built("lava_ridge", 0, r)
		var found: bool = false
		for s: int in bt.mesh.get_surface_count():
			assert_ne(bt.mesh.surface_get_name(s), "basalt", "one stone for the whole ridge, no draw more")
			if bt.mesh.surface_get_name(s) == "crust":
				found = true
				glow.append(float((bt.mesh.surface_get_material(s) as ShaderMaterial).get_shader_parameter("crack_glow")))
		assert_true(found, "the ridge is crust")
	assert_eq(glow.size(), 3)
	assert_gt(glow[0], glow[1])
	assert_gt(glow[1], glow[2])
	assert_eq(glow[2], 0.0, "restored: cold")
