extends GutTest
## O239 reference copy of tests/test_opus_041.gd (opus/O041-6762a034 @ 40635e0), paths moved
## to tools/opus/o239/o041 so the timing baseline runs on 6762a034. Not part of the suite.
## O041: randomized overlapping, disjoint and touching work orders on the real
## SphereCrew (far records). docs/opus/O041.md.
##   - one "Area clean!" cue per connected patch, none for paint over clean
##     ground, none lost, none doubled, through erases, Lumi's own pickups and
##     save round trips (independent ledger in tools/opus/o041/order_fuzz.gd);
##   - defect 1: a single painted tile claimed by nobody's job for good;
##   - defect 2: a cleaner sweeping beside a patch while paint waits;
##   - the prototype (systems/opus/o041/o041_crew.gd) fixes both on the same seeds.

const Fuzz := preload("res://tools/opus/o239/o041/order_fuzz.gd")
const Measure := preload("res://tools/opus/o239/o041/measure_one.gd")
const FixedCrew := preload("res://tools/opus/o239/o041/o041_crew.gd")

var _g: SphereGrid


func before_all() -> void:
	_g = Fuzz.new_grid()


func _fuzz(mix: String, s: int, fixed: bool) -> Fuzz:
	var f := Measure.one(_g, s, mix, 12, 900.0, 4000.0, self, fixed)
	return f


func _crew(fixed: bool) -> SphereCrew:
	var cells := SphereCells.new(_g.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	cells.refresh_all()
	var crew: SphereCrew = FixedCrew.new() if fixed else SphereCrew.new()
	crew.visuals = false
	crew.setup(_g, cells, null, SphereSurface.new(_g.radius_m))
	crew.rings = Fuzz.RINGS
	crew.hub_cell = Fuzz.HUB
	crew.depot_cell = Fuzz.HUB
	crew.hubs = PackedInt32Array([Fuzz.HUB])
	add_child_autofree(crew)
	return crew


func _ring_cell(ring: int) -> int:
	var inner := {}
	for c: int in _g.cells_around(Fuzz.HUB, ring - 1):
		inner[c] = true
	for c: int in _g.cells_around(Fuzz.HUB, ring):
		if not inner.has(c):
			return c
	return -1


## The ledger holds for every mix on the base: each removed patch got exactly
## one cue when it held worked paint, none otherwise; no partial removal; no
## clean patch left painted. (Seeds without the two defects: those end with
## an unserved tile, checked below.)
func test_completion_cues_match_connected_patches() -> void:
	for mix: String in ["paint", "edit", "reload"]:
		for s: int in [1, 2, 3, 4, 5, 6]:
			var f := _fuzz(mix, s, false)
			var ledger_faults: Array[String] = []
			for line: String in f.faults:
				if line.contains(" L1") or line.contains(" L2") or line.contains(" L3") or line.contains(" L4"):
					ledger_faults.append(line)
			assert_eq(ledger_faults, [] as Array[String], "%s seed %d" % [mix, s])
			assert_gt(f.completions.size(), 0, "%s seed %d finished patches" % [mix, s])
			assert_eq(f.cue_total, _worked(f), "%s seed %d one cue per worked patch" % [mix, s])
			f.crew.free()


func _worked(f: Fuzz) -> int:
	var n := 0
	for c: Dictionary in f.completions:
		if bool(c["worked"]):
			n += 1
	return n


## Painting over ground that is already clean finishes silently; touching a
## clean patch with new dirty paint merges them into one cue.
func test_touching_paint_merges_and_clean_paint_is_silent() -> void:
	var crew := _crew(false)
	var cues: Array[int] = []
	crew.area_finished.connect(func(n: int) -> void: cues.append(n))
	var a := _ring_cell(3)
	var nbs := _g.neighbors(a)
	var b: int = nbs[0]
	crew.cells.set_junk(a, 0.0)
	crew.set_zone_cell("clean", a, true)  # clean ground: no cue
	crew.set_zone_cell("clean", b, true)  # dirty and touching: one patch
	crew.spawn("scoopie", 3, Fuzz.HUB, Fuzz.HUB, "", "clean")
	var t := 0.0
	while t < 900.0 and crew.zones.get("clean", {}).size() > 0:
		crew.tick(0.25)
		t += 0.25
	assert_eq(cues, [2] as Array[int], "one cue for the merged two-tile patch")
	var crew2 := _crew(false)
	var cues2: Array[int] = []
	crew2.area_finished.connect(func(n: int) -> void: cues2.append(n))
	var c := _ring_cell(4)
	crew2.cells.set_junk(c, 0.0)
	crew2.set_zone_cell("clean", c, true)
	for i: int in 12:
		crew2.tick(0.25)
	assert_false(crew2.zones.has("clean"), "clean-only paint drops out")
	assert_eq(cues2, [] as Array[int], "no cue for paint over clean ground")


## Defect 1, minimal: one cleaner, a two-tile patch by the base and one tile
## far away painted together. The patch closes, the lone cleaner takes one
## local pickup, then its sweep ends inside _find_job: _assign_zones() pins it
## to the far tile with order() (claim + job), and claim_dirty() then gives it
## a new unpainted job over the top. The far tile stays claimed by a robot
## that is not going there: no robot will ever take it until a reload.
func _defect1(fixed: bool) -> Dictionary:
	var crew := _crew(fixed)
	var near: int = _g.cells_around(Fuzz.HUB, 1)[1]
	var near2: int = -1
	for nb: int in _g.neighbors(near):
		if nb != Fuzz.HUB:
			near2 = nb
			break
	var far := _ring_cell(7)
	for c: int in [near, near2, far]:
		crew.set_zone_cell("clean", c, true)
	var u := crew.spawn("scoopie", 3, Fuzz.HUB, Fuzz.HUB, "", "clean")
	var orphan_t := -1.0
	var t := 0.0
	while t < 2400.0 and crew.cells.is_dirty(far):
		crew.tick(0.25)
		t += 0.25
		if orphan_t < 0.0 and crew.is_claimed(far) and int(u["job"]) != far:
			orphan_t = t
	return {"orphan_t": orphan_t, "far_dirty": crew.cells.is_dirty(far), "t": t}


func test_defect1_far_tile_claimed_by_nobody_on_the_base() -> void:
	var r := _defect1(false)
	gut.p("[o041] base orphan at %.2f s, run ended %.0f s" % [float(r["orphan_t"]), float(r["t"])])
	assert_gt(float(r["orphan_t"]), 0.0, "the far tile is claimed while the cleaner works elsewhere")
	assert_true(bool(r["far_dirty"]), "and is never cleaned (40 min)")


func test_defect1_fixed_far_tile_is_served() -> void:
	var r := _defect1(true)
	gut.p("[o041] fixed: far tile cleaned by %.0f s" % float(r["t"]))
	assert_eq(float(r["orphan_t"]), -1.0, "no orphan claim")
	assert_false(bool(r["far_dirty"]), "the far tile is cleaned")
	assert_lt(float(r["t"]), 900.0)


## The same seeds that stranded a tile for the rest of the run on the base
## (fuzz seeds found by tools/opus/o041/measure.gd) finish with the fix and
## keep the ledger clean.
func test_fuzz_seeds_with_orphans_recover_with_the_fix() -> void:
	for pair: Array in [["edit", 27], ["reload", 23], ["paint", 22]]:
		var base := _fuzz(pair[0], pair[1], false)
		assert_gt(base.orphans, 0, "%s seed %d orphans on the base" % pair)
		base.crew.free()
		var fixed := _fuzz(pair[0], pair[1], true)
		assert_eq(fixed.orphans, 0, "%s seed %d no orphan with the fix" % pair)
		assert_eq(fixed.faults, [] as Array[String], "%s seed %d ledger clean, all paint served" % pair)
		fixed.crew.free()


## Defect 2: paint seed 32. On the base a Mk I cleaner sweeps unpainted ground
## beside a finished patch for over 20 minutes while painted orders stand open
## with nobody on them. With the 90 s bound no stroke waits that long for a
## spare cleaner.
func test_defect2_sweeper_bound() -> void:
	var base := _fuzz("paint", 32, false)
	assert_gt(base.max_starve, 1200.0, "an order starves while a cleaner sweeps")
	base.crew.free()
	var fixed := _fuzz("paint", 32, true)
	assert_lt(fixed.max_starve, 600.0)
	assert_eq(fixed.faults, [] as Array[String])
	fixed.crew.free()
