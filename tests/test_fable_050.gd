extends GutTest
## [F050] Skimmer and Dredger throughput against Haul Bug numbers on one shore, what a full
## shore looks like next to a shore the drivers cannot reach, and recovery from both.
## F050_REPORT=1 prints the ratio table (tools/fable/f050/throughput.sh).

const ShoreLab := preload("res://tools/fable/f050/shore_lab.gd")
const ShoreState := preload("res://systems/fable/f050/shore_state.gd")

var lab: ShoreLab


func before_each() -> void:
	lab = ShoreLab.new()
	lab.build()
	seed(50)


func after_each() -> void:
	lab.close()


func test_a_pond_shore_fills_reads_storage_full_and_is_cleared_by_hired_drivers() -> void:
	# Four Skimmers on a 50 m pond with trash that keeps coming, and no driver at all.
	lab.close()
	lab = ShoreLab.new()
	lab.build(true)
	lab.add("skimmer", 4)
	var early := lab.run(1800.0)
	assert_eq(str(early.last.state), ShoreState.NO_DRIVERS, "a pile with free slots is not a full shore")
	assert_eq(int(early.peak_stacked), 0)
	var full := lab.run(4200.0)
	assert_eq(str(full.last.state), ShoreState.STORAGE_FULL)
	assert_gt(int(full.last.stacked), 50, "bales now share spots at the net anchors")
	assert_gt(int(full.waiting_end), 450, "the waterfront held about 500 bales first")
	assert_eq(int(full.last.unreachable), 0, "every one of them lies where a driver could fetch it")
	assert_eq(float(full.no_path_s), 0.0)
	assert_almost_eq(float(full.pressed_per_min), float(early.pressed_per_min), 0.4, "a full shore does not slow the boats")
	gut.p("[f050] full shore: %s" % [full])
	# Recovery: hire four drivers. The boats keep pressing.
	lab.add("haulbug", 4)
	var pile := int(full.waiting_end)
	var first := lab.run(1800.0)
	assert_gt(float(first.hauled_per_min), float(first.pressed_per_min) * 1.5, "four drivers outrun four boats")
	assert_lt(int(first.waiting_end), pile - 150)
	assert_eq(float(first.no_path_s), 0.0, "never a driver without a route: storage, not a deadlock")
	var t := 1800.0
	var last := first
	while t < 14400.0 and int(last.last.stacked) > 0:
		last = lab.run(600.0)
		t += 600.0
	gut.p("[f050] shared spots gone %.0f s after hiring, %d bales still waiting, %.1f hauled a minute at the end" % [t, int(last.waiting_end), float(last.hauled_per_min)])
	assert_eq(int(last.last.stacked), 0, "no two bales share a spot any more")
	assert_true(str(last.last.state) in [ShoreState.OK, ShoreState.BACKLOG])
	var sum := lab.totals()
	assert_eq(int(sum.pressed), int(sum.hauled) + lab.crew.bales.size() + _aboard(), "every pressed bale is sold, aboard or waiting")


func test_a_shore_cut_off_from_the_scale_reads_cut_off_and_recovers_when_joined() -> void:
	# Fault injection, not something the game does by itself: a moat between the scale and
	# the lake shore appears after bales were pressed (what a wrong shore pick would look like).
	lab.add("skimmer", 2)
	lab.add("haulbug", 2)
	lab.run(300.0)
	var moat := PackedInt32Array()
	var grid := lab.crew.grid
	for c: int in grid.cells_within(grid.centers[ShoreLab.HOME], 600.0, ShoreLab.HOME):
		var p := lab.metres(grid.centers[c])
		var ring := maxf(absf(p.x - 200.0) - 120.0, absf(p.y) - 160.0)  # a band round lake and shore
		if ring > 0.0 and ring < 30.0 and lab.crew.cells.state[c] != 5:
			moat.append(c)
			lab.crew.cells.state[c] = 5
	lab.crew._forget_roads(ShoreLab.HOME)
	for u: Dictionary in lab.crew.units:
		if str(u["role"]) == "haul":
			lab.crew._drop_job(u)
			(u["carry"] as Array).clear()  # the injected moat strands whatever was mid-trip; not part of the claim
	for b: Dictionary in lab.crew.bales.duplicate():
		if lab.crew.cells.state[int(b["cell"])] == 5:
			lab.crew.bales.erase(b)
	var sold := float(lab.totals().hauled)
	var stranded: Array[int] = []
	for b: Dictionary in lab.crew.bales:
		if not lab.crew.can_haul(ShoreLab.HOME, int(b["cell"])):
			stranded.append(int(b["id"]))
	assert_gt(stranded.size(), 0, "bales pressed before the moat lie behind it")
	var cut := lab.run(600.0)
	assert_eq(str(cut.last.state), ShoreState.CUT_OFF)
	assert_eq(int(cut.last.unreachable), stranded.size(), "the stranded bales are still there, and only those")
	for id: int in stranded:
		assert_gte(lab.crew._bale_index(id), 0)
	# What the boats press meanwhile goes to land the drivers can reach (SphereCrew._shore_of
	# asks can_haul), so the base keeps earning: the stranded ones are the whole loss.
	assert_gt(float(lab.totals().hauled), sold, "new bales are put down on the scale's side and hauled")
	# (A driver the moat itself shut in reads "no path" now and then: part of the injection.)
	gut.p("[f050] cut off: %s" % [cut.last])
	for c: int in moat:
		lab.crew.cells.state[c] = 1
	lab.crew._forget_roads(ShoreLab.HOME)
	var joined := lab.run(900.0)
	for id: int in stranded:
		assert_eq(lab.crew._bale_index(id), -1, "joined again, the stranded bale %d is fetched" % id)
	assert_eq(int(joined.last.unreachable), 0)
	assert_ne(str(joined.last.state), ShoreState.CUT_OFF)


func _aboard() -> int:
	var n := 0
	for u: Dictionary in lab.crew.units:
		n += (u["carry"] as Array).size()
	return n


func test_report() -> void:
	if OS.get_environment("F050_REPORT") == "":
		pass_test("table off (F050_REPORT=1 prints it)")
		return
	print("[f050] boats x drivers | pressed/min hauled/min | waiting at end, peak, peak sharing a spot, first full at s | no-route s | samples by state")
	for water: String in ["lake", "pond"]:
		for boat: String in ["skimmer", "dredger"]:
			for boats: int in [2, 4]:
				for drivers: int in [0, 1, 2, 4]:
					lab.close()
					lab = ShoreLab.new()
					lab.build(water == "pond")
					seed(50)
					lab.add(boat, boats)
					lab.add("haulbug", drivers)
					var r := lab.run(1800.0)
					print("[f050] %s %d %s x %d haulbug | %.2f %.2f | %d %d %d %.0f | %.0f | %s" % [water, boats, boat, drivers, r.pressed_per_min, r.hauled_per_min,
						r.waiting_end, r.peak_waiting, r.peak_stacked, r.first_full_s, r.no_path_s, r.states])
					if drivers == 0:
						lab.add("haulbug", 4)
						var rec := lab.run(1800.0)
						print("[f050] %s %d %s, then 4 haulbug hired | %.2f %.2f | %d %d %d %.0f | %.0f | %s" % [water, boats, boat, rec.pressed_per_min, rec.hauled_per_min,
							rec.waiting_end, rec.peak_waiting, rec.peak_stacked, rec.first_full_s, rec.no_path_s, rec.states])
	pass_test("table printed")
