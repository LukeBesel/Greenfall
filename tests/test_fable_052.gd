extends GutTest
## [F052] The Command view's selection kernel (systems/fable/f052/selection_kernel.gd): one
## hex or a wider earned footprint, the same ids in preview and commit, at five- and six-sided
## cells, on coasts, beside base ground, at the river and at the signal's edge. docs/fable/F052.md.

const Kernel := preload("res://systems/fable/f052/selection_kernel.gd")
const SignalMask := preload("res://systems/fable/f051/signal_mask.gd")

var _g5: SphereGrid
var _gv: SphereGrid       # Verdance's real grid
var _p: PlanetData        # Verdance's real ground, river carved (as tests/test_bellford.gd builds it)
var _geo: Dictionary
var _town: PackedInt32Array


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_gv = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	var lv: int = SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ)
	_p = PlanetData.new(4471, lv, GlobeSpec.HEX_M) if lv >= 0 else PlanetData.new(4471, 0, GlobeSpec.HEX_M, GeoSphere.from_grid(_gv))
	_p.generate()
	var se: PackedFloat32Array = _p.elevation.duplicate()
	se.sort()
	var sea: float = se[int(se.size() * 0.25)]
	JourneyGround.dry_home(_p, _p.hubs[0], sea)
	_geo = BellfordRiver.carve(_p, _p.hubs[0], sea, Array(_p.hubs.slice(1)))
	_town = _gv.cells_within(_gv.centers[_p.hubs[0]], 430.0, _p.hubs[0])


func _rng(seed_n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	return r


func _dir(r: RandomNumberGenerator) -> Vector3:
	var z: float = r.randf_range(-1.0, 1.0)
	var a: float = r.randf_range(0.0, TAU)
	var s: float = sqrt(maxf(0.0, 1.0 - z * z))
	return Vector3(s * cos(a), z, s * sin(a))


func _land(c: int) -> bool:
	return _p.state[c] != PlanetData.State.WATER


## Graph distance by a plain search that visits neighbours in a shuffled order.
func _reference(g: SphereGrid, anchor: int, rings: int, r: RandomNumberGenerator) -> PackedInt32Array:
	var dist: Dictionary = {anchor: 0}
	var queue: Array[int] = [anchor]
	while not queue.is_empty():
		var c: int = queue.pop_front()
		if int(dist[c]) == rings:
			continue
		var ns: Array = Array(g.neighbors(c))
		for i: int in range(ns.size() - 1, 0, -1):
			var j: int = r.randi_range(0, i)
			var tmp: Variant = ns[i]
			ns[i] = ns[j]
			ns[j] = tmp
		for j: int in ns:
			if j >= 0 and not dist.has(j):
				dist[j] = int(dist[c]) + 1
				queue.append(j)
	var rows: Array = []
	for c: int in dist:
		rows.append([int(dist[c]), c])
	rows.sort()
	var out := PackedInt32Array()
	for row: Array in rows:
		out.append(int(row[1]))
	return out


# --- Footprints at five- and six-sided cells --------------------------------------------------

func test_footprints_match_a_reference_at_pentagons_and_hexes() -> void:
	var r := _rng(5201)
	var sizes: Dictionary = {}
	var checked: int = 0
	for g: SphereGrid in [_g5, _gv]:
		var anchors: Array[int] = []
		for c: int in g.cell_count():
			if g.is_pentagon(c):
				anchors.append(c)
				for j: int in g.neighbors(c):
					if j >= 0:
						anchors.append(j)
						anchors.append(g.neighbors(j)[0])
		assert_eq(anchors.size(), 12 * 11, "all twelve five-sided cells and the cells round them")
		for i: int in 150:
			anchors.append(r.randi() % g.cell_count())
		for a: int in anchors:
			var last: Dictionary = {}
			for rings: int in [0, 1, 2, 3]:
				var fp: PackedInt32Array = Kernel.new(g).footprint(a, rings)
				if fp != _reference(g, a, rings, r):
					fail_test("cell %d rings %d differs from the reference" % [a, rings])
					return
				for c: int in last:
					assert_true(fp.has(c))
				last = {}
				for c: int in fp:
					last[c] = true
				assert_eq(last.size(), fp.size(), "no cell twice")
				sizes["%d:%d" % [rings, fp.size()]] = int(sizes.get("%d:%d" % [rings, fp.size()], 0)) + 1
				checked += 1
	assert_true(sizes.has("1:6") and sizes.has("1:7"), "five- and six-sided anchors")
	assert_true(sizes.has("2:16") and sizes.has("2:18") and sizes.has("2:19"), "a pentagon as anchor, beside one, far from one")
	gut.p("[F052] %d footprints equal the reference; rings:size counts %s" % [checked, str(sizes)])


func test_footprints_are_mutual_and_levels_never_shrink() -> void:
	var r := _rng(5202)
	var k := Kernel.new(_g5)
	var pairs: int = 0
	for i: int in 300:
		var a: int = i if i < 12 else r.randi() % _g5.cell_count()
		for rings: int in [1, 2]:
			for b: int in k.footprint(a, rings):
				assert_true(k.footprint(b, rings).has(a), "%d reaches %d, so %d reaches %d" % [a, b, b, a])
				pairs += 1
	assert_eq(Kernel.rings_for(0), 0)
	assert_eq(Kernel.rings_for(1), 1)
	assert_eq(Kernel.rings_for(2), 2)
	assert_eq(Kernel.rings_for(-4), 0)
	assert_eq(Kernel.rings_for(99), 2)
	assert_eq(Kernel.rings_for(2, [1, 3, 2] as Array[int]), 3, "a later level cannot be narrower")
	assert_eq(Kernel.rings_for(5, [] as Array[int]), 0)
	assert_eq(k.footprint(-1, 2).size(), 0)
	assert_eq(k.footprint(_g5.cell_count(), 2).size(), 0)
	assert_eq(k.footprint(40, -3), PackedInt32Array([40]))
	gut.p("[F052] %d reach pairs are mutual" % pairs)


# --- Preview and commit ------------------------------------------------------------------------

func test_preview_and_commit_hold_the_same_ids_on_real_coasts() -> void:
	var k := Kernel.new(_gv)
	var allow: Callable = _land
	var coast: int = 0
	var checked: int = 0
	var trimmed: int = 0
	for a: int in _town:
		if not _land(a):
			continue
		var on_coast: bool = false
		for j: int in _gv.neighbors(a):
			if j >= 0 and not _land(j):
				on_coast = true
		coast += 1 if on_coast else 0
		for rings: int in [0, 1, 2]:
			var preview: Dictionary = k.select(a, rings, allow)
			var again: Dictionary = k.select(a, rings, allow)
			assert_eq(preview["ids"], again["ids"])
			var done: Dictionary = k.commit(preview, allow)
			if done["ids"] != preview["ids"] or (done["dropped"] as PackedInt32Array).size() != 0:
				fail_test("cell %d rings %d: commit differs from preview" % [a, rings])
				return
			assert_eq((preview["ids"] as PackedInt32Array)[0], a, "the anchor comes first")
			for c: int in (preview["ids"] as PackedInt32Array):
				if not _land(c):
					fail_test("cell %d rings %d selected water %d" % [a, rings, c])
					return
			assert_eq((preview["ids"] as PackedInt32Array).size() + (preview["blocked"] as PackedInt32Array).size(), k.footprint(a, rings).size())
			trimmed += 1 if (preview["blocked"] as PackedInt32Array).size() > 0 else 0
			checked += 1
	assert_gt(coast, 50, "the town has real shore")
	gut.p("[F052] %d real selections (%d anchors on the shore, %d trimmed): preview == commit" % [checked, coast, trimmed])


func test_commit_only_drops_and_never_adds_when_the_ground_changes() -> void:
	var r := _rng(5203)
	var k := Kernel.new(_g5)
	var runs: int = 0
	for i: int in 200:
		var a: int = r.randi() % _g5.cell_count()
		var shut: Dictionary = {}
		for c: int in k.footprint(a, 3):
			if c != a and r.randf() < 0.3:
				shut[c] = true
		var allow := func(c: int) -> bool: return not shut.has(c)
		var preview: Dictionary = k.select(a, 2, allow)
		var frozen: PackedInt32Array = (preview["ids"] as PackedInt32Array).duplicate()
		# Between preview and commit: some cells get cleaned (shut), some shut ones open again.
		var later: Dictionary = shut.duplicate()
		for c: int in k.footprint(a, 3):
			if r.randf() < 0.25:
				later[c] = true
			elif r.randf() < 0.5:
				later.erase(c)
		var allow_later := func(c: int) -> bool: return not later.has(c)
		var done: Dictionary = k.commit(preview, allow_later)
		assert_eq(preview["ids"], frozen, "commit does not edit the preview")
		var merged := PackedInt32Array()
		var di: int = 0
		var dr: int = 0
		for c: int in frozen:
			if later.has(c):
				assert_eq((done["dropped"] as PackedInt32Array)[dr], c)
				dr += 1
			else:
				assert_eq((done["ids"] as PackedInt32Array)[di], c)
				di += 1
			merged.append(c)
		assert_eq(di, (done["ids"] as PackedInt32Array).size(), "nothing added")
		assert_eq(dr, (done["dropped"] as PackedInt32Array).size())
		runs += 1
	gut.p("[F052] %d commits after a change: kept order, dropped only, added none" % runs)


func test_a_blocked_anchor_selects_nothing_and_is_not_moved() -> void:
	var k := Kernel.new(_gv)
	var water: int = -1
	for c: int in _town:
		if not _land(c):
			for j: int in _gv.neighbors(c):
				if j >= 0 and _land(j):
					water = c
	assert_gt(water, -1, "a river hex with a bank beside it")
	for rings: int in [0, 1, 2]:
		var sel: Dictionary = k.select(water, rings, _land)
		assert_eq((sel["ids"] as PackedInt32Array).size(), 0, "nothing on the bank is taken instead")
		assert_eq(sel["reason"], "anchor_blocked")
		assert_eq(sel["anchor"], water)
		assert_eq(k.commit(sel, _land)["ids"], PackedInt32Array())
	assert_eq(k.select(-7, 1, _land)["reason"], "off_grid")
	assert_eq(k.select(_gv.cell_count(), 1, _land)["reason"], "off_grid")
	assert_eq(k.select(_town[0], 2, func(_c: int) -> bool: return true)["reason"], "")


# --- The river, base ground and the signal's edge ----------------------------------------------

func _west(c: int) -> bool:
	return BellfordRiver.west(_geo, BellfordRiver.to_site(_geo, _gv.centers[c]))


func test_a_wide_brush_never_paints_the_other_bank_of_the_real_river() -> void:
	var k := Kernel.new(_gv)
	var sizes: Array[int] = [1, 2, 3, 4, 5]
	var naive_cross: Dictionary = {}
	var kernel_cross: Dictionary = {}
	var checked: int = 0
	var west_n: int = 0
	var east_n: int = 0
	for rings: int in sizes:
		naive_cross[rings] = 0
		kernel_cross[rings] = 0
	for a: int in _town:
		if not _land(a):
			continue
		var side: bool = _west(a)
		west_n += 1 if side else 0
		east_n += 0 if side else 1
		for rings: int in sizes:
			var sel: Dictionary = k.select(a, rings, _land)
			for c: int in (sel["ids"] as PackedInt32Array):
				if _west(c) != side:
					kernel_cross[rings] = int(kernel_cross[rings]) + 1
					break
			# What "every land cell in range" (the grid's cells_around, filtered) would take.
			for c: int in _gv.cells_around(a, rings):
				if _land(c) and _west(c) != side:
					naive_cross[rings] = int(naive_cross[rings]) + 1
					break
			checked += 1
	assert_gt(west_n, 100)
	assert_gt(east_n, 100)
	for rings: int in sizes:
		assert_eq(int(kernel_cross[rings]), 0, "rings %d: no selection reaches the other bank" % rings)
	assert_gt(int(naive_cross[5]), 0, "range alone does cross the real river once the brush is wide enough")
	gut.p("[F052] river: %d selections on %d west and %d east anchors. Crossing the river by brush size 1..5 rings: range alone %s, kernel %s" % [checked, west_n, east_n, str(naive_cross), str(kernel_cross)])


func test_a_one_hex_inlet_stops_even_the_smallest_wide_brush() -> void:
	# A strip of water one hex wide (the cells under a straight path), brush of one ring.
	var k := Kernel.new(_g5)
	var a: Vector3 = _g5.centers[3000]
	var b: Vector3 = (a + SphereMath.any_perpendicular(a) * (300.0 / _g5.radius_m)).normalized()
	var water: Dictionary = {}
	for c: int in k.arc_cells(a, b):
		water[c] = true
	var allow := func(c: int) -> bool: return not water.has(c)
	var bank: Dictionary = {}
	for c: int in water:
		for j: int in _g5.neighbors(c):
			if j >= 0 and not water.has(j):
				bank[j] = true
	var naive_jump: int = 0
	var checked: int = 0
	for anchor: int in bank:
		# The strip's two sides: flood the bank cells' land without crossing water.
		var mine: Dictionary = {anchor: true}
		var front: Array[int] = [anchor]
		while not front.is_empty():
			var c: int = front.pop_back()
			for j: int in _g5.neighbors(c):
				if j >= 0 and not water.has(j) and not mine.has(j) and _g5.great_circle_m(_g5.centers[j], _g5.centers[anchor]) < 60.0:
					mine[j] = true
					front.append(j)
		for rings: int in [1, 2]:
			for c: int in (k.select(anchor, rings, allow)["ids"] as PackedInt32Array):
				assert_true(mine.has(c), "anchor %d rings %d: %d is across the inlet" % [anchor, rings, c])
			for c: int in _g5.cells_around(anchor, rings):
				if not water.has(c) and not mine.has(c):
					naive_jump += 1
					break
			checked += 1
	assert_gt(naive_jump, 0, "range alone jumps the inlet")
	gut.p("[F052] one-hex inlet: %d selections stay on their side; range alone jumps it in %d" % [checked, naive_jump])


func test_base_ground_and_the_signal_edge_bound_the_selection() -> void:
	var k := Kernel.new(_gv)
	var home: int = _p.hubs[0]
	var yard: Dictionary = {}
	for c: int in _gv.cells_within(_gv.centers[home], 32.0, home):
		yard[c] = true
	var mask := SignalMask.new(_gv)
	mask.add_level_source(_gv.centers[home], 1)
	var allow := func(c: int) -> bool: return _land(c) and not yard.has(c) and mask.sees_cell(c)
	var at_yard: int = 0
	var at_edge: int = 0
	var checked: int = 0
	for a: int in mask.cells():
		for rings: int in [0, 1, 2]:
			var sel: Dictionary = k.select(a, rings, allow)
			if yard.has(a) or not _land(a):
				assert_eq(sel["reason"], "anchor_blocked")
				continue
			for c: int in (sel["ids"] as PackedInt32Array):
				if yard.has(c) or not mask.sees_cell(c):
					fail_test("anchor %d rings %d took %d (base ground or out of signal)" % [a, rings, c])
					return
			for c: int in (sel["blocked"] as PackedInt32Array):
				at_yard += 1 if yard.has(c) else 0
				at_edge += 1 if not mask.sees_cell(c) else 0
			assert_eq(k.commit(sel, allow)["ids"], sel["ids"])
			checked += 1
	assert_gt(at_yard, 0, "some brushes touched the yard")
	assert_gt(at_edge, 0, "some brushes touched the signal's edge")
	gut.p("[F052] %d selections by the yard and the signal edge; %d yard cells and %d out-of-signal cells left out" % [checked, at_yard, at_edge])


# --- Drags -------------------------------------------------------------------------------------

func _along(a: Vector3, b: Vector3, f: float) -> Vector3:
	var theta: float = a.angle_to(b)
	var tan: Vector3 = (b - a * a.dot(b)).normalized()
	return a * cos(theta * f) + tan * sin(theta * f)


func test_the_exact_path_matches_dense_sampling_and_has_no_gaps() -> void:
	var r := _rng(5204)
	var arcs: int = 0
	var cells_n: int = 0
	var extra: int = 0
	for g: SphereGrid in [_g5, _gv]:
		var k := Kernel.new(g)
		for i: int in 400:
			var a: Vector3 = g.centers[i % 12] if i < 60 else _dir(r)
			if i < 60:
				a = (a + _dir(r) * (r.randf_range(0.0, 40.0) / g.radius_m)).normalized()
			var b: Vector3 = (a + _dir(r) * (r.randf_range(1.0, 400.0) / g.radius_m)).normalized()
			var exact: PackedInt32Array = k.arc_cells(a, b)
			var dense: PackedInt32Array = k.arc_cells_sampled(a, b, 0.05)
			assert_eq(exact[0], g.cell_at_exact(a))
			assert_eq(exact[exact.size() - 1], g.cell_at_exact(b))
			for n: int in range(1, exact.size()):
				if not g.neighbors(exact[n - 1]).has(exact[n]):
					fail_test("arc %d: cells %d and %d are not joined" % [i, exact[n - 1], exact[n]])
					return
			var has: Dictionary = {}
			for c: int in exact:
				has[c] = true
			for c: int in dense:
				if not has.has(c):
					fail_test("arc %d: the sampled path crosses %d, the exact one does not" % [i, c])
					return
			extra += has.size() - dense.size() if has.size() > dense.size() else 0
			cells_n += exact.size()
			arcs += 1
		assert_eq(k.arc_fallbacks, 0, "the exact walk never needed the fallback")
	gut.p("[F052] %d paths, %d cells, all joined, every sampled cell found; %d corner clips shorter than 5 cm found only by the exact walk" % [arcs, cells_n, extra])


func test_a_drag_selects_the_same_cells_at_any_frame_rate() -> void:
	var r := _rng(5205)
	var k := Kernel.new(_gv)
	var home: Vector3 = _gv.centers[_p.hubs[0]]
	var allow := func(_c: int) -> bool: return true
	var gaps_before: int = 0
	var drags: int = 0
	var differing: int = 0
	for i: int in 120:
		var a: Vector3 = (home + _dir(r) * (r.randf_range(0.0, 300.0) / _gv.radius_m)).normalized()
		var b: Vector3 = (a + _dir(r) * (r.randf_range(60.0, 350.0) / _gv.radius_m)).normalized()
		var whole: Dictionary = k.stroke([a, b] as Array[Vector3], 0, allow)
		for frames: int in [2, 3, 7, 40]:
			var pts: Array[Vector3] = []
			for n: int in frames + 1:
				pts.append(_along(a, b, float(n) / float(frames)))
			var got: Dictionary = k.stroke(pts, 0, allow)
			var x: Array = Array(got["ids"])
			var y: Array = Array(whole["ids"])
			x.sort()
			y.sort()
			differing += 1 if x != y else 0
			var chain: PackedInt32Array = got["anchors"]
			for n: int in range(1, chain.size()):
				if not _gv.neighbors(chain[n - 1]).has(chain[n]):
					fail_test("drag %d at %d frames left a gap" % [i, frames])
					return
			drags += 1
		# Today: one hex per frame under the pointer (SphereCommand._process -> _brush).
		var per_frame: Array[int] = []
		for n: int in 4:
			per_frame.append(_gv.cell_at(_along(a, b, float(n) / 3.0)))
		for n: int in range(1, per_frame.size()):
			if per_frame[n] != per_frame[n - 1] and not _gv.neighbors(per_frame[n - 1]).has(per_frame[n]):
				gaps_before += 1
	assert_gt(gaps_before, 100, "one hex per frame leaves gaps on a fast drag")
	assert_lt(differing, drags / 50 + 1, "frame placement changes the result in under 2% of drags (rounding at a hex corner)")
	gut.p("[F052] %d drags at 2 to 40 frames: 0 gaps, %d differ from the one-piece drag. One hex per frame: %d gaps in 360 steps" % [drags, differing, gaps_before])


func test_a_wide_drag_along_the_river_stays_on_its_bank() -> void:
	var k := Kernel.new(_gv)
	var r := _rng(5206)
	var done: int = 0
	var refused: int = 0
	for i: int in 400:
		var a: int = _town[r.randi() % _town.size()]
		var b: int = _town[r.randi() % _town.size()]
		if not _land(a) or not _land(b) or _west(a) != _west(b):
			continue
		var s: Dictionary = k.stroke([_gv.centers[a], _gv.centers[b]] as Array[Vector3], 2, _land)
		var crossed_water: bool = (s["blocked_anchors"] as PackedInt32Array).size() > 0
		refused += 1 if crossed_water else 0
		for c: int in (s["ids"] as PackedInt32Array):
			assert_true(_land(c))
		if not crossed_water:
			for c: int in (s["ids"] as PackedInt32Array):
				if _west(c) != _west(a):
					fail_test("drag %d -> %d on one bank selected %d on the other" % [a, b, c])
					return
		done += 1
	assert_gt(done, 100)
	gut.p("[F052] %d same-bank drags with the widest brush; %d passed over water and took nothing there" % [done, refused])
