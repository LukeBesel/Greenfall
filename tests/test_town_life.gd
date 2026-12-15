extends GutTest
## [v6life] Streets wake up block by block, small life over planted cells, and the local ambience:
## the rules that turn cell state into stages, counts and bed weights.


func test_a_block_wakes_in_stages_clean_then_planted() -> void:
	assert_eq(TownLife.rate(0, 0, 0).x, -1, "no ground of its own: follows its neighbours")
	assert_eq(TownLife.rate(10, 0, 0).x, 0)
	assert_eq(TownLife.rate(10, 5, 0).x, 0, "half clean is not swept yet")
	assert_eq(TownLife.rate(10, 6, 0).x, 1, "mostly clean: swept")
	assert_eq(TownLife.rate(10, 8, 3).x, 1, "planting does not skip the cleaning")
	assert_eq(TownLife.rate(10, 9, 0).x, 2, "clean: awake")
	assert_eq(TownLife.rate(10, 10, 1).x, 3, "clean and planted: alive")
	assert_eq(TownLife.rate(10, 7, 0).y, 700, "the clean share drives the grime")


func test_more_windows_glow_with_every_stage_and_only_from_dusk() -> void:
	for s: int in range(1, TownLife.LIT.size()):
		assert_gt(TownLife.LIT[s], TownLife.LIT[s - 1])
	assert_eq(TownLife.LIT[0], 0.0, "a dirty block is dark")
	assert_lt(TownLife.LIT[3], 0.7, "never every window")
	assert_eq(TownLife.dusk(0.5), 0.0, "noon")
	assert_eq(TownLife.dusk(0.9), 1.0, "night")
	assert_eq(TownLife.dusk(0.0), 1.0, "midnight")
	assert_between(TownLife.dusk(0.75), 0.2, 0.8, "they come on through dusk")


func test_lamps_come_on_before_signs() -> void:
	assert_lt(TownLife.LAMP_STAGE, TownLife.SIGN_STAGE)


func test_a_renewed_towns_windows_answer_the_last_light_without_rewriting_the_block() -> void:
	var site: VerdanceSite = add_child_autofree(VerdanceSite.new())
	var grid := SphereGrid.for_freq(8)
	site.position = Vector3.UP * grid.radius_m
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	for key: Vector2i in site.layout.blocks.keys():
		if key not in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
			site.layout.blocks.erase(key)
	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(site, grid, cells, 0)
	life._process(1.0)
	for direction: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT]:
		for ci: int in life._cells_of[direction]:
			cells.set_junk(ci, 0.0)
	life._process(TownLife.EASE_S)
	var clean := life._have.duplicate()
	var center := Vector2i.ONE * TownLife.HALF
	var east := center + Vector2i.RIGHT
	var west := center + Vector2i.LEFT
	var empty := center + Vector2i.UP
	var motion := Settings.reduced_motion
	Settings.reduced_motion = false
	var title := Control.new()
	site.add_child(title)
	life.welcome_home(title, site.to_global(Vector3.RIGHT * CityLayout.PITCH))
	life._process(0.43)
	assert_gt(life._img.get_pixelv(east).r, life._img.get_pixelv(west).r, "nearest homes first")
	assert_gt(BuildingDetail.material().get_shader_parameter("life_night"), 0.8)
	assert_eq(TownOutskirts.material().get_shader_parameter("life_night"), 0.0)
	life._process(1.3)
	assert_gt(life._img.get_pixelv(west).r, TownLife.LIT[3])
	assert_eq(life._img.get_pixelv(empty).r, 0.0, "junk stays dark")
	assert_eq(TownOutskirts.material().get_shader_parameter("life_night"), 1.0)
	title.free()
	assert_eq(BuildingDetail.material().get_shader_parameter("life_night"), 0.0, "boarding ends the lights")
	assert_between(life._img.get_pixelv(east).r, TownLife.LIT[2], TownLife.LIT[3])
	assert_eq(life._have, clean)
	assert_false(life.lights_on({"at": Vector3.RIGHT * CityLayout.PITCH, "node": site}))
	Settings.reduced_motion = true
	title = Control.new()
	site.add_child(title)
	life.welcome_home(title, site.global_position)
	var steady := life._img.get_pixelv(east)
	assert_eq(steady, life._img.get_pixelv(west))
	life._process(1.0)
	assert_eq(life._img.get_pixelv(east), steady)
	title.free()
	Settings.reduced_motion = motion


func test_swept_shop_windows_reopen_on_return_without_powering_the_signs() -> void:
	var site := VerdanceSite.new()
	var grid := SphereGrid.for_freq(8)
	site.position = Vector3.UP * grid.radius_m
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	for key: Vector2i in site.layout.blocks.keys():
		if key != Vector2i.RIGHT and key != Vector2i.LEFT:
			site.layout.blocks.erase(key)
	add_child_autofree(site)
	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(site, grid, cells, 0)
	var sign := {"at": Vector3.RIGHT * CityLayout.PITCH, "node": site}
	var east := Vector2i.ONE * TownLife.HALF + Vector2i.RIGHT
	var west := Vector2i.ONE * TownLife.HALF + Vector2i.LEFT
	life._process(1.0)
	assert_eq(life._img.get_pixelv(east).g, 0.0)
	for ci: int in life._cells_of[Vector2i.RIGHT]:
		cells.set_junk(ci, 0.0)
	life._process(TownLife.EASE_S * 0.5)
	assert_between(life._img.get_pixelv(east).g, 0.01, 0.99, "the shutter rises gradually")
	life._process(TownLife.EASE_S)
	var cleared := life._img.get_pixelv(east)
	assert_eq(cleared.g, 1.0, "fully open even if the crew never planted")
	assert_eq(life._img.get_pixelv(west).g, 0.0, "the other block stays shut")
	assert_false(life.lights_on(sign))

	var loaded := SphereCells.new(cells.n)
	assert_true(loaded.apply_dict(cells.to_dict()))
	var back := TownLife.attach(site, grid, loaded, 0)
	back._process(0.1)
	assert_same(BuildingDetail.material().get_shader_parameter("life_tex"), back._tex)
	assert_eq(back._img.get_pixelv(east), cleared, "already open on the first evaluation")
	assert_false(back.lights_on(sign))
	loaded.set_level(back._cells_of[Vector2i.RIGHT][0], 2)
	back._process(TownLife.EASE_S)
	assert_true(back.lights_on(sign))
	assert_eq(back._img.get_pixelv(east).b, 1.0)
	assert_eq(back._img.get_pixelv(east).g, 1.0)


func test_butterflies_only_over_planted_clean_land() -> void:
	assert_eq(Flutter.count_for(0, 0, 0), 0, "junk")
	assert_eq(Flutter.count_for(1, 1, 0), 0, "clean but bare")
	assert_eq(Flutter.count_for(1, 2, 0), 1, "planted")
	assert_eq(Flutter.count_for(1, 3, SphereCells.F_HUB), 0, "hub ground")
	assert_eq(Flutter.count_for(5, 3, 0), 0, "water")
	assert_gt(Flutter.count_for(1, 5, 0), Flutter.count_for(1, 2, 0))
	var total: int = 0
	for lv: int in 6:
		total = maxi(total, Flutter.count_for(1, lv, 0))
	assert_lte(total, 3, "sparse")


func test_ambience_is_wind_over_junk_leaves_over_green_and_quiet_between() -> void:
	var junk: Vector2 = LifeAmbience.weights(1.0, 0.0)
	assert_gt(junk.x, 0.9, "wind over the dump")
	assert_eq(junk.y, 0.0)
	var bare: Vector2 = LifeAmbience.weights(0.0, 0.0)
	assert_eq(bare.x, 0.0)
	assert_eq(bare.y, 0.0, "clean but bare ground is quiet")
	var lush: Vector2 = LifeAmbience.weights(0.0, 0.7)
	assert_eq(lush.x, 0.0, "no dump wind in the garden")
	assert_gt(lush.y, 0.9)
	var bed: Dictionary = LifeAmbience.bed_of("verdance")
	assert_false(bed.is_empty(), "Verdance's life bed is in data/sound.json")
	var ons: Array = []
	for lid: String in bed["loops"]:
		assert_lt(float(bed["loops"][lid][0]), -20.0, "beds stay under everything: " + lid)
		ons.append(str(bed["loops"][lid][1]))
	assert_has(ons, "dirty")
	assert_has(ons, "green")


func test_one_shots_are_rare_and_tied_to_the_ground() -> void:
	assert_false(LifeAmbience.when_ok("dirty", 0.3, 0.0, 0.0))
	assert_true(LifeAmbience.when_ok("dirty", 0.9, 0.0, 0.0))
	assert_false(LifeAmbience.when_ok("green_day", 0.0, 0.1, 0.0), "no birdsong over bare ground")
	assert_true(LifeAmbience.when_ok("green_day", 0.0, 0.5, 0.0))
	assert_false(LifeAmbience.when_ok("green_day", 0.0, 0.5, 1.0), "none at night")
	assert_false(LifeAmbience.when_ok("typo", 1.0, 1.0, 0.0), "an unknown condition never plays")
	for e: Array in LifeAmbience.bed_of("verdance")["events"]:
		assert_gte(float(e[1]), 60.0, "owner items 32 and 50: very little chirping: " + str(e[0]))
		assert_gte(float(e[7]), 60.0)


func test_ambience_measures_the_land_round_lumi() -> void:
	var c := SphereCells.new(16)
	for i: int in 4:
		c.set_junk(i, 0.0)
		c.set_green(i, 255)
	c.set_state(15, 5)  # water: not land
	var m: Vector2 = LifeAmbience.measure(c, PackedInt32Array([0, 1, 2, 3, 4, 5, 6, 7, 15]))
	assert_almost_eq(m.x, 0.5, 0.001, "half the land is still junk")
	assert_almost_eq(m.y, 0.5, 0.001, "half of it is fully green")


func test_life_values_come_from_data() -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/life.json"))
	assert_true(raw is Dictionary, "data/life.json parses")
	var d: Dictionary = raw["planets"]["_default"]
	assert_eq(TownLife.LIT.size(), 4)
	assert_almost_eq(TownLife.CLEAN_2, float(d["town"]["awake_at"]), 0.0001)
	assert_eq(CellVerdure.TARGET.size(), 6)
	assert_almost_eq(CellVerdure.TARGET[1], float(d["ground"]["green_per_level"][1]), 0.0001)
	assert_eq(Flutter.MAX_N, int(d["flutter"]["max"]))
	assert_eq(Flutter.COLORS.size(), (d["flutter"]["colors"] as Array).size())


func test_a_planet_block_overrides_only_what_it_names() -> void:
	LifeCfg.cfg()
	var keep: Dictionary = LifeCfg._cfg
	LifeCfg._cfg = {"planets": {"_default": {"town": {"swept_at": 0.5, "awake_at": 0.9}}, "ochre": {"town": {"awake_at": 0.8}}}}
	LifeCfg.use_planet("ochre")
	assert_almost_eq(LifeCfg.num("town", "awake_at", 0.0), 0.8, 0.0001)
	assert_almost_eq(LifeCfg.num("town", "swept_at", 0.0), 0.5, 0.0001, "the rest from _default")
	assert_eq(LifeCfg.floats("town", "lit_windows", [0.0, 1.0], 4), [0.0, 1.0] as Array[float], "a missing list falls back")
	LifeCfg._cfg = keep
	LifeCfg.use_planet("verdance")
	TownLife.configure()


func test_ambience_reads_its_numbers_from_the_data() -> void:
	var la := LifeAmbience.new()
	la.configure(LifeAmbience.bed_of("verdance"))
	var got: Dictionary = la.read_back()
	var bed: Dictionary = LifeAmbience.bed_of("verdance")
	assert_eq(got["loops"].size(), (bed["loops"] as Dictionary).size())
	assert_almost_eq(float(got["floor"]), float(bed["min_gap_floor_s"]), 0.001)
	assert_gte(float(got["floor"]), 60.0, "no life one-shot more than about once a minute")
	for e: Dictionary in got["events"]:
		assert_gte((e["gap"] as Vector2).x, 60.0, str(e["snd"]))
		assert_gte(float(e["min_gap"]), 60.0, str(e["snd"]))
	# Made-up data: every number comes through, and the floor holds even against the data's own gaps.
	la.configure({"rings": 5, "fade_s": 2.0, "min_gap_floor_s": 90.0,
		"mix": {"dirty_from": 0.1, "dirty_full": 0.2}, "when": {"green": 0.5},
		"loops": {"waves": [-31.0, "always"]},
		"events": [["chirp", 5.0, 9.0, -30.0, 1.0, 1.0, "green", 2.0]]})
	got = la.read_back()
	assert_eq(int(got["rings"]), 5)
	assert_almost_eq(float(got["fade_s"]), 2.0, 0.001)
	assert_almost_eq(float(got["loops"]["waves"]), -31.0, 0.001)
	assert_almost_eq(float(got["mix"]["dirty_full"]), 0.2, 0.001)
	assert_almost_eq(float(got["mix"]["green_full"]), 0.6, 0.001, "unnamed keys keep their default")
	assert_almost_eq(float(got["when"]["green"]), 0.5, 0.001)
	var ev: Dictionary = got["events"][0]
	assert_almost_eq((ev["gap"] as Vector2).x, 90.0, 0.001, "the floor lifts a short gap")
	assert_almost_eq(float(ev["min_gap"]), 90.0, 0.001)
	assert_almost_eq(float(ev["db"]), -30.0, 0.001)
	assert_gt(LifeAmbience.weights(0.15, 0.0, got["mix"]).x, 0.3, "the dirty bed starts where the data says")
	assert_false(LifeAmbience.when_ok("green", 0.0, 0.4, 0.0, got["when"]))
	la.free()


func test_last_repair_cell_hides_when_the_lens_and_street_counts_disagree() -> void:
	var life: TownLife = autofree(TownLife.new())
	var key := Vector2i.RIGHT
	assert_eq(life.last_repair_cell(key), -1)
	life.cells = SphereCells.new(3)
	life._progress[key] = Vector2i(1, 2)
	assert_eq(life.last_repair_cell(key), -1, "still mapping the street")
	life._cells_of[key] = PackedInt32Array([0, 1, 2])
	life._owner[0] = key
	life._owner[1] = key
	life._owner[2] = Vector2i.ZERO
	assert_eq(life.last_repair_cell(key), -1, "two owned hexes are still dirty")
	life.cells.set_junk(1, 0.05)
	assert_eq(life.last_repair_cell(key), 0, "cell zero is a valid last job")
	life.cells.set_flag(1, SphereCells.F_HUB)
	assert_eq(life.last_repair_cell(key), -1, "the denominator changed even though one hex remains")
	life.cells.set_flag(1, SphereCells.F_HUB, false)
	life._owner.erase(1)
	assert_eq(life.last_repair_cell(key), -1, "missing ownership cannot imply a shore")
	life._owner[1] = Vector2i.ZERO
	assert_eq(life.last_repair_cell(key), -1, "a remapped centre invalidates the old count")
	life._owner[1] = key
	life._cells_of[key] = PackedInt32Array([0, 1, 3])
	assert_eq(life.last_repair_cell(key), -1, "an index from a previous survey is out of bounds")


func test_block_repairs_belong_to_one_street_and_wait_for_the_last_hex() -> void:
	var site: VerdanceSite = add_child_autofree(VerdanceSite.new())
	var grid := SphereGrid.for_freq(8)
	site.position = Vector3.UP * grid.radius_m
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(site, grid, cells, 0)
	var motion := Settings.reduced_motion
	Settings.reduced_motion = false
	# Explicit boundary: 2 straddles the road with its centre on the east.
	# 3 is the reserved yard, 4 water. The shore has no centre of its own.
	var mid := Vector2i.ZERO
	var east := Vector2i.RIGHT
	var shore := Vector2i.DOWN
	var empty := Vector2i.LEFT
	life._scan = life._keys.size()
	life._cells_of = {mid:PackedInt32Array([0,1,2,3,4]), east:PackedInt32Array([1,2]),
			shore:PackedInt32Array([2,4]), empty:PackedInt32Array([3,4])}
	for i in 5:
		life._owner[i] = east if i == 2 else mid
		life._watch[i] = true
	cells.set_junk(0, 0.0)
	cells.set_flag(3, SphereCells.F_HUB)
	cells.set_state(4, 5)
	var events: Array[Vector2i] = []
	life.block_repaired.connect(func(key: Vector2i): events.append(key))
	life._process(0.1)
	assert_eq(life.block_counts(mid), Vector2i(1, 2))
	assert_eq(life.last_repair_cell(mid), 1, "the east street's dirty centre does not count here")
	assert_eq(life.last_repair_cell(east), 2)
	assert_eq(life.last_repair_cell(shore), 2, "a shore without centres uses touching land")
	assert_eq(life.last_repair_cell(empty), -1, "the yard and water have no repair job")
	assert_eq(life.repair_mix(mid), 0.0)
	assert_eq(life.stats.repaired, 0)
	cells.set_junk(1, 0.05)
	assert_eq(life.last_repair_cell(mid), -1, "the crew reached 95% before the next town poll")
	assert_eq(life.last_repair_cell(east), 2, "a neighbouring cleanup leaves the owner unchanged")
	life._process(TownLife.REPAIR_S * 0.5)
	assert_eq(events, [mid])
	assert_true(life.repaired_at(Vector3.ZERO))
	assert_eq(life.last_repair_cell(mid), -1, "clean owned land never borrows a dirty neighbour")
	assert_false(life.repaired_at(Vector3.RIGHT * CityLayout.PITCH))
	assert_false(life.is_repaired(shore))
	assert_eq(life.block_counts(empty), Vector2i.ZERO)
	assert_false(life.is_repaired(empty), "borrowed lights alone never grant repairs")
	assert_true(life.lights_on({"at": Vector3.LEFT * CityLayout.PITCH}))
	var pixel := Vector2i.ONE * TownLife.HALF
	assert_almost_eq(life._img.get_pixelv(pixel).a, 0.5, 0.005)
	life._process(TownLife.REPAIR_S)
	assert_eq(life._img.get_pixelv(pixel).a, 1.0)
	assert_eq(life._img.get_pixelv(pixel + east).a, 0.0)
	cells.set_level(0, 2)
	life._process(1.0)
	assert_eq(events, [mid], "planting does not replay the repair")
	Settings.reduced_motion = true
	var amounts: Array[float] = []
	life.block_repaired.connect(func(key: Vector2i): amounts.append(life.repair_mix(key)))
	cells.set_junk(2, 0.0)
	life._process(0.5)
	assert_eq(amounts, [1.0, 1.0], "east and shore settled before observers run")
	assert_true(life.is_repaired(shore))
	assert_eq(life.stats.repaired, 3)
	Settings.reduced_motion = motion


func test_finished_lot_stays_fixed_when_the_base_upgrades_or_reloads() -> void:
	var site: VerdanceSite = add_child_autofree(VerdanceSite.new())
	var grid := SphereGrid.for_freq(8)
	var cells := SphereCells.new(grid.cell_count())
	site.position = Vector3.UP * grid.radius_m
	site.site_id = "start_yard"
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	site.globe_ctx = {"grid": grid, "cells": cells, "xf": site.global_transform}
	site._lots.append({"c": Vector2.ZERO, "kind": "yard", "seed": 1})
	site._lots.append({"c": Vector2(0, -36), "kind": "landfill", "seed": 2})
	site._kit_state = "broken"
	await site._build_lots()
	var lot := site._lots[1]
	var empty := cells.to_dict()
	site.dressing = StreetDressing.new()
	site.add_child(site.dressing)
	var base := Node3D.new()
	base.name = "Base"
	site.dressing.add_child(base)
	var pools := MultiMeshInstance3D.new()
	pools.name = "Puddles"
	base.add_child(pools)
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://art/shaders/puddle.gdshader")
	pools.material_override = wet
	var life := TownLife.attach(site, grid, cells, 0)
	assert_same(wet.get_shader_parameter("life_tex"), life._tex)
	assert_eq(wet.get_shader_parameter("life_on"), 1.0)
	var deck := OutpostPad.deck_material()
	for i in 4:
		life._process(1.0)
	assert_same(deck.get_shader_parameter("life_tex"), life._tex)
	assert_same(lot.paving.get_shader_parameter("life_tex"), life._tex)
	assert_eq(lot.paving.get_shader_parameter("life_origin"), Vector2(0, -36))
	assert_true(lot.ground.visible)
	assert_false(lot.fresh.visible)
	for ci: int in life._cells_of[Vector2i.UP]:
		cells.set_junk(ci, 0.0)
	life._process(TownLife.REPAIR_S)
	assert_true(lot.fresh.visible)
	assert_false(lot.fresh.get_node("Grit").visible)
	assert_false(lot.fresh.get_node("Tufts").visible)
	assert_false(lot.ground.visible)
	site._kit_state = "repaired"
	await site._build_lots()
	assert_true(lot.fresh.visible)
	assert_false(lot.ground.visible)
	var loaded := SphereCells.new(cells.n)
	assert_true(loaded.apply_dict(cells.to_dict()))
	var back := TownLife.attach(site, grid, loaded, 0)
	assert_same(wet.get_shader_parameter("life_tex"), back._tex)
	var replays: Array[Vector2i] = []
	back.block_repaired.connect(func(key: Vector2i): replays.append(key))
	for i in 4:
		back._process(0.1)
	assert_true(replays.is_empty())
	assert_eq(back.repair_mix(Vector2i.UP), 1.0)
	assert_true(lot.fresh.visible)
	assert_same(deck.get_shader_parameter("life_tex"), back._tex)
	assert_true(loaded.apply_dict(empty))
	back._process(TownLife.REPAIR_S)
	assert_false(lot.fresh.visible)
	assert_true(lot.ground.visible)
	back.free()
	assert_null(deck.get_shader_parameter("life_tex"))


func test_sweeping_one_street_removes_only_its_spilled_bags_and_reuses_bin_footprints() -> void:
	var site: VerdanceSite = add_child_autofree(VerdanceSite.new())
	var grid := SphereGrid.for_freq(8)
	site.position = Vector3.UP * grid.radius_m
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	var street := StreetFurniture.new()
	site.furniture = street
	site.add_child(street)
	var east := Transform3D(Basis(), Vector3(30, 0, 2))
	var west := Transform3D(Basis(), Vector3(-30, 0, 2))
	street._litter.append({"key":Vector2i.RIGHT, "bag":east, "bin":east})
	street._litter.append({"key":Vector2i.LEFT, "bag":west, "bin":west})
	street._litter.append({"key":Vector2i.LEFT, "bag":Transform3D.IDENTITY})
	street._build_litter()
	var life := TownLife.attach(site, grid, SphereCells.new(grid.cell_count()), 0)
	for i in 4:
		life._process(1.0)
	assert_eq(street._bags.visible_instance_count, 3)
	assert_eq(street._fallen.visible_instance_count, 2)
	assert_eq(street._boxes.visible_instance_count, 0)
	for ci: int in life._cells_of[Vector2i.RIGHT]:
		life.cells.set_junk(ci, 0.0)
	life._process(TownLife.REPAIR_S)
	assert_eq(street._bags.visible_instance_count, 2)
	assert_eq(street._fallen.visible_instance_count, 1)
	assert_eq(street._boxes.visible_instance_count, 1)
	# Dummy rendering always returns identity from MultiMesh reads.
	if DisplayServer.get_name() != "headless":
		assert_eq(street._boxes.get_instance_transform(0), east)
		assert_eq(street._fallen.get_instance_transform(0), west)
	var boxes := street.get_node("Recycling") as MultiMeshInstance3D
	assert_gt(boxes.visibility_range_end, street.town_r)
	assert_true(boxes.custom_aabb.has_point(Vector3(street.town_r, 0, 0)))
	for ci: int in life._cells_of[Vector2i.LEFT]:
		life.cells.set_junk(ci, 0.0)
	life._process(TownLife.REPAIR_S)
	assert_eq(street._bags.visible_instance_count, 0)
	assert_eq(street._fallen.visible_instance_count, 0)
	assert_eq(street._boxes.visible_instance_count, 2)


func test_bench_repairs_follow_their_own_street_even_without_any_spills() -> void:
	var site: VerdanceSite = add_child_autofree(VerdanceSite.new())
	var grid := SphereGrid.for_freq(8)
	site.position = Vector3.UP * grid.radius_m
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	var street := StreetFurniture.new()
	site.furniture = street
	site.add_child(street)
	street.layout = site.layout
	street._body = PropColliders.body(street)
	# Replay the same wood and missing-board roll on two neighbouring streets.
	var roll := RandomNumberGenerator.new()
	for seed_value: int in 100:
		roll.seed = seed_value
		roll.randi()
		if roll.randf() < 0.25:
			street._rng.seed = seed_value
			street._bench(Vector2(36, 0), Vector2.RIGHT)
			street._rng.seed = seed_value
			street._bench(Vector2(-36, 0), Vector2.LEFT)
			var quay: StreetFurniture = add_child_autofree(StreetFurniture.new())
			quay.layout = CityLayout.new(4471, CityLayout.PITCH)
			quay.layout.blocks.erase(Vector2i.LEFT)
			quay._body = PropColliders.body(quay)
			quay._rng.seed = seed_value
			quay._bench(Vector2(-36, 0), Vector2.LEFT)
			assert_true(quay._missing.is_empty(), "a seat outside the surveyed streets starts intact")
			assert_eq(quay._rng.state, street._rng.state)
			break
	street._build_litter()
	assert_null(street._bags)
	assert_eq(street._slats.size(), 1)
	var boards: MultiMesh = street._slats.values()[0]
	var seats: Array = street._missing.values()[0]
	assert_eq(boards.instance_count, 2)
	assert_eq(boards.visible_instance_count, 0)
	var solids := street._body.get_children()
	assert_eq(solids.size(), 2)
	for i: int in 2:
		var local: Vector3 = (solids[i] as CollisionShape3D).transform.affine_inverse() * seats[i].xf.origin
		assert_true(local.is_equal_approx(Vector3(0, 0.025, -0.02)), "middle slat sits on the original seat")
	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(site, grid, cells, 0)
	for i in 4:
		life._process(1.0)
	for ci: int in life._cells_of[Vector2i.RIGHT]:
		cells.set_junk(ci, 0.0)
	life._process(TownLife.REPAIR_S)
	assert_eq(boards.visible_instance_count, 1)
	if DisplayServer.get_name() != "headless":
		assert_true(boards.get_instance_transform(0).is_equal_approx(seats[0].xf))
	var saved := cells.to_dict()
	for ci: int in life._cells_of[Vector2i.LEFT]:
		cells.set_junk(ci, 0.0)
	life._process(TownLife.REPAIR_S)
	assert_eq(boards.visible_instance_count, 2)
	street.set_state("restored")
	assert_same(boards.mesh.surface_get_material(0), KitMat.for_key("paint", "restored", false))
	var back := SphereCells.new(grid.cell_count())
	assert_true(back.apply_dict(saved))
	var loaded := TownLife.attach(site, grid, back, 0)
	for i in 4:
		loaded._process(0.1)
	assert_eq(boards.visible_instance_count, 1)
	assert_eq(street._body.get_children(), solids)


func test_quay_keeps_a_walkable_entrance_to_each_pier_and_rails_between_them() -> void:
	var street: StreetFurniture = add_child_autofree(StreetFurniture.new())
	street.layout = CityLayout.new(4471, CityLayout.PITCH)
	street._body = PropColliders.body(street)
	street._rng.seed = 4471
	street.town_r = 90.0
	# A straight shore at z=30. The shallow end puts the first pier on
	# a bench and railing tile, the next on a mooring bollard tile.
	street.water_fn = func(x: float, z: float) -> bool:
		return z > 30.0 and (z <= 39.0 or x >= -75.0)
	await street._waterfront()
	await wait_physics_frames(2)
	assert_eq(street.counts.get("piers", 0), 4)
	var space := street.get_world_3d().direct_space_state
	var body := CylinderShape3D.new()
	body.radius = Patch.BODY_R
	body.height = 0.95
	var walk := PhysicsShapeQueryParameters3D.new()
	walk.shape = body
	walk.collision_mask = PhysLayers.PROP
	walk.motion = Vector3(0, 0, 5)
	for x: float in [-75.0, -45.0, -15.0, 15.0]:
		walk.transform.origin = Vector3(x, 0.725, 28.5)
		assert_eq(space.cast_motion(walk)[0], 1.0, "walk straight onto the pier at %s" % x)
		var deck := PhysicsRayQueryParameters3D.create(Vector3(x, 1, 33), Vector3(x, -1, 33), PhysLayers.PROP)
		assert_eq(space.intersect_ray(deck).get("collider"), street._body, "solid deck at %s" % x)
	for x: float in [-78.0, -42.0, 18.0]:
		var rail := PhysicsRayQueryParameters3D.create(Vector3(x, 1, 30), Vector3(x, 1, 33), PhysLayers.PROP)
		assert_eq(space.intersect_ray(rail).get("collider"), street._body, "rail still stands at %s" % x)


func test_moored_and_sunken_boats_keep_their_weathering_on_a_yard_upgrade() -> void:
	var street: StreetFurniture = add_child_autofree(StreetFurniture.new())
	street._body = PropColliders.body(street)
	street._rng.seed = 4471
	street._boat(Vector2(80, 32), 0.4, false)
	street._boat(Vector2(90, 32), 0.8, true)
	await street._flush()
	var boats := street.get_node("Boats_0_0") as MeshInstance3D
	assert_eq(street.counts.boats, 2)
	assert_eq(street.prop_rects.size(), 2)
	assert_eq(street._body.get_child_count(), 2)
	assert_eq(boats.visibility_range_end, 330.0)
	var paint := boats.get_surface_override_material(0)
	assert_same(paint, KitMat.for_key("paint", "broken", false))
	street.set_state("restored")
	assert_same(boats.get_surface_override_material(0), paint)


func test_skipping_a_return_flight_restores_the_correct_street_in_the_landing_frame() -> void:
	var manager: SiteManager = add_child_autofree(SiteManager.new())
	manager.nearest = 0
	var grid := SphereGrid.for_freq(8)
	var cells := SphereCells.new(grid.cell_count())
	var views: Array[TownLife] = []
	for i in 2:
		var prefab := SitePrefab.new()
		manager.prefabs.append(prefab)
		manager.add_child(prefab)
		prefab.content = Node3D.new()
		prefab.add_child(prefab.content)
		var site := VerdanceSite.new()
		prefab.content.add_child(site)
		site.position = Vector3.UP * grid.radius_m
		site.layout = CityLayout.new(4471, CityLayout.PITCH)
		views.append(TownLife.attach(site, grid, cells, i, manager))
		prefab.is_built = true
	for mat: ShaderMaterial in [BuildingDetail.material(), BuildingDetail.ivy_material()]:
		assert_same(mat.get_shader_parameter("life_tex"), views[0]._tex, "building town 2 never takes town 1's windows")
	manager.activate_landing(1)
	manager.prefab(0).hide()
	for mat: ShaderMaterial in [BuildingDetail.material(), BuildingDetail.ivy_material()]:
		assert_same(mat.get_shader_parameter("life_tex"), views[1]._tex)
	manager.activate_landing(0)
	views[1]._push_material()
	views[1].free()
	assert_true(manager.prefab(0).visible)
	for mat: ShaderMaterial in [BuildingDetail.material(), BuildingDetail.ivy_material()]:
		assert_same(mat.get_shader_parameter("life_tex"), views[0]._tex, "no wait for the next town tick")
		assert_eq(mat.get_shader_parameter("life_on"), 1.0)


func test_compact_vehicle_silhouettes_keep_round_tyres_and_fit_their_footprints() -> void:
	const Parked := preload("res://planet/street_vehicles.gd")
	var tyre := Parked._model(Parked.TYRE).get_aabb().size
	assert_almost_eq(tyre.y, tyre.z, 0.001, "round in side view")
	assert_almost_eq(tyre.y, 0.66, 0.001, "the hub is 33 cm above the road")
	for k in 3:
		var body := Parked._model(k).get_aabb()
		# Include the actual mirrors and bumpers in the silhouette. A long
		# hatch roof or a van rail left at its old length can overhang the box.
		var ratio := body.size.z / body.size.x
		assert_between(ratio, 1.85, 2.0 if k == 1 else 2.22, "body %d seen from above" % k)
		assert_almost_eq(body.get_center().z, 0.0, 0.005)
		assert_almost_eq(body.size.z, Parked.LENGTH[k] + 0.16, 0.005, "8 cm plates at both ends")
		assert_almost_eq(body.end.y, Parked.HEIGHT[k], 0.005, "roof meets the road when overturned")


func test_the_van_has_two_recessed_cargo_doors_and_fitted_side_panels() -> void:
	const Parked := preload("res://planet/street_vehicles.gd")
	var body := Parked._model(2)
	assert_eq(body.get_surface_count(), 1, "trim stays in the shared vehicle batch")
	var mesh := body.generate_triangle_mesh()
	var back: float = -Parked.LENGTH[2] / 2.0 + 0.10
	# Shoot from behind through the centre seam, the two door skins and
	# their outer rims. A missing or outward-facing recess cannot pass.
	for x: float in [-0.45, 0.45, -0.81, 0.81, 0.0]:
		var hit := mesh.intersect_segment(Vector3(x, 1.66, back - 0.2), Vector3(x, 1.66, back + 0.2))
		var depth := -0.012 if x == 0.0 else (0.032 if absf(x) < 0.6 else 0.0)
		assert_almost_eq(hit.get("position", Vector3.ZERO).z, back + depth, 0.003)
	for side: float in [-1.0, 1.0]:
		var hit := mesh.intersect_segment(Vector3(1.2 * side, 1.67, -1), Vector3(0.7 * side, 1.67, -1))
		assert_almost_eq(hit.get("position", Vector3.ZERO).x, side * (Parked.WIDTH[2] / 2.0 - 0.084 - 0.032), 0.003)


func test_wreck_wheels_stay_round_and_centred_on_both_axles() -> void:
	var street: StreetFurniture = autofree(StreetFurniture.new())
	street.layout = CityLayout.new(4471, CityLayout.PITCH)
	street._body = PropColliders.body(street)
	var roll := RandomNumberGenerator.new()
	# Find one upright and one overturned car whose first rim used to be squashed.
	for flipped in [false, true]:
		for candidate in 1000:
			roll.seed = candidate
			roll.randi()
			roll.randi()
			if roll.randf() <= 0.3 or (roll.randf() < 0.06) != flipped or roll.randf() >= 0.4:
				continue
			for i in 3:
				roll.randf()
			street._rng.seed = candidate
			street._car(Vector2(-36 if flipped else 36, 0), 0.23)
			assert_eq(street._rng.state, roll.state, "preserve all four wheel rolls")
			break
	var cars := street._parking.cars
	assert_eq(cars.size(), 2)
	street._parking.build(street, street.town_r)
	var wheels: MultiMesh = street.get_node("Wheels").multimesh
	assert_eq(wheels.visible_instance_count, 8)
	for c in cars.size():
		for i in 4:
			var wheel := StreetFurniture.Parked._wheel_pose(cars[c].kind, i)
			if DisplayServer.get_name() != "headless":
				wheel = cars[c].wreck.inverse() * wheels.get_instance_transform(c * 4 + i)
			assert_true(wheel.basis.get_scale().is_equal_approx(Vector3.ONE))
			assert_almost_eq(wheel.origin.y, 0.33, 0.001, "hub stays on the axle")


func test_overturned_vehicles_show_a_recessed_floor_that_clears_the_road_on_blocks() -> void:
	const Parked := preload("res://planet/street_vehicles.gd")
	for k in 3:
		var body := Parked._model(k)
		var mesh := body.generate_triangle_mesh()
		var axle: float = Parked.LENGTH[k] * Parked.AXLE_FRACTION
		for z: float in [-axle, 0.0, axle]:
			var hit := mesh.intersect_segment(Vector3(0, 0, z), Vector3(0, 0.32, z))
			assert_false(hit.is_empty(), "the chassis covers the middle of the painted floor")
			var y: float = hit.get("position", Vector3.ZERO).y
			assert_almost_eq(y, 0.16 if z != 0 else 0.218, 0.002)
		assert_gt(body.get_aabb().position.y - Parked.STRIPPED_DROP, 0.06)


func test_hinterland_wreck_has_the_town_saloon_and_four_exposed_wheels_in_one_mesh() -> void:
	const Parked := preload("res://planet/street_vehicles.gd")
	var outskirts := Hinterland.new()
	var wreck := outskirts._prop_mesh("car")
	outskirts.free()
	var box := wreck.get_aabb()
	assert_eq(wreck.get_surface_count(), 1)
	assert_almost_eq(box.size.z, Parked._model(0).get_aabb().size.z, 0.001)
	assert_almost_eq(box.position.y, 0.0, 0.001, "tyres sit on the road")
	assert_almost_eq(box.end.y, Parked.HEIGHT[0], 0.001)
	assert_lt(box.size.x, Hinterland.CAR_CLEARANCE.x)
	assert_lt(box.size.z, Hinterland.CAR_CLEARANCE.y)
	# Look for an outboard hub beyond each door at axle height. A wheel
	# buried inside a sill still touches the road but fails this check.
	var hubs := {}
	for v: Vector3 in wreck.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(v.y - 0.33) < 0.001 and absf(v.x) > Parked.WIDTH[0] * 0.5 + 0.05 \
				and absf(absf(v.z) - Parked.LENGTH[0] * Parked.AXLE_FRACTION) < 0.001:
			hubs[Vector2(signf(v.x), signf(v.z))] = true
	assert_eq(hubs.size(), 4)


func test_hinterland_field_and_driveway_tyres_meet_a_dry_slope_without_moving_the_car() -> void:
	const Parked := preload("res://planet/street_vehicles.gd")
	var h: Hinterland = autofree(Hinterland.new())
	h.grid = SphereGrid.for_freq(8)
	h.terrain = SphereTerrain.new(h.grid, 4471)
	var c := 0
	while c < h.grid.cell_count() and h._hash01(c, 24) >= 0.3:
		c += 1
	assert_lt(c, h.grid.cell_count(), "a seeded driveway")
	var up := h.grid.centers[c]
	var b := SphereGrid.frame(up) * Basis(Vector3.UP, 0.37)
	# A site pad is a true plane. Offset its normal to give the car both roll and pitch.
	var n := (up + b.x * 0.13 - b.z * 0.09).normalized()
	var r := h.terrain.R
	h.terrain.sites.append({"dir": n, "h0": r * (up.dot(n) - 1.0),
			"cos_out": cos(70.0 / r), "flat": 60.0, "blend": 10.0})
	var yard := []
	h._yard(c, b, up, Vector2(9, 8), yard)
	assert_eq(yard.back()[0], -1)
	for xf: Transform3D in [Transform3D(b, up * r), yard.back()[1]]:
		h._wreck_poses.clear()
		var pose := h._wreck_pose(c, xf)
		assert_true(pose.basis.get_scale().is_equal_approx(Vector3.ONE))
		assert_gt(pose.basis.z.dot(xf.basis.z), 0.97, "same heading")
		assert_lt(pose.origin.normalized().distance_to(xf.origin.normalized()) * r, 0.001)
		for i in 4:
			var tyre := pose * (Parked._wheel_pose(0, i).origin - Vector3.UP * 0.33)
			assert_almost_eq((tyre - up * r).dot(n), 0.0, 0.002, "contact %d" % i)
		assert_eq(h._wreck_pose(c, xf), pose, "streaming reuses the same pose")


func test_hinterland_tyres_follow_the_rendered_dry_triangles() -> void:
	var h: Hinterland = autofree(Hinterland.new())
	h.grid = SphereGrid.for_freq(8)
	h.terrain = SphereTerrain.new(h.grid, 4471)
	var job := SphereChunkJob.new()
	job.grid = h.grid
	job.terrain = h.terrain
	job.chunk = h.grid.cell_chunk[0]
	job.lod = 0
	job.want_collision = true
	job.run()
	var c := h.grid.cells_in_chunk(job.chunk)[0]
	var region := PackedInt32Array([c])
	var vertices := {}
	for t in h.grid.nbr_count[c] * 4:
		var p := (job.faces[t * 3] + job.faces[t * 3 + 1] + job.faces[t * 3 + 2]) / 3.0
		assert_lt(h._tyre_ground(region, p.normalized(), vertices).distance_to(p), 0.002)
	assert_eq(vertices.size(), 1 + 3 * h.grid.nbr_count[c], "one sample per distinct vertex")


func test_stripped_wrecks_stand_on_blocks_with_exposed_brake_discs() -> void:
	const Parked := preload("res://planet/street_vehicles.gd")
	var mesh := Parked._model(Parked.STRIPPED)
	var box := mesh.get_aabb()
	assert_lt(box.end.x, Parked._model(Parked.TYRE).get_aabb().end.x, "fits inside the wheel face")
	var rim := 0
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		# The arch mask sits 62 mm out from the axle centre. Look for a
		# full disc face in front of it, not just a protruding centre cap.
		if v.x > 0.062 and absf(Vector2(v.y, v.z).length() - 0.167) < 0.001:
			rim += 1
	assert_gte(rim, 12)
	for k in 3:
		for i in 4:
			var wheel := Parked._wheel_pose(k, i)
			var fitted := wheel.translated_local(Vector3.DOWN * Parked.STRIPPED_DROP) * box
			assert_almost_eq(fitted.position.y, 0.0, 0.001, "block touches asphalt")
			assert_lt(maxf(absf(fitted.position.z), absf(fitted.end.z)), Parked.LENGTH[k] * 0.5)


func test_vehicle_repairs_keep_the_seeded_lane_and_follow_the_last_clean_hex() -> void:
	var site: VerdanceSite = add_child_autofree(VerdanceSite.new())
	var grid := SphereGrid.for_freq(8)
	site.position = Vector3.UP * grid.radius_m
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	var street := StreetFurniture.new()
	site.furniture = street
	site.add_child(street)
	street.layout = site.layout
	street._body = PropColliders.body(street)
	var roll := RandomNumberGenerator.new()
	# A stripped car in each block, one upside down. Reproduce the original
	# draw order so changing a wreck never moves a later piece of scenery.
	for side in [1, -1]:
		for candidate in 1000:
			roll.seed = candidate
			roll.randi()
			roll.randi()
			if roll.randf() > 0.3 or (roll.randf() < 0.06) != (side == 1):
				continue
			roll.randf_range(-3, 3)
			roll.randf_range(-4, 4)
			street._rng.seed = candidate
			street._car(Vector2(36 * side, 0), 0.23)
			assert_eq(street._rng.state, roll.state)
			break
	var cars := street._parking.cars
	assert_eq(cars.size(), 2)
	assert_lt(cars[0].wreck.basis.y.y, -0.99)
	assert_true(cars[1].wreck.basis.is_equal_approx(cars[1].upright.basis), "level on all four blocks")
	assert_almost_eq(cars[1].wreck.origin.y + 0.30, 0.21, 0.001, "clear sill")
	for car in cars:
		assert_true(car.wreck.basis.get_scale().is_equal_approx(Vector3.ONE))
		assert_true(car.upright.basis.get_scale().is_equal_approx(Vector3.ONE))
	var original := street.prop_rects.duplicate()
	street._parking.build(street, street.town_r)
	var wheels: MultiMesh = street.get_node("Wheels").multimesh
	var brakes: MultiMesh = street.get_node("Brakes").multimesh
	assert_eq(wheels.visible_instance_count, 0)
	assert_eq(brakes.instance_count, 4, "no blocks on a flipped car")
	assert_eq(brakes.visible_instance_count, 4)
	for child in street.get_children():
		if child is MultiMeshInstance3D:
			assert_true(child.get_meta("no_collide", false))
			assert_eq(child.multimesh.mesh.get_surface_count(), 1)
	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(site, grid, cells, 0)
	for i in 4:
		life._process(1.0)
	var east: PackedInt32Array = life._cells_of[Vector2i.RIGHT]
	for i in east.size() - 1:
		cells.set_junk(east[i], 0.0)
	life._process(TownLife.REPAIR_S)
	assert_eq(wheels.visible_instance_count, 0)
	cells.set_junk(east[-1], 0.0)
	life._process(TownLife.REPAIR_S)
	assert_eq(wheels.visible_instance_count, 4)
	assert_eq(brakes.visible_instance_count, 4, "the other car is still stripped")
	if DisplayServer.get_name() != "headless":
		var body: MultiMesh = street._parking._batches[cars[0].kind]
		assert_true(body.get_instance_transform(0).is_equal_approx(cars[0].upright))
		assert_eq(body.get_instance_custom_data(0).a, 1.0)
	var saved := cells.to_dict()
	for ci: int in life._cells_of[Vector2i.LEFT]:
		cells.set_junk(ci, 0.0)
	life._process(TownLife.REPAIR_S)
	assert_eq(wheels.visible_instance_count, 8)
	assert_eq(brakes.visible_instance_count, 0, "wheels replace the blocks and hubs")
	assert_true(cells.apply_dict(saved))
	life._process(TownLife.REPAIR_S)
	assert_eq(wheels.visible_instance_count, 4)
	assert_eq(brakes.visible_instance_count, 4, "stripped parts return on load")
	assert_eq(street.prop_rects, original)
	assert_eq(street._body.get_child_count(), 2)
