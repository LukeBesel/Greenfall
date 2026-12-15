extends GutTest
## F125: a section whose last pieces are too heavy for whoever is working it. Real ground, the
## game's SphereField pieces and Pace rules. Lumi works alone at a given Lift Strength; a robot,
## where one can get to, takes any piece (OrbitCrews.work_cell's steps).

const World := preload("res://systems/fable/f121/real_world.gd")
const Audit := preload("res://systems/fable/f125/lift_audit.gd")
const Oracle := preload("res://systems/fable/f124/shore_oracle.gd")

var _w: World
var _f: SphereField
var _near := PackedInt32Array()  # West Bank hexes within 110 m of the pad, nearest first
var _east := PackedInt32Array()  # 30 East Bank hexes


func before_each() -> void:
	_w = World.build(self, true)
	_f = _w.globe.field
	var pad: int = int(_w.sm.sites[0]["cell"])
	var rows: Array = []
	for h: int in _w.town.west_cells:
		var d: float = _f.grid.distance_m(h, pad)
		if d <= 110.0:
			rows.append([d, h])
	rows.sort()
	_near = PackedInt32Array()
	for r: Array in rows:
		_near.append(int(r[1]))
	_east = _w.town.east_cells.slice(0, 30)


func after_each() -> void:
	_w.free_all()


func _bank(key: String) -> Vector2i:
	_w.town._measure_bank(key, _w.town.west_cells if key == "west" else _w.town.east_cells)
	return _w.town.totals[key]


## Lumi follows the fallback until it stops offering a hex. Returns the last answer.
func _lumi_works(order: PackedInt32Array, lift: int, crew_reaches: Callable) -> Dictionary:
	var guard := 0
	while guard < order.size() + 5:
		guard += 1
		var job := Audit.fallback(_f, order, lift, crew_reaches)
		if job.job != Audit.HEX:
			return job
		Audit.solo_clean(_f, int(job.hex), lift)
		_w.globe.write_cell(int(job.hex))
	return {"job": "loop"}


## A robot finishes a hex the way OrbitCrews.work_cell does for a laid-out tile.
func _robot_cleans(h: int) -> void:
	_f.reduce_to(h, 0.0)
	_w.globe.write_cell(h)
	if _f.hex_clean[h] == 0:
		_f.hex_clean[h] = 1
		_f.cleaned_count += 1
	if _f.cells.state[h] == 0:
		_f.cells.set_state(h, 1)


func test_lumi_alone_at_lift_0_and_1_stops_short_and_is_told_what_is_needed() -> void:
	for lift: int in [0, 1]:
		if lift == 1:
			_w.free_all()
			before_each()
		var none := func(_h: int) -> bool: return false
		var last := _lumi_works(_near, lift, none)
		var done := 0
		var stuck := 0
		var near_line := 0
		for h: int in _near:
			if _f.is_clean(h):
				done += 1
			elif Audit.stuck(_f, h, lift):
				stuck += 1
				if _f.removed_fraction(h) >= 0.9:
					near_line += 1
		gut.p("[f125] Lift %d alone, %d West Bank hexes within 110 m: %d finished, %d stuck (%d of them at 90%% or more); next job: %s" % [lift, _near.size(), done, stuck, near_line, last])
		assert_eq(done + stuck, _near.size(), "every hex is finished or truly stuck, none in between")
		assert_eq(done, 33, "only the start area's hexes can be finished without Lift II or a robot")
		assert_eq(str(last.job), Audit.LIFT)
		assert_eq(int(last.level), Pace.SIZE_LARGE, "Lift I finishes no hex that Lift 0 cannot: the answer is Lift II")
		assert_eq(int(last.left), stuck)
		# No false credit: the section counts exactly the finished hexes, and none of them holds trash.
		assert_eq(_bank("west").x, done)
		assert_eq(Oracle.census(_f, _near).false_green, 0)
		for h: int in _near:
			if not _f.is_clean(h):
				assert_true(_f.cells.is_dirty(h), "a stuck hex stays dirty in every count")
				assert_lt(_f.removed_fraction(h), _f.clean_threshold)


func test_a_robot_that_can_reach_is_the_fallback_and_finishes_the_section() -> void:
	var all := func(_h: int) -> bool: return true
	var last := _lumi_works(_near, 0, all)
	assert_eq(str(last.job), Audit.CREW)
	var hexes: PackedInt32Array = last.hexes
	assert_eq(hexes.size(), _near.size() - 33)
	var before := _bank("west").x
	for h: int in hexes:
		assert_false(_f.is_clean(h), "the fallback itself gave no credit")
	assert_eq(before, 33)
	for h: int in hexes:
		_robot_cleans(h)
	assert_eq(_bank("west").x, _near.size())
	assert_eq(str(Audit.fallback(_f, _near, 0, all).job), Audit.DONE)
	assert_eq(Oracle.census(_f, _near).false_green, 0)


func test_east_bank_before_the_bridge_names_lift_not_the_crew() -> void:
	# Robots cannot cross yet: for the East Bank the crew is no fallback.
	var town := {"bridge_fixed": false}  # a Dictionary: a lambda copies a plain bool
	var crew := func(_h: int) -> bool: return bool(town.bridge_fixed)
	var last := _lumi_works(_east, 0, crew)
	assert_eq(str(last.job), Audit.LIFT)
	assert_eq(int(last.level), Pace.SIZE_LARGE)
	assert_eq(_bank("east").x, 0, "nothing on the East Bank can be finished at Lift 0")
	town.bridge_fixed = true
	var after: Dictionary = Audit.fallback(_f, _east, 0, crew)
	assert_eq(str(after.job), Audit.CREW, "once the bridge is repaired the crew is the job")
	assert_eq((after.hexes as PackedInt32Array).size(), _east.size())


func test_leftover_rule_gives_no_credit_for_a_heavy_piece_in_the_open() -> void:
	# The game's leftover rule flips a hex 80% cleaned whose last pieces cannot be found. A heavy
	# piece in plain sight can be found: it must keep the hex dirty. Lift I leaves hexes at 90%+.
	_f.leftover_from = StartArea.leftover_from()
	_f.leftover_check = func(_pid: int) -> bool: return true  # every piece left is findable
	var tried := 0
	var high := 0
	for h: int in _w.town.west_cells:
		if tried >= 400:
			break
		tried += 1
		var r := Audit.solo_clean(_f, h, 1)
		if not bool(r.clean) and float(r.removed) >= _f.leftover_from:
			high += 1
			assert_false(_f._leftover_flip(h), "hex %d at %.0f%% keeps its heavy piece and stays dirty" % [h, float(r.removed) * 100.0])
			assert_true(Audit.stuck(_f, h, 1))
			assert_eq(Audit.need(_f, h, 1), Pace.SIZE_LARGE)
	gut.p("[f125] Lift I on 400 West Bank hexes: %d stop between 80%% and 95%% with only heavy pieces left; none is given credit" % high)
	assert_gt(high, 0)


## Follow-up (Lucas, 15 Dec: "Lift I should finish some"). A ring out to 80 m with nothing larger
## than medium: Lift I finishes the ring, Lift 0 gains nothing, and Lumi alone still stays under
## the 100 West Bank blocks the crossing asks for, so the first robot is still needed.
func test_a_medium_ring_to_80_m_gives_lift_one_48_hexes_and_lift_zero_none() -> void:
	const Band := preload("res://systems/fable/f125/lift_band.gd")
	var pad: int = int(_w.sm.sites[0]["cell"])
	var ring := Band.cells(_f, pad)
	assert_eq(ring.size(), 48)
	for h: int in ring:
		assert_false(_f.small_only.has(h), "the start area keeps its own rule")
	assert_gt(Band.apply(_f, ring), 0)
	var lift0 := 0
	for h: int in _near:
		if _f.materialized[h] == 0:
			_f.materialize(h)  # a hex that is not laid out has no pieces to weigh yet
		if Pace.hex_clearable(_f, h, 0):
			lift0 += 1
	assert_eq(lift0, 33, "Lift 0 finishes what it finished before")
	var lift1 := 0
	for h: int in _near:
		var was_ring := ring.has(h)
		var done := bool(Audit.solo_clean(_f, h, 1).clean)
		if done:
			lift1 += 1
		elif was_ring:
			fail_test("ring hex %d did not finish at Lift I" % h)
		if done and not was_ring:
			assert_true(_f.small_only.has(h), "outside the ring only the start area finishes")
	assert_eq(lift1, 81, "33 at the start and 48 in the ring")
	assert_lt(lift1, 100, "under the crossing's 100 West Bank blocks")
