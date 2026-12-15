extends GutTest
## F098: a real Verdance town on a small globe (the fixture of tests/test_hub_sites.gd). After its
## last block is cleared, compare the incremental re-dress the game does in place with a full
## rebuild, and run repeated unloads looking for leftover colliders, duplicates and retained nodes.

const Census := preload("res://systems/fable/f098/scene_census.gd")


class FakeGlobe:
	extends Node3D
	var grid: SphereGrid
	var terrain: SphereTerrain
	var cells: SphereCells
	var field: Variant = null
	var lumi: Node3D = null


var g: FakeGlobe
var sm: SiteManager
var sites: Array[Dictionary] = []


func before_each() -> void:
	g = FakeGlobe.new()
	g.grid = SphereGrid.for_hex_size(6, 10.0)
	g.terrain = SphereTerrain.new(g.grid, 7)
	g.cells = SphereCells.new(g.grid.cell_count())
	add_child_autofree(g)
	g.cells.state.fill(0)
	g.cells.junk.fill(1.0)
	sites = []
	for c0: int in [77, 20000]:
		var s: Dictionary = g.terrain.reserve_site(c0, 100.0, 20.0)
		assert_false(s.is_empty(), "site at cell %d" % c0)
		sites.append(s)
	sm = SiteManager.new()
	g.add_child(sm)
	sm.setup(g, "verdance", sites)
	sm.set_process(false)


func _settle(frames: int = 4) -> void:
	for k: int in frames:
		await get_tree().physics_frame
	await get_tree().process_frame


func _build(i: int) -> SitePrefab:
	var t0 := Time.get_ticks_usec()
	var p: SitePrefab = sm.build_hub(i, true)
	if not p.is_built:
		await p.rebuilt
	await _settle()
	gut.p("[f098] hub %d built in %d ms" % [i, (Time.get_ticks_usec() - t0) / 1000])
	return p


func _clear_town(i: int) -> void:
	for c: int in sm.regions[i]:
		g.cells.set_junk(c, 0.0)
		g.cells.set_state(c, 1)


func test_incremental_redress_against_a_full_rebuild() -> void:
	var p: SitePrefab = await _build(1)
	var dirty: Dictionary = Census.take(p)
	var r0: float = p.restoration
	_clear_town(1)
	assert_almost_eq(sm.restoration_of(1), 1.0, 0.001, "the town's region is clean")
	# Incremental: what the game does in place when the town's level rises.
	var t0 := Time.get_ticks_usec()
	sm.set_level(1, 5)
	var inc_ms: int = (Time.get_ticks_usec() - t0) / 1000
	await _settle()
	assert_eq(sm.prefab(1), p, "the same prefab is kept")
	# Right after the change the retired layers are still there, shrinking, with collision off.
	var during: Dictionary = Census.take(p)
	var blocking := 0
	for n: Node in p.find_children("*", "StaticBody3D", true, false):
		var layer: Node = n.get_parent()
		if layer.name in ["Ruin", "Salvage"] and (n as StaticBody3D).collision_layer != 0:
			blocking += 1
	assert_eq(blocking, 0, "retired layers stop blocking on the same frame")
	await get_tree().create_timer(1.6).timeout  # the layers' own 0.7 s exit, then freed
	await _settle()
	var inc: Dictionary = Census.take(p)
	print("[f098] in-place, first frames: %d nodes (%d more than after the exit animation)" % [during.nodes, during.nodes - inc.nodes])
	var inc_restoration: float = p.restoration
	# Full: unload and build again at the same state.
	sm.free_hub(1)
	await _settle()
	t0 = Time.get_ticks_usec()
	var fresh: SitePrefab = await _build(1)
	var full_ms: int = (Time.get_ticks_usec() - t0) / 1000
	var full: Dictionary = Census.take(fresh)
	var d: Dictionary = Census.diff(inc, full)
	print("[f098] dirty town: %d nodes, %s" % [dirty.nodes, dirty.classes])
	print("[f098] incremental (%d ms): %d nodes, %s, restoration %.2f (was %.2f)" % [inc_ms, inc.nodes, inc.classes, inc_restoration, r0])
	print("[f098] full rebuild (%d ms): %d nodes, %s, restoration %.2f" % [full_ms, full.nodes, full.classes, fresh.restoration])
	print("[f098-diff] incremental vs full: %s" % [d])
	print("[f098-extra] colliders only in the in-place town: %s | only in the rebuilt town: %s" % [Census.extra_colliders(inc, full), Census.extra_colliders(full, inc)])
	print("[f098-dup] incremental bodies %s areas %s | full bodies %s areas %s" % [Census.duplicates(inc.bodies).size(),
		Census.duplicates(inc.areas).size(), Census.duplicates(full.bodies).size(), Census.duplicates(full.areas).size()])
	assert_almost_eq(fresh.restoration, 1.0, 0.001, "a rebuilt town knows it is clean")
	assert_eq(Census.duplicates(inc.areas).size(), Census.duplicates(full.areas).size(), "no extra duplicate interaction areas after the re-dress")
	assert_lt(inc_ms * 10, full_ms, "the in-place change is at least ten times cheaper than a rebuild")
	assert_eq(Census.duplicates(inc.bodies).size(), Census.duplicates(full.bodies).size(), "no extra duplicate colliders after the re-dress")
	# The reference finding: the in-place town still carries the restoration it was built with.
	assert_almost_eq(inc_restoration, r0, 0.001, "FINDING: the kept prefab's restoration is never refreshed")


func test_level_by_level_matches_the_rebuild_and_a_jump_keeps_one_hidden_layer() -> void:
	# Level by level, as play normally raises it: each retired layer is shown, then freed.
	var p: SitePrefab = await _build(1)
	_clear_town(1)
	for level: int in [2, 3, 4, 5]:
		sm.set_level(1, level)
		await get_tree().create_timer(1.6).timeout
	await _settle()
	var stepped: Dictionary = Census.take(p)
	assert_eq(sm.prefab(1), p, "still the same prefab: no rebuild")
	sm.free_hub(1)
	await _settle()
	var fresh: SitePrefab = await _build(1)
	var full: Dictionary = Census.take(fresh)
	var d: Dictionary = Census.diff(stepped, full)
	print("[f098-steps] level by level vs full: %s" % [d])
	assert_true(d.is_empty(), "raised level by level, the kept town matches a rebuilt one: %s" % [d])
	# A jump from level 1 past level 2 (a load, or several thresholds crossed at once).
	sm.free_hub(1)
	await _settle()
	sm.levels[1] = 1
	p = await _build(1)
	sm.set_level(1, 5)
	await get_tree().create_timer(1.6).timeout
	await _settle()
	var jumped: Dictionary = Census.take(p)
	var extra: Dictionary = Census.extra_colliders(jumped, full)
	var named: Array = extra.keys().filter(func(k: String) -> bool: return not k.contains("@"))
	print("[f098-jump] level 1 straight to 5: %d nodes against %d rebuilt | layers kept: %s" % [jumped.nodes, full.nodes, named])
	assert_eq(named, ["Content/VerdanceSite_ruin_block/Dressing/Salvage/Props"], "FINDING: the hidden Salvage layer is kept")
	var salvage: Node = p.find_child("Salvage", true, false)
	assert_false((salvage as Node3D).visible, "it is hidden")
	for b: Node in salvage.find_children("*", "StaticBody3D", true, false):
		assert_eq((b as StaticBody3D).collision_layer, 0, "and does not block")


func test_repeated_unloads_retain_nothing() -> void:
	await _build(0)
	var p: SitePrefab = await _build(1)
	_clear_town(1)
	sm.free_hub(1)
	await _settle(8)
	p = await _build(1)
	var first: Dictionary = Census.take(p)
	var root_children: int = sm.roots[1].get_child_count()
	var base: Dictionary = Census.engine()
	var rows: Array = []
	for cycle: int in 6:
		sm.free_hub(1)
		await _settle(8)
		assert_eq(sm.prefab(1), null)
		p = await _build(1)
		var now: Dictionary = Census.engine()
		var c: Dictionary = Census.take(p)
		rows.append({"nodes": now.nodes - base.nodes, "orphans": now.orphans - base.orphans, "objects": now.objects - base.objects,
			"resources": now.resources - base.resources, "town": c.nodes - first.nodes, "roots": sm.roots[1].get_child_count() - root_children,
			"diff": Census.diff(first, c).size()})
		print("[f098-cycle] %d: engine nodes %+d, orphans %+d, objects %+d, resources %+d | town nodes %+d, extra children under the site root %+d, census differences %d" % [
			cycle + 1, rows[-1].nodes, rows[-1].orphans, rows[-1].objects, rows[-1].resources, rows[-1].town, rows[-1].roots, rows[-1].diff])
	var last: Dictionary = rows[-1]
	assert_eq(last.roots, 0, "one town under the site root, not a stack of them")
	assert_eq(last.town, 0, "the rebuilt town has the same node count every time")
	assert_eq(last.diff, 0, "and the same colliders, areas, scripts and groups")
	assert_eq(last.orphans, 0, "no orphan nodes")
	assert_eq(rows[-1].nodes, rows[1].nodes, "engine node count is flat from the second cycle to the sixth")
	assert_lt(int(last.objects), 60, "non-node objects grow by a handful per cycle at most (reported, not root-caused)")
	assert_eq(Census.take(sm.prefab(0)).nodes > 0, true, "the home town is untouched")
