extends GutTest
## O164 · Alternating 30 and 120 Hz build updates across many pause cycles.
##
## Prior: tests/test_bot_fabricator.gd test_assembly_deadlines (F239) pins FIXED rates 1-120 Hz for
## the Fabricator and the Bay clock; opus/O105-6762a034 (7544bb2f) measured 60 s on real frames with
## pause/launch/loading. New boundary: rates that switch every frame or every segment (30 <-> 120 Hz),
## interleaved with thousands of pause, launch and loading cycles, several Bays started on different
## frames, and the Fabricator line on the same frames. Expected values are computed in exact integer
## ticks of 1/120 s (a 30 Hz frame = 4 ticks), independent of the float arithmetic under test.
##
## Real production calls: SphereFleet._process (its Loader/launching gate) -> advance_orders,
## start_order is replaced by writing the same order dict (no crew needed for the clock),
## BotFabricator._process (same gate) -> tick -> _tick_line / _pay_robot, EventBus.toast.
## Pause = the tree does not call _process (as get_tree().paused does for both nodes).

const SEEDS: Array[int] = [164, 1640, 30120, 31337, 4242, 777, 9001, 65537, 12, 120]
const UNITS_PER_S := 120
const BAY_UNITS := 60 * UNITS_PER_S

var _old: Array = []


class World extends Node3D:
	var launching := false


func before_each() -> void:
	if _old.is_empty():
		_old = [GameState.flags.duplicate(true), GameState.currencies.duplicate(), PlanetCfg.current, Loader.active, GameState.stats.duplicate(true)]
	PlanetCfg.current = "verdance"
	GameState.flags.erase("fabricator")
	GameState.flags.erase("bay_orders_verdance")
	GameState.flags["research"] = {"done": [Research.robot_requirement("scoopie")]}
	GameState.currencies["cubes"] = BigNum.from_float(1.0e9)
	GameState.currencies["parts"] = BigNum.from_float(1.0e8)


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.currencies = _old[1]
	PlanetCfg.current = _old[2]
	Loader.active = _old[3]
	GameState.stats = _old[4]
	_old = []


func _fleet(w: World) -> SphereFleet:
	var f := SphereFleet.new()
	f.world = w
	f.crew = autofree(SphereCrew.new())  # the clock only checks that a crew exists
	w.add_child(f)
	f.set_process(false)
	return f


func _fab(w: World, workers: Array) -> BotFabricator:
	var f := BotFabricator.new()
	f.name = "BotFabricator"
	w.add_child(f)
	f.set_process(false)
	f.world = w
	f.planet_id = "verdance"
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["paused"] = false
	st["mix"] = {"scoopie": 1}
	f.cap = 1 << 20
	f.count_fn = func() -> int: return workers.size()
	f.spawn_fn = func(id: String, _tier: int) -> bool:
		workers.append(id)
		return true
	return f


## One frame: kind 0 = 30 Hz, 1 = 120 Hz; gate 0 = running, 1 = paused (no call),
## 2 = launching, 3 = Loader.active.
func _frame(w: World, fleet: SphereFleet, fab: BotFabricator, hz120: bool, gate: int) -> int:
	var dt := 1.0 / 120.0 if hz120 else 1.0 / 30.0
	w.launching = gate == 2
	Loader.active = gate == 3
	if gate == 1:
		return 0
	fleet._process(dt)
	fab._process(dt)
	if gate != 0:
		return 0
	return 1 if hz120 else 4


func _run(seed_v: int, mode: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var w := World.new()
	add_child_autofree(w)
	var fleet := _fleet(w)
	var workers: Array = []
	var fab := _fab(w, workers)
	var bays := ["0", "1", "2"]
	var start_units := {}  # bay -> active units at start
	var expected_frame := {}
	var actual_frame := {}
	var toasts := {}
	var units := 0  # exact running clock, 1/120 s ticks, active frames only
	var on_toast := func(text: String, _kind: String) -> void:
		for b: String in bays:
			if text.find("ready!") >= 0:
				toasts[text] = int(toasts.get(text, 0)) + 1
				return
	EventBus.toast.connect(on_toast)
	var fab_pay_units := -1
	var fab_expected := -1
	var fab_deliveries: Array = []  # [frame, expected frame]
	var frame := 0
	var pauses := 0
	var segments := 0
	var hz_switches := 0
	var last_hz := false
	var seg_left := 0
	var seg_gate := 0
	var seg_mode := 0
	var started := 0
	var ready_count := {}
	var max_late := 0
	var max_early := 0
	while frame < 400000 and (started < 9 or actual_frame.size() < started):
		# Start a Bay order between frames (a press), at most one open order per Bay.
		if started < 9 and rng.randf() < 0.004:
			var b: String = bays[rng.randi_range(0, 2)]
			var orders := fleet.bay_orders()
			if not orders.has(b):
				orders[b] = {"type": "scoopie", "paid": {"cubes": 1.0, "parts": 1.0}, "left": SphereFleet.ASSEMBLY_SECONDS}
				GameState.flags["bay_orders_verdance"] = orders
				start_units["%s#%d" % [b, started]] = units
				orders[b]["tag"] = "%s#%d" % [b, started]
				started += 1
		if seg_left <= 0:
			segments += 1
			seg_left = rng.randi_range(1, 240)
			var g := rng.randf()
			seg_gate = 0 if g < 0.6 else (1 if g < 0.8 else (2 if g < 0.9 else 3))
			if seg_gate != 0:
				pauses += 1
				seg_left = rng.randi_range(1, 90)
			seg_mode = rng.randi_range(0, 2) if mode == "mixed" else 2
		var hz120: bool = (seg_mode == 1) if seg_mode < 2 else (frame % 2 == 0)
		if hz120 != last_hz:
			hz_switches += 1
		last_hz = hz120
		var st := BotFabricator.state("verdance")
		var had_cur := str(st.get("cur", "")) != ""
		var made0 := workers.size()
		var before := units
		var add := _frame(w, fleet, fab, hz120, seg_gate)
		units += add
		seg_left -= 1
		frame += 1
		# Fabricator: payment frame counts toward the build (F239 convention).
		if not had_cur and str(st.get("cur", "")) != "" and fab_pay_units < 0:
			fab_pay_units = before
			fab_expected = -1
		if fab_pay_units >= 0 and add > 0 and fab_expected < 0 and units - fab_pay_units >= roundi(fab.build_seconds() * UNITS_PER_S):
			fab_expected = frame
		if workers.size() > made0:
			fab_deliveries.append([frame, fab_expected])
			fab_pay_units = -1
			fab_expected = -1
			# A delivery frame may also pay the next order (next frame's tick in production).
		# Bays.
		for b: String in bays:
			var o: Dictionary = fleet.bay_orders().get(b, {})
			if o.is_empty():
				continue
			var tag: String = o.tag
			if not expected_frame.has(tag) and add > 0 and units - int(start_units[tag]) >= BAY_UNITS:
				expected_frame[tag] = frame
			if float(o.left) == 0.0 and not actual_frame.has(tag):
				actual_frame[tag] = frame
				ready_count[tag] = 1
				# Release it after a random wait (manual) so the Bay can take another order.
			if float(o.left) == 0.0 and rng.randf() < 0.02:
				fleet.bay_orders().erase(b)
	EventBus.toast.disconnect(on_toast)
	Loader.active = false
	var res := {"frames": frame, "segments": segments, "pause_cycles": pauses, "hz_switches": hz_switches,
		"bay_orders": started, "bay_on_time": 0, "bay_late": 0, "bay_early": 0, "fab_deliveries": fab_deliveries.size(),
		"fab_on_time": 0, "fab_off": 0, "ready_toasts": 0}
	for tag: String in actual_frame:
		var d := int(actual_frame[tag]) - int(expected_frame.get(tag, -1))
		if not expected_frame.has(tag):
			res.bay_early += 1
			fail_test("seed %d %s: Bay %s ready before 60 s of active time" % [seed_v, mode, tag])
		elif d == 0:
			res.bay_on_time += 1
		elif d > 0:
			res.bay_late += 1
			fail_test("seed %d %s: Bay %s ready %d frames late" % [seed_v, mode, tag, d])
		else:
			res.bay_early += 1
	for t: String in toasts:
		res.ready_toasts += int(toasts[t])
	for pair: Array in fab_deliveries:
		if int(pair[0]) == int(pair[1]):
			res.fab_on_time += 1
		else:
			res.fab_off += 1
			fail_test("seed %d %s: Fabricator delivered on frame %d, expected %d" % [seed_v, mode, pair[0], pair[1]])
	return res


func test_alternating_rates_and_pause_cycles_finish_on_the_exact_frame() -> void:
	var tot := {}
	for mode: String in ["alternate", "mixed"]:
		for sd: int in SEEDS:
			before_each()
			var r := _run(sd, mode)
			gut.p("O164 %s seed %d: %s" % [mode, sd, r])
			assert_eq(r.bay_late + r.bay_early, 0)
			assert_eq(r.fab_off, 0)
			assert_eq(r.ready_toasts, r.bay_on_time + r.bay_late + r.bay_early, "one ready toast per order")
			for k: String in r:
				tot[k] = int(tot.get(k, 0)) + int(r[k])
			after_each()
	gut.p("O164 totals: %s" % tot)
	assert_gt(int(tot.pause_cycles), 1000)
	assert_gt(int(tot.fab_deliveries), 10)
	before_each()


## Float drift probe: the worst remainder the Bay clock can carry at its deadline when rates switch.
## 60 s built from n frames of 1/30 and m of 1/120 in every interleaving class tested.
func test_float_remainder_at_the_deadline_is_snapped_not_carried() -> void:
	var fleet := _fleet(autofree(World.new()) as World)
	var worst := 0.0
	var patterns := 0
	for split: int in range(0, 1801, 60):  # split 30 Hz frames, rest 120 Hz
		for order_kind: int in 3:
			var dts: Array[float] = []
			for k: int in split:
				dts.append(1.0 / 30.0)
			for k: int in (7200 - split * 4):
				dts.append(1.0 / 120.0)
			if order_kind == 1:
				dts.reverse()
			elif order_kind == 2:
				var rng := RandomNumberGenerator.new()
				rng.seed = split
				for i: int in range(dts.size() - 1, 0, -1):
					var j := rng.randi_range(0, i)
					var t := dts[i]
					dts[i] = dts[j]
					dts[j] = t
			var o := {"type": "scoopie", "left": 60.0}
			GameState.flags["bay_orders_verdance"] = {"0": o}
			for i: int in dts.size() - 1:
				fleet.advance_orders(dts[i])
			worst = maxf(worst, absf(float(o.left) - dts[-1]))
			assert_gt(float(o.left), 0.0, "split %d kind %d: not ready one frame early" % [split, order_kind])
			fleet.advance_orders(dts[-1])
			assert_eq(float(o.left), 0.0, "split %d kind %d: ready on the last frame" % [split, order_kind])
			patterns += 1
	gut.p("O164 remainder probe: %d patterns, worst |left - last dt| before the last frame = %s s" % [patterns, String.num_scientific(worst)])
	assert_lt(worst, 1.0e-8, "the drift stays under the 1e-8 snap")
