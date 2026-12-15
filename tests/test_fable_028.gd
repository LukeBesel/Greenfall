extends GutTest
## F028: painted orders that split and merge over thousands of cells. The
## incremental patches (systems/fable/f028/zone_patches.gd) must equal a flood
## fill reference after every change, must agree with the real SphereCrew on
## which patches finish and when, and must flood far less.

const ZonePatches := preload("res://systems/fable/f028/zone_patches.gd")
const Reference := preload("res://tools/fable/f028/zone_reference.gd")
const GRID_LEVEL := 5
const HUB := 100

static var _grid: SphereGrid


func before_all() -> void:
	if _grid == null:
		_grid = SphereGrid.new()
		_grid.generate(GRID_LEVEL)
		_grid.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)


func _fast() -> ZonePatches:
	return ZonePatches.new(_grid.nbr, _grid.nbr_count)


func _sorted(list: PackedInt32Array) -> PackedInt32Array:
	var out := list.duplicate()
	out.sort()
	return out


## A wandering brush stroke of `length` cells from `start`.
func _stroke(rng: RandomNumberGenerator, start: int, length: int) -> PackedInt32Array:
	var out := PackedInt32Array([start])
	var c := start
	for i: int in length - 1:
		var nbs := _grid.neighbors(c)
		c = nbs[rng.randi_range(0, nbs.size() - 1)]
		out.append(c)
	return out


func _same_everywhere(fast: ZonePatches, ref: Reference) -> String:
	var want := ref.partition()
	if fast.patch_count() != want.size():
		return "%d patches, the reference has %d" % [fast.patch_count(), want.size()]
	if fast.size() != ref.painted.size():
		return "%d painted cells, the reference has %d" % [fast.size(), ref.painted.size()]
	for first: int in want:
		var patch: PackedInt32Array = want[first]
		if _sorted(fast.patch_of(first)) != patch:
			return "patch of %d differs" % first
		var open := 0
		for c: int in patch:
			if not ref.done.has(c):
				open += 1
			if fast.patch_id(c) != fast.patch_id(first):
				return "cell %d is not named with its patch %d" % [c, first]
		if fast.open_in(first) != open:
			return "patch of %d: %d open, the reference has %d" % [first, fast.open_in(first), open]
	return ""


func test_random_splits_and_merges_equal_the_reference() -> void:
	for rng_seed: int in [28, 2028, 7]:
		var rng := RandomNumberGenerator.new()
		rng.seed = rng_seed
		var fast := _fast()
		var ref := Reference.new(_grid)
		var splits := 0
		var merges := 0
		var peak := 0
		var cells := _grid.cell_count()
		for op: int in 700:
			var roll := rng.randf()
			var before := ref.partition().size()
			if roll < 0.5 or ref.painted.size() < 200:
				var stroke := _stroke(rng, rng.randi_range(0, cells - 1) if roll < 0.2 or ref.painted.is_empty() else (ref.painted.keys()[rng.randi_range(0, ref.painted.size() - 1)] as int), rng.randi_range(8, 90))
				var is_done := rng.randf() < 0.15
				for c: int in stroke:
					if not ref.painted.has(c):
						ref.painted[c] = true
						if is_done:
							ref.done[c] = true
						fast.add(c, is_done)
				if ref.partition().size() < before:
					merges += 1
			elif roll < 0.75:
				var cut := _stroke(rng, ref.painted.keys()[rng.randi_range(0, ref.painted.size() - 1)], rng.randi_range(3, 40))
				for c: int in cut:
					ref.painted.erase(c)
					ref.done.erase(c)
					fast.erase(c)
				if ref.partition().size() > before:
					splits += 1
			else:
				for k: int in rng.randi_range(1, 60):
					var c: int = ref.painted.keys()[rng.randi_range(0, ref.painted.size() - 1)]
					var finish := rng.randf() < 0.8
					if finish:
						ref.done[c] = true
					else:
						ref.done.erase(c)
					fast.set_done(c, finish)
			peak = maxi(peak, ref.painted.size())
			# A few questions after every change, the whole partition now and then.
			for k: int in 6:
				if ref.painted.is_empty():
					break
				var probe: int = ref.painted.keys()[rng.randi_range(0, ref.painted.size() - 1)]
				if _sorted(fast.patch_of(probe)) != ref.patch_of(probe) or fast.open_in(probe) != ref.open_in(probe):
					fail_test("seed %d op %d: the patch of %d differs from the flood fill" % [rng_seed, op, probe])
					return
			var outside := rng.randi_range(0, cells - 1)
			if not ref.painted.has(outside) and (fast.has(outside) or fast.open_in(outside) != -1 or not fast.patch_of(outside).is_empty()):
				fail_test("seed %d op %d: unpainted cell %d has a patch" % [rng_seed, op, outside])
				return
			if op % 20 == 19:
				var wrong := _same_everywhere(fast, ref)
				if wrong != "":
					fail_test("seed %d op %d: %s" % [rng_seed, op, wrong])
					return
		assert_eq(_same_everywhere(fast, ref), "", "seed %d" % rng_seed)
		gut.p("seed %d: 700 changes, peak %d painted cells, %d patches at the end, %d changes split a patch and %d joined patches" % [rng_seed, peak, fast.patch_count(), splits, merges])
		assert_gt(peak, 3000, "thousands of painted cells")
		assert_gt(splits, 30)
		assert_gt(merges, 30)
		assert_true(fast.any_open() == (ref.done.size() < ref.painted.size()) or not fast.any_open())


func _crew() -> SphereCrew:
	var cells := SphereCells.new(_grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	cells.refresh_all()
	var crew := SphereCrew.new()
	crew.visuals = false
	crew.setup(_grid, cells, null, SphereSurface.new(_grid.radius_m))
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	add_child_autofree(crew)
	return crew


func _clean(crew: SphereCrew, c: int) -> void:
	crew.cells.set_state(c, 1)
	crew.cells.set_junk(c, 0.0)


func test_the_real_crew_finishes_the_same_patches_at_the_same_moments() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 28
	var crew := _crew()
	var fast := _fast()
	var said: Array[int] = []
	crew.area_finished.connect(func(n: int) -> void: said.append(n))
	var rounds := 0
	var total_said := 0
	for round: int in 260:
		var roll := rng.randf()
		var z: Dictionary = crew.zones.get("clean", {})
		if roll < 0.45 or z.size() < 150:
			for c: int in _stroke(rng, rng.randi_range(0, _grid.cell_count() - 1) if z.is_empty() or roll < 0.15 else (z.keys()[rng.randi_range(0, z.size() - 1)] as int), rng.randi_range(10, 80)):
				if crew.cells.is_dirty(c):
					crew.set_zone_cell("clean", c, true)
					fast.add(c)
		elif roll < 0.6:
			for c: int in _stroke(rng, z.keys()[rng.randi_range(0, z.size() - 1)], rng.randi_range(3, 30)):
				crew.set_zone_cell("clean", c, false)
				fast.erase(c)
		else:
			# Finish most of one patch, sometimes all of it.
			var patch := fast.patch_of(z.keys()[rng.randi_range(0, z.size() - 1)]).duplicate()
			var leave := 0 if rng.randf() < 0.6 else rng.randi_range(1, 3)
			for i: int in maxi(0, patch.size() - leave):
				_clean(crew, patch[i])
				fast.set_done(patch[i], true)
		said.clear()
		var painted: Array = crew.zones.get("clean", {}).keys()
		crew.prune_zones()
		var expect: Array[int] = []
		var live: Dictionary = crew.zones.get("clean", {})
		# The module names every finished patch without a flood.
		var asked := {}
		for c: int in painted:
			if not fast.has(c) or asked.has(fast.patch_id(c)):
				continue
			asked[fast.patch_id(c)] = true
			if fast.complete(c):
				expect.append(fast.take(c).size())
		said.sort()
		expect.sort()
		if said != expect:
			fail_test("round %d: the crew announced %s, the patches say %s" % [round, said, expect])
			return
		if live.size() != fast.size():
			fail_test("round %d: the crew keeps %d painted cells, the patches %d" % [round, live.size(), fast.size()])
			return
		for c: int in live:
			if not fast.has(c):
				fail_test("round %d: cell %d is painted in the crew only" % [round, c])
				return
		rounds += 1
		total_said += said.size()
	gut.p("%d rounds agreed; %d finished patches announced once each" % [rounds, total_said])
	assert_eq(rounds, 260)
	assert_gt(total_said, 30)


func test_one_big_patch_cleaned_hex_by_hex_floods_once_not_every_time() -> void:
	var crew := _crew()
	var fast := _fast()
	var ref := Reference.new(_grid)
	var blob := _grid.cells_around(HUB, 22)
	for c: int in blob:
		crew.set_zone_cell("clean", c, true)
		fast.add(c)
		ref.painted[c] = true
	var order := Array(blob)
	var rng := RandomNumberGenerator.new()
	rng.seed = 28
	for i: int in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held: int = order[i]
		order[i] = order[j]
		order[j] = held
	var said: Array[int] = []
	crew.area_finished.connect(func(n: int) -> void: said.append(n))
	# The crew: one flood for every finished hex (SphereCrew._finish_job).
	var z: Dictionary = crew.zones["clean"]
	var crew_done_at := -1
	var t0 := Time.get_ticks_usec()
	for i: int in order.size():
		_clean(crew, order[i])
		if crew._completed_patch(order[i], z, {}) > 0 and crew_done_at < 0:
			crew_done_at = i
	var crew_us := Time.get_ticks_usec() - t0
	# The same finishes through the patches.
	var fast_done_at := -1
	t0 = Time.get_ticks_usec()
	for i: int in order.size():
		fast.set_done(order[i], true)
		if fast.complete(order[i]) and fast_done_at < 0:
			fast_done_at = i
	var fast_us := Time.get_ticks_usec() - t0
	# What the floods cost, counted on the reference.
	for i: int in order.size():
		ref.done[order[i]] = true
		ref.patch_of(order[i])
	gut.p("%d-cell patch cleaned hex by hex: crew floods %d ms (%d cell visits), patches %d ms (%d cell visits), %.0f times faster" % [blob.size(), crew_us / 1000, ref.flooded, fast_us / 1000, fast.flooded, float(crew_us) / maxf(1.0, float(fast_us))])
	assert_eq(crew_done_at, order.size() - 1, "the crew completes the patch on its last hex")
	assert_eq(fast_done_at, crew_done_at, "and so do the patches")
	assert_eq(said, [blob.size()] as Array[int])
	assert_eq(fast.flooded, 0, "no flood without an erase")
	assert_eq(ref.flooded, blob.size() * blob.size())
	assert_gt(float(crew_us) / maxf(1.0, float(fast_us)), 20.0)


func test_an_erased_stroke_floods_its_patch_once() -> void:
	var fast := _fast()
	var ref := Reference.new(_grid)
	var blob := _grid.cells_around(HUB, 22)
	for c: int in blob:
		fast.add(c)
		ref.painted[c] = true
	# Cut the disc along a line of 30 cells, then ask about every cell.
	var cut := PackedInt32Array()
	for ring: int in 30:
		cut.append(_grid.cells_around(HUB, ring)[-1])
	var asked := -1
	for c: int in blob:
		if not cut.has(c):
			asked = c
			break
	for c: int in cut:
		fast.erase(c)
		ref.painted.erase(c)
		ref.patch_of(asked)  # a flood after each erased cell
	for c: int in blob:
		fast.open_in(c)
	gut.p("30 cells erased from a %d-cell patch: %d cell visits in the patches, %d in a flood after each erase" % [blob.size(), fast.flooded, ref.flooded])
	assert_lte(fast.flooded, blob.size(), "one flood of the stale patch")
	assert_gt(ref.flooded, 10 * fast.flooded)
	assert_eq(_same_everywhere(fast, ref), "")


func test_repainting_an_erased_cell_before_any_question_restores_it() -> void:
	var fast := _fast()
	var ref := Reference.new(_grid)
	var line := PackedInt32Array()
	for ring: int in 9:
		line.append(_grid.cells_around(HUB, ring)[-1])
	for c: int in line:
		fast.add(c)
		ref.painted[c] = true
	fast.set_done(line[4], true)
	ref.done[line[4]] = true
	fast.erase(line[4])
	fast.add(line[4])
	ref.done.erase(line[4])
	assert_eq(_same_everywhere(fast, ref), "", "erased and painted again: one patch, the cell open again")
	fast.erase(line[4])
	ref.painted.erase(line[4])
	assert_eq(_same_everywhere(fast, ref), "", "erased for good: two patches")
