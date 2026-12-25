extends GutTest
## [orbD] Hub sites on the globe: PlanetEnvs.build_site / SitePrefab, SiteBuilders dispatch,
## SiteManager planet % over hub regions and growth.


class FakeGlobe:
	extends Node3D
	var grid: SphereGrid
	var terrain: SphereTerrain
	var cells: SphereCells
	var field: Variant = null
	var lumi: Node3D = null


func _globe(level: int = 4) -> FakeGlobe:
	var g := FakeGlobe.new()
	g.grid = SphereGrid.for_hex_size(level, 10.0)
	g.terrain = SphereTerrain.new(g.grid, 7)
	g.cells = SphereCells.new(g.grid.cell_count())
	add_child_autofree(g)
	return g


func test_globe_sizes_scale_from_verdance() -> void:
	var v: Dictionary = PlanetEnvs.globe("verdance")
	var a: Dictionary = PlanetEnvs.globe("anvil")
	var o: Dictionary = PlanetEnvs.globe("ochre")
	assert_gt(float(a["radius_m"]), float(v["radius_m"]))
	assert_lt(float(o["radius_m"]), float(v["radius_m"]))
	assert_gt(int(a["hub_count"]), int(v["hub_count"]))


func test_site_for_hub() -> void:
	assert_eq(SiteBuilders.site_for_hub("verdance", 0), "start_yard")
	assert_eq(SiteBuilders.site_for_hub("verdance", 4), "ruin_block")
	assert_eq(SiteBuilders.site_for_hub("anvil", 0), "foundry_yard")
	assert_eq(SiteBuilders.site_for_hub("tidewell", 0), "hub_stilts")  # [planet-looks] data/planets.json: Saltpan Landing is a stilt yard
	assert_eq(SiteBuilders.site_for_hub("rime", 0), "hub_camp")
	assert_eq(SiteBuilders.site_for_hub("ochre", 0), "hub_base")
	assert_eq(SiteBuilders.site_for_hub("ochre", 5), "toppled_excavator", "[planet-looks] a hub names its own prefab (data/planets.json)")
	assert_eq(SiteBuilders.tide_stage(1), 0)
	assert_eq(SiteBuilders.tide_stage(3), 1)
	assert_eq(SiteBuilders.tide_stage(5), 2)


func test_build_site_has_anchors_collision_and_restyles() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var xf := Transform3D(SphereGrid.frame(Vector3(0.3, 0.8, 0.2).normalized()), Vector3(5, 1800, 3))
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "rime", "prefab": "hub_camp", "transform": xf}, 1, 0.0)
	if not p.is_built:
		await p.rebuilt
	assert_true(p.is_built)
	assert_eq(root.global_transform.origin, xf.origin)
	for a: String in SitePrefab.ANCHORS:
		assert_not_null(p.anchor(a), a)
	assert_gt(p.find_children("*", "CollisionShape3D", true, false).size(), 0)
	# Anchors stay inside the clear core.
	assert_lt(p.anchor_local("rocket_pad").origin.length(), p.clear_core_m + 0.1)
	var content: Node = p.content
	p.set_stage(4)
	p.set_restoration(0.9)
	assert_eq(p.content, content, "Rime re-dresses in place (RimeHubSite.set_state)")


func test_tallstack_recovers_only_positions_buried_in_the_plinth() -> void:
	assert_true(AnvilSites.inside_tower_base(Vector3(4.5, 0, -4.8)), "old exit inside the plinth")
	assert_true(AnvilSites.inside_tower_base(Vector3(6, 0, 3.6)), "old scale inside the plinth")
	assert_false(AnvilSites.inside_tower_base(Vector3(10, 0, 0)), "walking beside the tower")
	assert_false(AnvilSites.inside_tower_base(Vector3(9, 0, 8)), "past an angled face")
	assert_false(AnvilSites.inside_tower_base(Vector3(7, 3, 0)), "standing on its roof")


func test_tallstack_lands_and_works_beside_the_tower() -> void:
	await _check_anvil_yard(9, "foundry_tower")


func test_the_pour_lands_and_works_clear_of_the_furnace() -> void:
	await _check_anvil_yard(7, "lava_forge")


func _check_anvil_yard(hub: int, prefab: String) -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var grid := SphereGrid.new()
	grid.radius_m = 3681.0
	var terrain := SphereTerrain.new(grid)
	terrain.set_noise(0.0, 1.0, 0.0, 1.0)
	var up := Vector3(0.3, 0.8, 0.2).normalized()
	var xf := Transform3D(SphereGrid.frame(up), up * terrain.R)
	var sm := SiteManager.new()
	autofree(sm)
	sm.planet_id = "anvil"
	sm.prefabs.resize(10)
	for i: int in 10:
		sm.sites.append({"transform": xf})
	var before := sm.pad_xf(hub)
	var p := PlanetEnvs.build_site(root, {"planet": "anvil", "hub_index": hub, "transform": xf}, 1, 0.0)
	if not p.is_built:
		await p.rebuilt
	sm.prefabs[hub] = p
	assert_eq(p.site_id, prefab)
	var purpose := HubPurpose.new()
	autofree(purpose)
	purpose.sm = sm
	for level: int in [1, 5]:
		if level > 1:
			p.set_state(level, 1.0)
			if not p.is_built:
				await p.rebuilt
		await get_tree().physics_frame
		var pad := sm.pad_xf(hub)
		assert_true(pad.is_equal_approx(before), "the in-flight destination agrees with the built pad")
		var foot: Vector3 = p.to_local(purpose.landmark(hub)["pos"])
		var approach: Vector3 = foot.direction_to(p.to_local(pad.origin))
		assert_true(SiteReach.free_at(p, terrain, foot + approach * 1.5))
		var space := p.get_world_3d().direct_space_state
		var deck := space.intersect_ray(PhysicsRayQueryParameters3D.create(pad.origin + up, pad.origin - up))
		assert_false(deck.is_empty(), "the landing gear sits on solid concrete")
		if not deck.is_empty():
			assert_lt((deck.position as Vector3).distance_to(pad.origin), 0.02)
		var probes: Array[Vector3] = [Vector3.ZERO, Vector3(4.5, 0, 3)]
		for half: float in [2.0, 5.0]:
			for sign_x: float in [-1.0, 1.0]:
				for sign_z: float in [-1.0, 1.0]:
					probes.append(Vector3(sign_x * half, 0, sign_z * half))
		for offset: Vector3 in probes:
			var at := pad * offset
			var ray := PhysicsRayQueryParameters3D.create(at + up * 150.0, at + up * 0.15)
			assert_true(space.intersect_ray(ray).is_empty(), "clear through the full stack height at %s" % offset)
			if absf(offset.z) < 5.0:
				assert_true(SiteReach.free_at(p, terrain, p.to_local(at)))
		var lay := await FarYard.prefab_layout(p, terrain)
		assert_false(lay.is_empty())
		assert_true(lay["far"].is_empty(), FarYard.layout_text(lay))
		for id: String in FarYard.LAYOUT_KEYS:
			var at: Vector3 = (lay[id] as Transform3D).origin
			assert_lt(at.distance_to(p.yard_frame.origin), 12.1, id)
			if hub == 9:
				assert_false(AnvilSites.inside_tower_base(at), id)


func test_verdance_ruin_block_footprints() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "hub_index": 2}, 1, 0.0)
	if not p.is_built:
		await p.rebuilt
	var vs: VerdanceSite = p.content.get_child(0) as VerdanceSite
	assert_not_null(vs)
	assert_gt(vs.footprints().size(), 0)
	# The hub yard (centre block) stays clear.
	for r: Rect2 in vs.footprints():
		assert_false(r.has_point(Vector2.ZERO))
	var ruined: int = 0
	for bd: Dictionary in vs.layout.all_buildings():
		if bool(bd.get("ruined", false)):
			ruined += 1
	assert_gt(ruined, 0)
	# [v1world] The flat city's buildings (CityView) with the flat facade dressing; the base level
	# still restyles the site in place.
	assert_true(VerdanceSite.CITY_BUILDINGS)
	assert_true(vs.city.buildings)
	assert_false(vs.dressing.skip_facades)
	var content: Node = p.content
	p.set_stage(4)
	assert_eq(p.content, content)
	assert_eq(vs.level, 4)


func test_planet_fraction_counts_built_hub_regions_only() -> void:
	var g := _globe()
	var sites: Array[Dictionary] = []
	for c: int in [0, g.grid.cell_count() / 2]:
		var s: Dictionary = g.terrain.reserve_site(c, 30.0, 10.0)
		assert_false(s.is_empty())
		sites.append(s)
	var sm := SiteManager.new()
	g.add_child(sm)
	sm.setup(g, "verdance", sites)
	sm.set_process(false)
	g.cells.state.fill(0)
	g.cells.junk.fill(1.0)
	assert_almost_eq(sm.planet_fraction(), 0.0, 0.001)
	var far: Dictionary = Hub._hub_cfg()["far_hub"]  # [v6pace] this test is about pct_over "built_regions"
	var was_over: Variant = far.get("pct_over", "built_regions")
	far["pct_over"] = "built_regions"
	for c: int in sm.regions[0]:
		g.cells.set_state(c, 1)
		g.cells.set_junk(c, 0.0)
	assert_almost_eq(sm.planet_fraction(), 1.0, 0.001, "only hub 0 is built")
	sm.set_built(1)
	var union: Dictionary = {}
	for k: int in 2:
		for c: int in sm.regions[k]:
			union[c] = true
	assert_almost_eq(sm.planet_fraction(), float(sm.regions[0].size()) / float(union.size()), 0.001)
	sm.set_built(1, false)
	far["pct_over"] = "all_regions"  # [v6pace] every hub region counts, woken or not: the % never drops at a wake
	assert_almost_eq(sm.planet_fraction(), float(sm.regions[0].size()) / float(union.size()), 0.001)
	far["pct_over"] = was_over
	sm.set_built(1)
	# A thriving hub greens cells past its region.
	var n: int = sm.grow(600.0)
	assert_gt(n, 0)
	assert_gt(sm.growth_m[0], 0.0)
	assert_eq(sm.growth_m[1], 0.0)
	var st: Dictionary = sm.save_state()
	sm.growth_m[0] = 0.0
	sm.load_state(st)
	assert_gt(sm.growth_m[0], 0.0)


func test_hop_is_short_and_low() -> void:
	assert_lt(HubHop.duration(1700.0), 10.0, "well under 10 s on screen")
	assert_eq(HubHop.duration(5000.0), HubHop.duration(1700.0), "Anvil's long hops cost the same")
	assert_almost_eq(HubHop.leg_alt(0.0, true), 0.0, 0.01)
	assert_almost_eq(HubHop.leg_alt(1.0, true), HubHop.CRUISE_ALT, 0.01)
	assert_almost_eq(HubHop.leg_alt(1.0, false), 0.0, 0.01)
	assert_lt(HubHop.CRUISE_ALT, 80.0, "the ground stays detailed terrain")


func test_sled_upgrade_registers_once_and_tiers_speed_up() -> void:
	var had: bool = Economy.upgrade_defs.has(HoverSled.UPGRADE_ID)
	var n: int = Economy.upgrade_order.size()
	HoverSled.register_upgrade()
	HoverSled.register_upgrade()
	assert_eq(Economy.upgrade_order.size(), n + (0 if had else 1))
	for tier: int in 3:
		assert_eq(roundi(Economy.upgrade_cost(HoverSled.UPGRADE_ID, tier).to_float()), [10000, 15000, 90000][tier])
	var saved: Variant = GameState.upgrades.get(HoverSled.UPGRADE_ID)
	GameState.upgrades[HoverSled.UPGRADE_ID] = 2
	assert_eq(HoverSled.owned_tier(), 2)
	if saved == null:
		GameState.upgrades.erase(HoverSled.UPGRADE_ID)
	else:
		GameState.upgrades[HoverSled.UPGRADE_ID] = saved
	assert_gt(float(HoverSled.tune(3)["speed_mult"]), float(HoverSled.tune(1)["speed_mult"]))
	# Cleanup: the flat game's list stays as shipped.
	if not had:
		Economy.upgrade_defs.erase(HoverSled.UPGRADE_ID)
		Economy.upgrade_order.erase(HoverSled.UPGRADE_ID)
		Economy._index_upgrades()


func test_sled_mount_retunes_motor_and_restores() -> void:
	var m := SphereMotor.new()
	var p := Patch.new()
	p.sphere_motor = m
	add_child_autofree(p)
	var s := HoverSled.new()
	s.lumi = p
	add_child_autofree(s)
	s.mount()
	assert_true(s.mounted)
	assert_gt(m.speed_mult, 2.0)
	assert_lt(m.accel, 16.0, "heavier inertia")
	assert_eq(s.get_parent(), p)
	s.dismount()
	assert_false(s.mounted)
	assert_eq(m.speed_mult, 1.0)
	assert_eq(m.accel, 16.0)
	assert_ne(s.get_parent(), p)


## On the sled when the numbers come up after a film, or when the world is left: the motor hummed on.
func test_the_sleds_motor_stops_with_the_game_and_with_its_world() -> void:
	for way: String in ["stopped", "left"]:
		var p := Patch.new()
		p.sphere_motor = SphereMotor.new()
		add_child(p)
		p.set_physics_process(false)
		var s := HoverSled.new()
		s.lumi = p
		add_child(s)
		s.mount()
		s._ride(0.016)
		var motor: AudioStreamPlayer = Audio._loop_players["sled_loop"]
		assert_true(motor.playing, "it runs")
		if way == "stopped":
			Audio.film_plays = true  # as behind those pages: Audio holds nothing itself
			get_tree().paused = true
			assert_false(motor.playing, "the game stands still")
			get_tree().paused = false
			Audio.film_plays = false
			s._ride(0.016)
			assert_true(motor.playing, "and goes on")
		p.free()  # the sled is his child while he rides
		assert_false(motor.playing, "the world is left (%s)" % way)
		Audio.loop("sled_loop", 0.0)


func test_boost_is_rebindable_without_conflicts() -> void:
	var names: Array = Settings.REBINDABLE.map(func(e: Array) -> String: return e[0])
	assert_true(names.has("boost"))
	assert_eq(Settings.conflicts(), {})
	assert_eq(Settings.event_label(Settings.binding("boost", false)), "Shift")


func test_start_yard_anchors_spaced_and_lane_open() -> void:
	var a: Dictionary = VerdanceSite.START_YARD_ANCHORS
	for k: String in ["pod", "bin", "shack", "generator", "composter", "radio", "locker", "nursery", "camera_bot", "signal_tower", "telescope", "stations", "lamps_0"]:
		assert_true(a.has(k), k)
	var inter: Array[String] = ["depot", "bench", "bin", "stations", "radio", "signal_tower", "telescope", "generator", "composter", "locker", "camera_bot", "nursery", "pod", "fabricator"]
	var all: Dictionary = {"depot": [Vector3(8.0, 0, 7.5)], "bench": [Vector3(-8.0, 0, 7.5)]}
	all.merge(a)
	for i: int in inter.size():
		var p: Vector3 = all[inter[i]][0]
		if inter[i] != "pod":
			assert_gt(absf(p.x), 2.5, inter[i] + " keeps the north lane open")
		for j: int in range(i + 1, inter.size()):
			assert_gt(p.distance_to(all[inter[j]][0]), 2.99, "%s / %s at least 3 m apart" % [inter[i], inter[j]])


func test_autowalk_detours_with_longer_sidesteps() -> void:
	var b := CharacterBody3D.new()
	add_child_autofree(b)
	b.global_position = Vector3(0, 1840, 0)
	var inp := SphereAutoInput.new(Vector3(0, 0, -1))
	inp.body = b
	b.velocity = Vector3(1.2, 0, 0)  # pressing into a mound: jitters but gets nowhere
	for k: int in 25:
		inp.update(0.1)
	assert_gt(absf(inp.get_world_move(0.0).x), 0.5, "stalled: sidestepping")
	var first: float = inp._side_dur
	for k: int in 25:
		inp.update(0.1)  # still blocked sideways: the other way, longer
	assert_gt(inp._side_dur, first)
	for k: int in 200:  # moving freely again
		b.global_position += Vector3(0.3, 0, 0)
		inp.update(0.1)
	assert_eq(inp._phase, 0, "back on its heading")
	assert_almost_eq(inp.get_world_move(0.0), Vector3(0, 0, -1), Vector3.ONE * 0.001)


func test_probe_clears_junk_inside_any_planets_buildings() -> void:
	var g := _globe(6)
	g.cells.state.fill(0)
	g.cells.junk.fill(1.0)
	var c0: int = 123
	var s: Dictionary = g.terrain.reserve_site(c0, 55.0, 20.0)
	assert_false(s.is_empty())
	var sites: Array[Dictionary] = [s]
	var sm := SiteManager.new()
	g.add_child(sm)
	sm.setup(g, "ochre", sites)
	sm.set_process(false)
	var p: SitePrefab = sm.build_hub(0)
	if not p.is_built:
		await p.rebuilt
	for k: int in 3:
		await get_tree().physics_frame
	sm.probe_cells(0, p)
	var clean: int = 0
	for c: int in s["cells"]:
		if not g.cells.is_dirty(c):
			clean += 1
	assert_gt(clean, 0, "cells under Ochre's hub buildings go clean")
	assert_lt(clean, s["cells"].size(), "open ground keeps its junk")


func test_detour_goes_round_buildings_along_the_streets() -> void:
	var g := _globe(6)
	var s: Dictionary = g.terrain.reserve_site(77, 100.0, 20.0)
	assert_false(s.is_empty())
	var sites: Array[Dictionary] = [s]
	var sm := SiteManager.new()
	g.add_child(sm)
	sm.setup(g, "verdance", sites)
	sm.set_process(false)
	var p: SitePrefab = sm.build_hub(0, true)
	if not p.is_built:
		await p.rebuilt
	sm.nearest = 0
	var vs: VerdanceSite = p.content.get_child(0) as VerdanceSite
	var rects: Array[Rect2] = vs.footprints()
	assert_gt(rects.size(), 0)
	# From the yard to the far side of a building compound: the straight line is blocked.
	var r: Rect2 = rects[0]
	var c: Vector2 = r.get_center()
	var far: Vector2 = c + (c - Vector2.ZERO).normalized() * (r.size.length() * 0.5 + 6.0)
	var xf: Transform3D = p.global_transform
	var from: Vector3 = g.terrain.ground((xf * Vector3(0, 0, 0)).normalized())
	var to: Vector3 = g.terrain.ground((xf * Vector3(far.x, 0, far.y)).normalized())
	var grown: Array[Rect2] = []
	for rr: Rect2 in rects:
		if not rr.grow(1.0).has_point(far):
			grown.append(rr.grow(1.0))
	if SiteManager._clear(Vector2.ZERO, far, grown):
		pass_test("this layout leaves that line clear")
		return
	var via: Vector3 = sm.detour(from, to)
	assert_gt(via.distance_to(to), 1.0, "a waypoint, not the target")
	var vl: Vector3 = xf.affine_inverse() * via
	assert_true(SiteManager._clear(Vector2.ZERO, Vector2(vl.x, vl.z), grown), "the leg to the waypoint is clear")
	# A clear line goes straight.
	assert_eq(sm.detour(from, from + (from - to) * 0.01), from + (from - to) * 0.01)


func test_rebuilt_town_cannot_inherit_the_last_landing_probe() -> void:
	var sm := SiteManager.new()
	add_child_autofree(sm)
	sm.set_process(false)
	var home := SitePrefab.new()
	var old := SitePrefab.new()
	var replacement := SitePrefab.new()
	for town in [home, old, replacement]:
		sm.add_child(town)
	sm.cells = SphereCells.new(1)
	sm.prefabs = [home, old]
	sm.probed = {0: true, 1: true}
	sm.free_hub(0)
	sm.free_hub(1)
	assert_true(sm.probed.has(0), "the permanent home yard stays ready")
	assert_eq(sm.prefab(0), home)
	assert_false(sm.probed.has(1))
	sm.prefabs[1] = replacement
	# A deferred probe can start on the frame the previous town leaves.
	assert_eq(await sm._probe_footprints(1, old), 0)
	assert_false(sm.probed.has(1), "an outdated probe must not mark the new yard ready")
	assert_eq(sm.prefab(1), replacement)


func test_growth_recovers_missed_ground_after_reload_without_touching_base_work() -> void:
	var g := _globe(6)
	var sites: Array[Dictionary] = [{"cell": 0}]
	var sm := SiteManager.new()
	g.add_child(sm)
	sm.setup(g, "verdance", sites)
	sm.set_process(false)
	g.cells.state.fill(1)
	g.cells.refresh_all()
	var gap := -1
	var pad := -1
	var rim := -1
	var beyond := -1
	for c: int in g.grid.cell_count():
		if sm._region_of.has(c):
			continue
		var d := g.grid.distance_m(0, c)
		if d < 311.4:
			gap = c
		elif d < 500.0:
			pad = c
		elif d > 1207.4 and d < 1211.4:
			rim = c
		elif d > 1220.0:
			beyond = c
	assert_false(-1 in [gap, rim, beyond, pad])
	if -1 in [gap, rim, beyond, pad]:
		return
	var home: int = sm.regions[0][1]
	g.cells.set_flag(pad, SphereCells.F_HUB)
	for c: int in [gap, rim, beyond, home, pad]:
		g.cells.set_state(c, 0)
	var field := SphereField.new(g.grid, g.terrain, g.cells, 4471)
	g.field = field
	field.landmark_defs = [{"id": "stove", "count": int(SphereField.FLAT_DISTRICT_HEXES) + 1}]
	var pieces := field.materialize(gap)
	assert_false(pieces.is_empty())
	assert_true(field._cell_landmark.has(gap))
	var was := field.cleaned_count
	sm.load_state({"growth": [SiteManager.GROW_MAX_M]})
	assert_eq(sm.grow(2.0), 2)
	assert_false(g.cells.is_dirty(gap))
	assert_false(g.cells.is_dirty(rim))
	assert_eq(field.cleaned_count, was + 2)
	assert_false(field._cell_landmark.has(gap))
	assert_eq(field.materialized[rim], 0)
	for pid: int in pieces:
		assert_eq(field.piece_alive[pid], 0)
	for c: int in [beyond, home, pad]:
		assert_true(g.cells.is_dirty(c))
	assert_eq(sm.grow(2.0), 0)


func test_growth_catches_up_in_batches_even_when_saved_at_the_cap() -> void:
	var g := _globe(5)
	var sm := SiteManager.new()
	g.add_child(sm)
	var sites: Array[Dictionary] = [{"cell": 0}]
	sm.setup(g, "verdance", sites)
	sm.set_process(false)
	g.cells.state.fill(1)
	g.cells.refresh_all()
	var left := SiteManager.GROW_BATCH + 1
	for c: int in g.grid.cells_within(g.grid.centers[0], 600.0):
		if not sm._region_of.has(c):
			g.cells.set_state(c, 0)
			left -= 1
			if left == 0:
				break
	assert_eq(left, 0)
	sm.load_state({"growth": [SiteManager.GROW_MAX_M]})
	assert_eq(sm.grow(2.0), SiteManager.GROW_BATCH)
	assert_eq(sm.grow(2.0), 1)
	assert_eq(sm.grow(2.0), 0)
	assert_eq(g.cells.world_counts.x, g.cells.world_counts.y)
