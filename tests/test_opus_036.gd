extends GutTest
## O036 (docs/opus/O036.md): "Lift I clears all junk within 80 m of the start pad".
## The real-game evidence is tools/opus/o036/probe.gd (boots the shipped game). These tests pin the
## rule on the production SphereField with a small globe: cells outside SphereField.small_only lay
## tyres, TVs and fridges (over Lift I), and the start area's data must declare a Lift I ring of at
## least 80 m. On base 6762a034 the data test fails (no ring) and the ring test is pending (no
## SphereField.lift1_only); with the O036.md diff both pass.

const SEED: int = 36036


func _field(seed: int) -> SphereField:
	var g := SphereGrid.new()
	g.generate(4)
	g.radius_m = SphereGrid.radius_for(4, 10.0)
	var t := SphereTerrain.new(g, seed)
	var cells := SphereCells.new(g.cell_count())
	return SphereField.new(g, t, cells, seed)


func _large_in(f: SphereField, c: int) -> int:
	var n: int = 0
	for pid: int in f.materialize(c):
		if f.piece_alive[pid] == 1 and not Pace.can_lift(f, pid, Pace.SIZE_MEDIUM):
			n += 1
	return n


func test_unrestricted_cells_lay_junk_over_lift_i() -> void:
	# The base condition the probe meets 43.8-80 m from the Verdance pad: a normal land cell.
	var f := _field(SEED)
	var large: int = 0
	var land: int = 0
	for c: int in range(0, 400, 7):
		if f.is_water(c) or f.hex_hub[c] != 0:
			continue
		land += 1
		large += _large_in(f, c)
	gut.p("land cells %d, pieces over Lift I %d" % [land, large])
	assert_gt(land, 20)
	assert_gt(large, 0, "ordinary cells hold tyres/TVs/fridges: the start pad needs its own ring")


func test_small_only_cells_lay_nothing_over_lift_0() -> void:
	var f := _field(SEED)
	for c: int in range(0, 400, 7):
		f.small_only[c] = true
	for c: int in range(0, 400, 7):
		if f.is_water(c) or f.hex_hub[c] != 0:
			continue
		for pid: int in f.materialize(c):
			assert_true(Pace.can_lift(f, pid, Pace.SIZE_SMALL), "small_only: piece %d (%s) liftable at Lift 0" % [pid, f.piece_model[pid]])


func test_start_area_declares_a_lift_i_ring_of_80_m() -> void:
	var r: float = float(StartArea.cfg().get("lift1_radius_m", 0.0))
	assert_gte(r, 80.0, "data/start_area.json lift1_radius_m (base: absent, so only the 50 m small_only ring exists)")


func test_lift_i_ring_lays_nothing_over_lift_i_across_seeds() -> void:
	var probe := _field(SEED)
	if not ("lift1_only" in probe):
		pending("SphereField.lift1_only is the O036 diff (absent on base 6762a034)")
		return
	var checked: int = 0
	for s: int in 6:
		var f := _field(SEED + s)
		for c: int in range(0, 400, 7):
			f.set("lift1_only", (f.get("lift1_only") as Dictionary).merged({c: true}))
		for c: int in range(0, 400, 7):
			if f.is_water(c) or f.hex_hub[c] != 0:
				continue
			assert_eq(_large_in(f, c), 0, "seed %d cell %d: nothing over Lift I" % [SEED + s, c])
			checked += 1
	assert_gt(checked, 100)
