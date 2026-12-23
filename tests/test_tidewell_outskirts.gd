extends GutTest
## [tw-sea] Tidewell's outskirts (planet/planets/tidewell/outskirts_plan.gd): the same seed gives
## the same pieces whatever order the hexes are asked in, nothing stands on a base's clear ground
## or on a hub site hex, water kinds stand on water and land kinds on land for any sea share,
## solid pieces keep a gap, and the hook builds its node.

const Plan := preload("res://planet/planets/tidewell/outskirts_plan.gd")
const FREQ: int = 40  # 16 002 hexes, R about 575 m


func _world(sea: float, seed_v: int = 4471) -> Dictionary:
	var grid := SphereGrid.for_freq(FREQ, GlobeSpec.HEX_M)
	var terrain := SphereTerrain.new(grid, seed_v)
	var cells := SphereCells.new(grid.cell_count())
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 2.2
	var vals: Array = []
	for c: int in grid.cell_count():
		vals.append(noise.get_noise_3dv(grid.centers[c]))
	var sorted: Array = vals.duplicate()
	sorted.sort()
	var level: float = float(sorted[clampi(int(sea * sorted.size()), 0, sorted.size() - 1)]) if sea > 0.0 else -INF
	if sea >= 1.0:
		level = INF
	for c: int in grid.cell_count():
		cells.state[c] = 5 if float(vals[c]) < level else 0
	var hubs: Array[Vector3] = [Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0.2, 0).normalized(), Vector3(0.3, -1, 0.2).normalized()]
	var site_cell: int = grid.cell_at(hubs[1])
	for c: int in grid.cells_around(site_cell, 3):
		cells.flags[c] |= SphereCells.F_SITE
	return {"planet": null, "grid": grid, "terrain": terrain, "cells": cells, "hubs": hubs, "seed": seed_v, "keep_out": null, "focus": null}


func _plan(w: Dictionary) -> Plan:
	var p := Plan.new()
	p.setup(w["grid"], w["terrain"], w["cells"], w["hubs"], int(w["seed"]), null)
	return p


func _all(p: Plan, order: Array) -> Dictionary:
	var out: Dictionary = {}
	for c: int in order:
		out[c] = p.decide(c)
	return out


func _sample(grid: SphereGrid, step: int) -> Array:
	var out: Array = []
	for c: int in range(0, grid.cell_count(), step):
		out.append(c)
	return out


func test_same_seed_same_pieces_in_any_order() -> void:
	var w: Dictionary = _world(0.6)
	var order: Array = _sample(w["grid"], 3)
	var a: Dictionary = _all(_plan(w), order)
	var back: Array = order.duplicate()
	back.reverse()
	var b: Dictionary = _all(_plan(w), back)
	var n: int = 0
	var same: bool = true
	for c: int in order:
		if str(a[c]) != str(b[c]):
			same = false
			break
		n += (a[c] as Array).size()
	assert_true(same, "the same pieces on every hex, asked forwards or backwards")
	assert_gt(n, 200, "a sea world has things between its bases (%d pieces)" % n)
	var other: Dictionary = _all(_plan(_world(0.6, 99)), order)
	var differs: bool = false
	for c: int in order:
		if str(a[c]) != str(other[c]):
			differs = true
			break
	assert_true(differs, "another seed, another world")


func test_right_cell_type_and_clear_of_bases_for_any_sea_share() -> void:
	for sea: float in [0.0, 0.25, 0.7, 1.0]:
		var w: Dictionary = _world(sea)
		var grid: SphereGrid = w["grid"]
		var cells: SphereCells = w["cells"]
		var p: Plan = _plan(w)
		var wrong: int = 0
		var in_yard: int = 0
		var on_site: int = 0
		var kinds: Dictionary = {}
		for c: int in grid.cell_count():
			var lst: Array = p.decide(c)
			if lst.is_empty():
				continue
			if cells.flags[c] & SphereCells.F_SITE:
				on_site += lst.size()
			for e: Array in lst:
				var k: int = e[0]
				kinds[Plan.NAMES[k]] = true
				var at: Vector3 = (e[1] as Transform3D).origin.normalized()
				var wet: bool = cells.state[grid.cell_at(at)] == 5
				if (Plan.WHERE[k] == 0 and wet) or (Plan.WHERE[k] == 1 and not wet):
					wrong += 1
				if p.hub_edge_m(at) < 0.0:
					in_yard += 1
		assert_eq(wrong, 0, "sea %.2f: water kinds on water, land kinds on land" % sea)
		assert_eq(in_yard, 0, "sea %.2f: nothing on a base's clear ground" % sea)
		assert_eq(on_site, 0, "sea %.2f: nothing on a hub site's hexes" % sea)
		if sea == 0.0:
			assert_true(kinds.has("track") and kinds.has("shack"), "all land: tracks and shacks")
			assert_false(kinds.has("buoy") or kinds.has("pier"), "all land: no sea pieces")
		elif sea == 1.0:
			assert_true(kinds.has("buoy") and kinds.has("dolphin"), "all sea: buoyed channels")
			assert_false(kinds.has("track") or kinds.has("shack"), "all sea: no land pieces")
		else:
			for want: String in ["track", "buoy", "shack", "pier", "boat", "mangrove"]:
				assert_true(kinds.has(want), "sea %.2f: has %s" % [sea, want])


func test_routes_join_every_base_and_solids_keep_a_gap() -> void:
	var w: Dictionary = _world(0.5)
	var grid: SphereGrid = w["grid"]
	var p: Plan = _plan(w)
	var joined: Dictionary = {}
	for r: Array in p.routes:
		for i: int in (w["hubs"] as Array).size():
			if (w["hubs"][i] as Vector3).is_equal_approx(r[0]) or (w["hubs"][i] as Vector3).is_equal_approx(r[1]):
				joined[i] = true
	assert_eq(joined.size(), (w["hubs"] as Array).size(), "every base is on a route")
	var gap: float = float(p.cfg.get("min_gap_m", 2.4))
	var tight: int = 0
	var tracks_blocked: int = 0
	for c: int in grid.cell_count():
		var mine: Array = p.decide(c)
		var has_track: bool = false
		for e: Array in mine:
			if int(e[0]) == Plan.K_TRACK:
				has_track = true
		for e: Array in mine:
			if float(e[4]) <= 0.0:
				continue
			if has_track and not (int(e[5]) & Plan.F_ROUTE):
				tracks_blocked += 1
			for o: int in grid.neighbors(c):
				if o < c:
					continue
				for t: Array in p.decide(o):
					if float(t[4]) <= 0.0:
						continue
					var d: float = (e[1] as Transform3D).origin.distance_to((t[1] as Transform3D).origin)
					if d < (e[2] as Vector2).length() * 0.5 + (t[2] as Vector2).length() * 0.5 + gap - 0.01:
						tight += 1
	assert_eq(tight, 0, "no two solid pieces of neighbouring hexes closer than the gap")
	assert_eq(tracks_blocked, 0, "nothing solid on a track hex but its own way posts")
	assert_eq(p.is_track_cell(-1), false)


func test_hook_builds_its_node() -> void:
	var w: Dictionary = _world(0.6)
	var host := Node3D.new()
	add_child_autofree(host)
	var focus := Node3D.new()
	host.add_child(focus)
	w["focus"] = focus
	var grid: SphereGrid = w["grid"]
	var terrain: SphereTerrain = w["terrain"]
	focus.global_position = terrain.ground((Vector3(0, 1, 0) + Vector3(0.55, 0, 0.1)).normalized())
	var hooks: GDScript = load("res://planet/planets/tidewell/hooks.gd")
	var node: Node3D = hooks.call("outskirts", host, w)
	assert_not_null(node)
	assert_eq(node.get_parent(), host, "added to the host")
	assert_true(node.has_signal("keep_out_late") and node.has_method("is_track_cell") and node.has_method("ensure_decided"))
	for _i: int in 400:
		node.call("_process", 0.016)
		if bool(node.call("is_settled")):
			break
	assert_true(bool(node.call("is_settled")), "the ring round the focus is decided and drawn")
	var stats: Dictionary = node.get("stats")
	assert_gt(int(stats["items"]), 0, "pieces in view")
	var drawn: int = 0
	for ch: Node in node.get_children():
		if ch is MultiMeshInstance3D:
			drawn += (ch as MultiMeshInstance3D).multimesh.instance_count
	assert_eq(drawn, int(stats["items"]), "every piece in view is in a MultiMesh")
	# The junk keep-out: a solid land piece's middle is blocked, open ground far from any is not.
	var plan: Plan = node.get("plan")
	var checked: int = 0
	for c: int in grid.cells_within(focus.global_position.normalized(), 200.0):
		var lst: Array = plan.decide(c)
		if lst.is_empty() and not plan.is_water(c):
			var free: bool = true
			for o: int in grid.cells_around(c, 2):
				if not plan.decide(o).is_empty():
					free = false
			if free:
				assert_false(bool(node.call("blocks", grid.centers[c])), "open ground is not kept out")
				checked += 1
		for e: Array in lst:
			if Plan.WHERE[int(e[0])] != 1 and not plan.is_water(c) and int(e[0]) != Plan.K_TRACK:
				assert_true(bool(node.call("blocks", (e[1] as Transform3D).origin)), "%s keeps junk out" % Plan.NAMES[int(e[0])])
				checked += 1
	assert_gt(checked, 3, "keep-out checked on pieces and open ground")
	# Cleaning the hexes round a piece turns it to its restored look.
	var cells: SphereCells = w["cells"]
	for c: int in grid.cells_within(focus.global_position.normalized(), 200.0):
		if cells.state[c] == 5:
			cells.set_junk(c, 0.0)
		else:
			cells.set_state(c, 1)
	for _j: int in 200:
		node.call("_process", 0.05)
	assert_gt(int((node.get("stats") as Dictionary)["restored"]), 0, "cleaned hexes: restored pieces")
