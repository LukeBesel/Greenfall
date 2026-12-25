extends GutTest
## [anvil-outskirts] The foundry land between Anvil's bases (planet/planets/anvil/anvil_outskirts.gd):
## every piece builds in every look, near and far, inside its triangle and draw budget; its box
## colliders leave no narrow gap and no pocket; the plan between two bases is deterministic, keeps
## out of both bases and keeps its pieces apart; entries land on the globe where they should.

const O := preload("res://planet/planets/anvil/anvil_outskirts.gd")
const LOOKS: Array[float] = [0.0, 0.5, 1.0]
const BODY_R: float = 0.6  # a robot's half width, with a little to spare


func _rect(bx: Dictionary) -> Array:
	var p: Vector3 = bx["pos"]
	var s: Vector3 = bx["size"]
	return [Vector2(p.x, p.z), Vector2(s.x, s.z) * 0.5, float(bx["yaw"])]


## Distance from a point to a box's footprint (0 inside).
func _dist(pt: Vector2, r: Array) -> float:
	var l: Vector2 = (pt - (r[0] as Vector2)).rotated(float(r[2]))
	var h: Vector2 = r[1]
	return Vector2(maxf(absf(l.x) - h.x, 0.0), maxf(absf(l.y) - h.y, 0.0)).length()


func test_there_are_enough_distinct_pieces() -> void:
	assert_gte(O.PIECES.size(), 10)
	for p: String in O.PIECES:
		assert_true(O.SIZE.has(p), p + " has a footprint")
		assert_true(O.BUDGET.has(p), p + " has a budget")


func test_every_piece_builds_within_budget_in_every_look() -> void:
	for p: String in O.PIECES:
		for r: float in LOOKS:
			for v: int in O.VARIANTS:
				var near: Dictionary = O.cost(p, v, r, false)
				var far: Dictionary = O.cost(p, v, r, true)
				assert_gt(int(near["tris"]), 100, "%s r%.1f v%d has geometry" % [p, r, v])
				assert_lte(int(near["tris"]), int(O.BUDGET[p][0]), "%s r%.1f v%d near triangles" % [p, r, v])
				assert_lte(int(far["tris"]), int(O.BUDGET[p][1]), "%s r%.1f v%d far triangles" % [p, r, v])
				assert_lt(int(far["tris"]), int(near["tris"]), "%s r%.1f v%d far is lighter" % [p, r, v])
				assert_lte(int(near["surfaces"]), O.MAX_SURFACES, "%s r%.1f v%d draws" % [p, r, v])
				assert_lte(int(near["lights"]), 1, p + " at most one lamp")
				if r < 1.0:
					assert_eq(int(near["lights"]), 0, p + " dark until restored")


func test_every_surface_has_a_material() -> void:
	for p: String in O.PIECES:
		for r: float in LOOKS:
			var bt: AnvilOutskirts.Built = O.built(p, 1, r)
			for s: int in bt.mesh.get_surface_count():
				assert_not_null(bt.mesh.surface_get_material(s), "%s r%.1f surface %s" % [p, r, bt.mesh.surface_get_name(s)])


func test_looks_follow_restoration_and_are_cached() -> void:
	assert_eq(O.band(0.0), O.DERELICT)
	assert_eq(O.band(0.33), O.DERELICT)
	assert_eq(O.band(0.5), O.MENDED)
	assert_eq(O.band(0.8), O.RESTORED)
	assert_eq(O.band(1.0), O.RESTORED)
	assert_same(O.built("signal_box", 7, 0.1).mesh, O.built("signal_box", 7 + O.VARIANTS, 0.2).mesh, "one mesh per look and variant")
	assert_ne(O.built("signal_box", 7, 0.1).mesh, O.built("signal_box", 7, 0.9).mesh, "restored is another mesh")
	assert_eq(str(O.colliders("scrap_yard", 3, 0.0)), str(O.colliders("scrap_yard", 3, 0.0)), "same seed, same boxes")


func test_colliders_stay_in_the_footprint_and_leave_wide_gaps() -> void:
	for p: String in O.PIECES:
		var half: Vector2 = O.footprint(p) * 0.5
		for r: float in LOOKS:
			for v: int in O.VARIANTS:
				var rects: Array = []
				for bx: Dictionary in O.colliders(p, v, r):
					var rc: Array = _rect(bx)
					rects.append(rc)
					var reach: Vector2 = (rc[1] as Vector2)
					var ext := Vector2(absf(cos(rc[2])) * reach.x + absf(sin(rc[2])) * reach.y, absf(sin(rc[2])) * reach.x + absf(cos(rc[2])) * reach.y)
					assert_lte(absf((rc[0] as Vector2).x) + ext.x, half.x + 0.01, "%s r%.1f v%d box inside the footprint (x)" % [p, r, v])
					assert_lte(absf((rc[0] as Vector2).y) + ext.y, half.y + 0.01, "%s r%.1f v%d box inside the footprint (z)" % [p, r, v])
					assert_gte((bx["size"] as Vector3).y, 0.9 + O.SINK_M, p + " box is tall enough to stop a robot")
				for i: int in rects.size():
					for j: int in range(i + 1, rects.size()):
						var g: float = O.rect_gap(rects[i], rects[j])
						assert_true(g <= 0.05 or g >= O.GAP_M, "%s r%.1f v%d boxes %d and %d are %.2f m apart (closed, or at least %.1f)" % [p, r, v, i, j, g, O.GAP_M])


func test_no_piece_has_a_pocket() -> void:
	# Flood the free ground from outside the footprint: every free spot must be reached.
	var step: float = 0.4
	for p: String in O.PIECES:
		for r: float in LOOKS:
			var rects: Array = []
			for bx: Dictionary in O.colliders(p, 2, r):
				rects.append(_rect(bx))
			var half: Vector2 = O.footprint(p) * 0.5 + Vector2(3, 3)
			var nx: int = int(half.x * 2.0 / step) + 1
			var nz: int = int(half.y * 2.0 / step) + 1
			var free := PackedByteArray()
			free.resize(nx * nz)
			var n_free: int = 0
			for i: int in nx:
				for j: int in nz:
					var pt := Vector2(-half.x + i * step, -half.y + j * step)
					var ok: bool = true
					for rc: Array in rects:
						if _dist(pt, rc) < BODY_R:
							ok = false
							break
					free[i * nz + j] = 1 if ok else 0
					n_free += 1 if ok else 0
			var seen: int = 0
			var stack := PackedInt32Array([0])
			free[0] = 2
			while not stack.is_empty():
				var cur: int = stack[stack.size() - 1]
				stack.remove_at(stack.size() - 1)
				seen += 1
				var ci: int = cur / nz
				var cj: int = cur % nz
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var qi: int = ci + d.x
					var qj: int = cj + d.y
					if qi < 0 or qj < 0 or qi >= nx or qj >= nz or free[qi * nz + qj] != 1:
						continue
					free[qi * nz + qj] = 2
					stack.append(qi * nz + qj)
			assert_eq(seen, n_free, "%s r%.1f: all free ground is reachable from outside" % [p, r])


func test_build_makes_one_mesh_boxes_and_a_lamp_when_restored() -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var n: Node3D = O.build(holder, "pump_shed", 5, 1.0)
	assert_eq(n.find_children("*", "MeshInstance3D", true, false).size(), 1, "one draw node")
	assert_eq(n.find_children("*", "OmniLight3D", true, false).size(), 1, "its lamp is lit")
	assert_eq(n.get_node("Colliders").get_child_count(), O.colliders("pump_shed", 5, 1.0).size())
	assert_true((n.get_node("Mesh") as Node).has_meta("no_collide"), "SitePrefab leaves it to the boxes")
	var d: Node3D = O.build(holder, "pump_shed", 5, 0.0, {"colliders": false})
	assert_eq(d.find_children("*", "OmniLight3D", true, false).size(), 0, "dark while derelict")
	assert_null(d.get_node_or_null("Colliders"))
	assert_eq(int(d.get_meta("band")), O.DERELICT)
	var f: Node3D = O.build(holder, "pump_shed", 5, 1.0, {"far": true})
	assert_eq(f.find_children("*", "OmniLight3D", true, false).size(), 0, "no lamp on the far copy")


## A lamp that hangs high needs more reach and light than one over a door: seven metres at energy 1.1 for
## all of them left the ground under a five metre road lamp dark (0.16 where a base's lamp gives 1.2).
func test_every_lamp_lights_the_ground_under_it() -> void:
	var n: int = 0
	for p: String in O.PIECES:
		for v: int in O.VARIANTS:
			var l: Dictionary = O.lamp(p, v, 1.0)
			if l.is_empty():
				continue
			n += 1
			var h: float = (l["pos"] as Vector3).y
			# A lamp without shadows, as Godot works it out (attenuation 1).
			var got: float = pow(maxf(1.0 - pow(h / float(l["range"]), 4.0), 0.0), 2.0) / h * float(l["energy"])
			assert_gt(got, 0.4, "%s v%d: the lamp hangs %.1f m up and gives the ground %.2f" % [p, v, h, got])
			assert_lte(float(l["range"]), 13.0, p + ": no further than a base's lamp post")
	assert_gt(n, 10, "lamps were looked at")


func test_add_gives_a_bare_mesh_a_batcher_can_merge() -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var xf := Transform3D(Basis(Vector3.UP, 0.4), Vector3(10, 0, -4))
	var a: MeshInstance3D = O.add(holder, "ore_rail", 1, 1.0, xf)
	var b: MeshInstance3D = O.add(holder, "pipeline", 2, 1.0, Transform3D.IDENTITY)
	assert_eq(a.get_child_count(), 0)
	assert_eq(a.transform, xf)
	assert_same(a.mesh, O.built("ore_rail", 1, 1.0).mesh)
	var shared: bool = false
	for s: int in a.mesh.get_surface_count():
		for q: int in b.mesh.get_surface_count():
			shared = shared or a.mesh.surface_get_material(s) == b.mesh.surface_get_material(q)
	assert_true(shared, "pieces share material instances, so a patch merges per material")
	assert_true(O.lamp("ore_rail", 1, 1.0).is_empty(), "a bare rail has no lamp")
	assert_false(O.lamp("signal_box", 1, 1.0).is_empty(), "the signal box has one when restored")
	assert_true(O.lamp("signal_box", 1, 0.0).is_empty(), "and none while derelict")


func test_plan_is_deterministic_and_seeded() -> void:
	var a: Array[Dictionary] = O.plan(620.0, 11)
	var b: Array[Dictionary] = O.plan(620.0, 11)
	assert_eq(str(a), str(b), "same arguments, same plan")
	assert_ne(str(a), str(O.plan(620.0, 12)), "another seed, another plan")
	assert_gt(a.size(), 30)
	assert_eq(O.plan(120.0, 3, 75.0, 75.0).size(), 0, "bases that touch get nothing between them")


func test_plan_keeps_out_of_both_bases() -> void:
	for seed_v: int in [1, 2, 3, 77, 4471]:
		for dist: float in [230.0, 400.0, 760.0, 1500.0]:
			var ra: float = 60.0 + (seed_v % 3) * 15.0
			var rb: float = 90.0
			for e: Dictionary in O.plan(dist, seed_v, ra, rb):
				assert_true(O.has(str(e["piece"])), "known piece")
				var rc: Array = O.entry_rect(e)
				var h: Vector2 = rc[1]
				for cx: float in [-1.0, 1.0]:
					for cz: float in [-1.0, 1.0]:
						var corner: Vector2 = (rc[0] as Vector2) + Vector2(cx * h.x, cz * h.y).rotated(float(rc[2]))
						if corner.length() < ra or corner.distance_to(Vector2(dist, 0)) < rb:
							fail_test("%s at %.0f, %.0f reaches into a base (dist %.0f seed %d)" % [e["piece"], e["along"], e["side"], dist, seed_v])
							return
	pass_test("nothing inside a base's radius")


func test_plan_keeps_pieces_apart() -> void:
	for seed_v: int in [1, 5, 9, 4471]:
		for dist: float in [300.0, 900.0]:
			var p: Array[Dictionary] = O.plan(dist, seed_v)
			for i: int in p.size():
				for j: int in range(i + 1, p.size()):
					var g: float = O.rect_gap(O.entry_rect(p[i]), O.entry_rect(p[j]))
					var same_lane: bool = p[i].has("lane") and p[i].get("lane") == p[j].get("lane")
					if same_lane:
						assert_gte(g, -0.01, "lane pieces abut, never overlap")
					elif g < O.PLAN_GAP_M - 0.01:
						fail_test("%s and %s are %.2f m apart (dist %.0f seed %d)" % [p[i]["piece"], p[j]["piece"], g, dist, seed_v])
						return
	pass_test("footprints keep their distance")


func test_plan_tells_the_story_in_the_right_places() -> void:
	var dist: float = 900.0
	var p: Array[Dictionary] = O.plan(dist, 21)
	var count: Dictionary = {}
	for e: Dictionary in p:
		count[e["piece"]] = int(count.get(e["piece"], 0)) + 1
		match str(e["piece"]):
			"ore_rail", "derailed_wagon":
				assert_almost_eq(float(e["side"]), float(O.LANE["rail"]), 0.01, "the rail keeps its lane")
			"cottage_row", "notice_board":
				assert_true(float(e["along"]) < 75.0 + O.NEAR_M + 30.0 or float(e["along"]) > dist - 75.0 - O.NEAR_M - 30.0, "cottages and boards stand near a base")
			"slag_heap", "settling_pond", "scrap_yard", "chimney_stump":
				assert_gt(absf(float(e["side"])), 29.0, "heaps and ponds lie off the line")
		var half: Vector2 = O.footprint(str(e["piece"])) * 0.5
		var across: float = absf(sin(float(e["yaw"]))) * half.x + absf(cos(float(e["yaw"]))) * half.y
		assert_gte(absf(float(e["side"])) - across, O.CLEAR_M - 0.01, "%s leaves the middle of the way clear" % e["piece"])
	assert_gt(int(count.get("ore_rail", 0)), 20, "the rail runs the whole way")
	assert_gte(int(count.get("derailed_wagon", 0)), 1)
	assert_gte(int(count.get("pipeline", 0)), 6)
	assert_gte(int(count.get("cottage_row", 0)), 2)
	assert_gte(int(count.get("pylon_row", 0)), 4)
	assert_gte(int(count.get("signal_box", 0)), 1, "a signal box stands by the line near a base")
	assert_gte(count.size(), 10, "at least ten kinds of piece between two bases")


func test_place_flat_and_on_a_globe() -> void:
	var e: Dictionary = {"piece": "ore_rail", "along": 100.0, "side": 8.0, "yaw": 0.0}
	var t: Transform3D = O.place(Vector3(10, 0, 0), Vector3(10, 0, -500), e)
	assert_almost_eq(t.origin, Vector3(18, 0, -100), Vector3.ONE * 0.001, "right of the way when walking A to B")
	assert_almost_eq(t.basis.x, Vector3(0, 0, -1), Vector3.ONE * 0.001, "long axis along the way")
	assert_almost_eq(t.basis.y, Vector3.UP, Vector3.ONE * 0.001)
	var radius: float = 2944.0
	var a := Vector3(0, 1, 0)
	var b := Vector3(0, 1, 0).rotated(Vector3.RIGHT, 0.3)
	assert_almost_eq(O.distance(a, b, radius), 0.3 * radius, 0.01)
	var g: Transform3D = O.place(a, b, e, radius)
	assert_almost_eq(g.origin.length(), radius, 0.01, "on the sphere")
	assert_almost_eq(g.basis.y, g.origin.normalized(), Vector3.ONE * 0.0001, "up is the surface normal")
	assert_almost_eq(g.basis.determinant(), 1.0, 0.0001, "a proper frame")
	assert_almost_eq(O.distance(a, g.origin, radius), sqrt(100.0 * 100.0 + 8.0 * 8.0), 0.05, "100 m along, 8 m to the side")
	var mid: Transform3D = O.place(a, b, {"piece": "ore_rail", "along": 100.0, "side": 0.0, "yaw": 0.0}, radius)
	var right: Vector3 = (b - a).normalized().cross(a).normalized()
	assert_gt((g.origin - mid.origin).dot(right), 7.9, "+side is to the right on the globe too")
	assert_gt(g.basis.x.dot((b - a).normalized()), 0.95, "long axis towards B")


func test_links_join_each_base_to_its_nearest() -> void:
	var pts: Array[Vector3] = [Vector3(0, 0, 0), Vector3(100, 0, 0), Vector3(250, 0, 0), Vector3(1000, 0, 0)]
	var l: Array[Vector2i] = O.links(pts, 1)
	assert_true(l.has(Vector2i(0, 1)))
	assert_true(l.has(Vector2i(1, 2)) or l.has(Vector2i(0, 1)))
	assert_true(l.has(Vector2i(2, 3)), "the far base is joined to its nearest")
	for pair: Vector2i in l:
		assert_lt(pair.x, pair.y, "lower index first")
	assert_eq(str(l), str(O.links(pts, 1)))


# --- The land on a globe (anvil_outskirts_field.gd, the game's "outskirts" hook) ------------------

var _g_grid: SphereGrid
var _g_terrain: SphereTerrain


## A small globe with three bases (two of them close, so their ways meet), a stub of what
## OrbitSites hands the hook.
func _ctx(seed_v: int = 77, water: bool = false) -> Dictionary:
	if _g_grid == null:
		_g_grid = SphereGrid.for_freq(64, GlobeSpec.HEX_M)
	var grid: SphereGrid = _g_grid
	var terrain := SphereTerrain.new(grid, 7)
	_g_terrain = terrain
	var cells := SphereCells.new(grid.cell_count())
	cells.junk.fill(1.0)
	var hubs: Array[Vector3] = []
	var a := Vector3(0.2, 0.9, 0.3).normalized()
	var f: Basis = SphereGrid.frame(a)
	for off: Vector2 in [Vector2.ZERO, Vector2(520, 0), Vector2(430, 300)]:
		var c: int = grid.cell_at((a * terrain.R + f.x * off.x + f.z * off.y).normalized())
		var s: Dictionary = terrain.reserve_site(c, 82.0, 40.0)
		for sc: int in s["cells"]:
			cells.set_flag(sc, SphereCells.F_SITE)
		hubs.append(grid.centers[c])
	if water:
		for wc: int in grid.cells_within((hubs[0] + hubs[1]).normalized(), 45.0):
			cells.state[wc] = 5
	var focus := Node3D.new()
	add_child_autofree(focus)
	focus.global_position = hubs[0] * terrain.R
	var site := {"transform": Transform3D(SphereGrid.frame(hubs[0]), hubs[0] * terrain.R)}
	return {"planet": "anvil", "grid": grid, "terrain": terrain, "cells": cells, "hubs": hubs, "seed": seed_v,
		"keep_out": YardKeepOut.for_ground(site, terrain), "focus": focus, "prewarm": false}


func _field(ctx: Dictionary) -> AnvilOutskirtsField:
	var host: Node3D = add_child_autofree(Node3D.new())
	var field: AnvilOutskirtsField = O.hook(host, ctx) as AnvilOutskirtsField
	if field:
		field.set_process(false)
		for i: int in field.links.size():
			field._finish(i)
	return field


func test_the_hook_gives_the_game_a_node_with_the_hinterland_calls() -> void:
	var ctx: Dictionary = _ctx()
	var host: Node3D = add_child_autofree(Node3D.new())
	var node: Node3D = load("res://planet/planets/anvil/hooks.gd").call("outskirts", host, ctx)
	assert_not_null(node)
	assert_eq(node.get_parent(), host)
	assert_true(node.has_signal("keep_out_late"))
	assert_true(node.has_method("is_track_cell"))
	assert_true(node.has_method("ensure_decided"))
	assert_null(O.hook(host, {"grid": ctx["grid"], "terrain": ctx["terrain"], "cells": ctx["cells"], "hubs": [Vector3.UP]}), "one base: no land between")
	assert_null(O.hook(host, {}), "no globe: nothing")


func test_junk_about_to_be_laid_gets_its_way_planned_first() -> void:
	var ctx: Dictionary = _ctx()
	var host: Node3D = add_child_autofree(Node3D.new())
	var field: AnvilOutskirtsField = O.hook(host, ctx)
	field.set_process(false)
	assert_eq(field.all_pieces().size(), 0, "nothing is planned until asked")
	var hubs: Array = ctx["hubs"]
	var grid: SphereGrid = ctx["grid"]
	field.ensure_decided(grid.cell_at(((hubs[0] as Vector3) + (hubs[1] as Vector3)).normalized()))
	assert_gt(field.all_pieces().size(), 10, "the way through that cell is laid")
	var ko: YardKeepOut = ctx["keep_out"]
	for p: AnvilOutskirtsField.Piece in field.all_pieces():
		var d: Vector3 = p.xf.origin.normalized()
		assert_true(ko.blocks(d), p.piece + " keeps junk off its ground")
		assert_eq(ko.in_building(d), not O.LINE.has(p.piece), p.piece + ": only line pieces may be walked across")
		assert_true(field.is_track_cell(grid.cell_at(d)), p.piece + ": no mound under it")


func test_the_land_hangs_on_the_bases_and_the_seed() -> void:
	var one: AnvilOutskirtsField = _field(_ctx(77))
	var two: AnvilOutskirtsField = _field(_ctx(77))
	var other: AnvilOutskirtsField = _field(_ctx(78))
	assert_eq(one.links.filter(func(l: AnvilOutskirtsField.Link) -> bool: return not l.around).size(), 3, "three bases, each to its two nearest")
	assert_eq(one.links.filter(func(l: AnvilOutskirtsField.Link) -> bool: return l.around).size(), 3, "and the land round each of them")
	var a: Array = one.all_pieces().map(func(p: AnvilOutskirtsField.Piece) -> Array: return [p.piece, p.xf])
	var b: Array = two.all_pieces().map(func(p: AnvilOutskirtsField.Piece) -> Array: return [p.piece, p.xf])
	var c: Array = other.all_pieces().map(func(p: AnvilOutskirtsField.Piece) -> Array: return [p.piece, p.xf])
	assert_gt(a.size(), 40)
	assert_eq(a, b, "same bases and seed: the same land")
	assert_ne(a, c, "another seed: other land")
	# A save keeps the hexes that lie wholly under a piece as building ground (F_HUB): the same
	# land must stand after the load.
	var ctx: Dictionary = _ctx(77)
	var cells: SphereCells = ctx["cells"]
	var grid: SphereGrid = ctx["grid"]
	for p: AnvilOutskirtsField.Piece in one.all_pieces():
		cells.set_flag(grid.cell_at(p.xf.origin), SphereCells.F_HUB)
	var loaded: Array = _field(ctx).all_pieces().map(func(p: AnvilOutskirtsField.Piece) -> Array: return [p.piece, p.xf])
	assert_eq(loaded, a, "after a save and load: the same land")


func test_the_land_round_a_base_has_tall_things_every_way_you_look() -> void:
	for seed_v: int in [3, 4, 77]:
		var plan: Array[Dictionary] = O.round_plan(seed_v, 122.0)
		assert_eq(str(plan), str(O.round_plan(seed_v, 122.0)), "same seed, same places")
		var slots: Dictionary = {}
		for e: Dictionary in plan:
			var d: float = Vector2(float(e["along"]), float(e["side"])).length()
			var half: float = O.footprint(str(e["piece"])).length() * 0.5
			assert_between(d, 122.0 + half, O.ROUND_M - half + 0.01, "%s stays between the base and the rim" % e["piece"])
			slots[e["slot"]] = e["piece"]
		for t: String in AnvilLandmarks.TALL:
			assert_eq(slots.values().count(t), 2, "two of %s" % t)
			var looks: Dictionary = {}
			for e: Dictionary in plan:
				if e["piece"] == t:
					looks[int(e["seed"]) % AnvilLandmarks.VARIANTS] = true
			assert_eq(looks.size(), 2, "the two of %s differ" % t)
	var field: AnvilOutskirtsField = _field(_ctx())
	for l: AnvilOutskirtsField.Link in field.links:
		if not l.around:
			continue
		var tall: Array = l.pieces.filter(func(p: AnvilOutskirtsField.Piece) -> bool: return p.piece in AnvilLandmarks.TALL)
		assert_gte(tall.size(), 6, "tall things found room round base %d" % l.ia)
		assert_gte(l.pieces.size(), 18, "and much else")
		for i: int in l.pieces.size():
			for j: int in i:
				assert_gte(AnvilOutskirtsField.gap(l.pieces[i], l.pieces[j]), AnvilOutskirtsField.ROUND_GAP_M - 0.1, "%s and %s stand apart" % [l.pieces[i].piece, l.pieces[j].piece])


func test_nothing_floats() -> void:
	# Every piece reaches into the ground: its lowest part is well under the origin, at both ends if long.
	for p: String in AnvilLandmarks.PIECES:
		for r: float in LOOKS:
			for v: int in AnvilLandmarks.VARIANTS:
				for far: bool in [false, true]:
					var box: AABB = O.built(p, v, r, far).mesh.get_aabb()
					var low: float = -0.05 if p in ["boulders", "steam_shovel"] else -0.4
					assert_lt(box.position.y, low, "%s r%.1f v%d stands in the ground" % [p, r, v])
					var half: Vector2 = O.footprint(p) * 0.5
					assert_lte(maxf(-box.position.x, box.end.x), half.x + 1.0, "%s r%.1f v%d keeps to its footprint (x)" % [p, r, v])
					assert_lte(maxf(-box.position.z, box.end.z), half.y + 1.0, "%s r%.1f v%d keeps to its footprint (z)" % [p, r, v])


func test_pieces_stand_on_fit_ground_clear_of_bases_water_and_each_other() -> void:
	var ctx: Dictionary = _ctx(77, true)
	var field: AnvilOutskirtsField = _field(ctx)
	var grid: SphereGrid = ctx["grid"]
	var cells: SphereCells = ctx["cells"]
	var terrain: SphereTerrain = ctx["terrain"]
	var all: Array[AnvilOutskirtsField.Piece] = field.all_pieces()
	assert_gt(all.size(), 30)
	assert_gt(int(field.stats["dropped"]), 0, "the lake and the meeting ways cost some pieces")
	for p: AnvilOutskirtsField.Piece in all:
		var d: Vector3 = p.xf.origin.normalized()
		for h: Vector3 in ctx["hubs"]:
			assert_gt(h.angle_to(d) * terrain.R, 122.0, p.piece + " is off every base's ground")
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
			var cd: Vector3 = (p.xf * Vector3(q.x * p.size.x * 0.5, 0, q.y * p.size.y * 0.5)).normalized()
			var cell: int = grid.cell_at(cd)
			assert_ne(cells.state[cell], 5, p.piece + " is not in water")
			assert_false(cells.has_flag(cell, SphereCells.F_SITE), p.piece + " is not on a base's cells")
			var over: float = terrain.height(cd) - (((p.xf * Vector3(q.x * p.size.x * 0.5, 0, q.y * p.size.y * 0.5)).length()) - terrain.R)
			assert_between(over, -O.SINK_M, 0.45, p.piece + " sits on the ground (ground over its floor, m)")
		assert_gt(p.xf.basis.y.dot(d), cos(0.24), p.piece + " stands nearly upright")
	var worst: float = INF
	for i: int in all.size():
		for j: int in i:
			if all[i].link == all[j].link or all[i].xf.origin.distance_to(all[j].xf.origin) > 60.0:
				continue
			worst = minf(worst, AnvilOutskirtsField.gap(all[i], all[j]))
	assert_gte(worst, O.PLAN_GAP_M - 0.05, "pieces of two ways that meet keep apart")


func test_pieces_recover_with_the_land_and_collide_only_near_lumi() -> void:
	var ctx: Dictionary = _ctx()
	var field: AnvilOutskirtsField = _field(ctx)
	var cells: SphereCells = ctx["cells"]
	var grid: SphereGrid = ctx["grid"]
	var focus: Node3D = ctx["focus"]
	var p: AnvilOutskirtsField.Piece
	for q: AnvilOutskirtsField.Piece in field.all_pieces():
		if q.piece == "cottage_row":
			p = q
			break
	assert_not_null(p, "a cottage row stands somewhere")
	if p == null:
		return
	focus.global_position = p.xf.origin + p.xf.basis.z * 20.0
	for k: int in 400:  # the frames it takes: meshes one a frame, then the draw lists
		if not field._warm.is_empty():
			field._warm_one()
		elif field._dirty or field._last_pos == Vector3.INF:
			field._rebuild(focus.global_position)
		else:
			break
	assert_eq(p.band, O.DERELICT)
	assert_true(field._shapes.has(p), "boxes near Lumi")
	assert_gt(int(field.stats["near"]), 0)
	assert_gt(int(field.stats["far"]), 0, "far copies past %d m" % int(AnvilOutskirtsField.NEAR_M))
	for q2: Variant in field._shapes:
		assert_lt((q2 as AnvilOutskirtsField.Piece).xf.origin.distance_to(focus.global_position), AnvilOutskirtsField.COLLIDE_M + 20.0, "no boxes far from Lumi")
	assert_almost_eq(field.restoration(p), 0.0, 0.01)
	var rebuilds: int = int(field.stats["rebuilds"])
	for k2: int in 200:
		field._recover()
	assert_false(field._dirty, "nothing cleaned: nothing rebuilt")
	for c: int in grid.cells_within(p.xf.origin.normalized(), 80.0):
		cells.junk[c] = 0.0
	assert_almost_eq(field.restoration(p), 1.0, 0.01)
	for k3: int in 200:
		field._recover()
	assert_eq(p.band, O.RESTORED, "cleaned land restores the piece")
	assert_true(field._dirty, "its look is drawn again")
	assert_eq(int(field.stats["rebuilds"]), rebuilds)
	# Its lamp is lit now, and follows the sun as a base's lamps do: it burned as bright at noon.
	for far: bool in [false, true]:
		O.built(p.piece, p.seed_v, 1.0, far)
	field._colliders(focus.global_position)
	assert_gt(field._lamps.size(), 0, "a lamp near Lumi")
	if field._lamps.is_empty():
		return
	var lamp: OmniLight3D = field._lamps[0]
	var up: Vector3 = lamp.global_position.normalized() if lamp.global_position.length() > 500.0 else Vector3.UP
	var was: Vector3 = YardArt._to_sun
	YardArt.drive_night_lights(get_tree(), up)
	var noon: float = lamp.light_energy
	YardArt.drive_night_lights(get_tree(), -up)
	assert_gt(lamp.light_energy, 1.0, "lit at night")
	assert_lt(noon, lamp.light_energy * 0.2, "hardly by day")
	YardArt._to_sun = was
