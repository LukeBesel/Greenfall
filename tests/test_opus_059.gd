extends GutTest
## O059: navigation and rewards at 15, 30, 60 and 120 physics/frame samples.
## Lumi's real SphereMotor and a real SphereCrew are stepped by hand at a fixed
## delta. 1/120 s is the live game at 1x; 1/60, 1/30 and 1/15 s are the deltas
## a --time-scale=2 / 4 / 8 run (autoplay, soaks, BALANCE.md) feeds the same
## code. See docs/opus/O059.md.
const Motor := preload("res://tools/opus/o059/motor_rates.gd")
const Crew := preload("res://tools/opus/o059/crew_rates.gd")
const RATES: Array[float] = [15.0, 30.0, 60.0, 120.0]


func _hop_peaks(fixed: bool) -> Dictionary:
	var m := Motor.new()
	m.open(self, 1840.0, fixed)
	var out := {}
	for hz: float in RATES:
		out[hz] = m.hop(1.0 / hz, 1.0, false)
	m.close()
	return out


## Defect: the hop's top falls with the step (explicit gravity before the move).
func test_hop_peak_base_depends_on_rate() -> void:
	var p := _hop_peaks(false)
	assert_almost_eq(float(p[120.0]["peak"]), 0.578, 0.003, "120 Hz: the game's hop")
	assert_almost_eq(float(p[60.0]["peak"]), 0.554, 0.004, "60 Hz")
	assert_almost_eq(float(p[30.0]["peak"]), 0.512, 0.004, "30 Hz")
	assert_almost_eq(float(p[15.0]["peak"]), 0.430, 0.004, "15 Hz (--time-scale=8): 15 cm lower")


func test_hop_peak_fixed_is_rate_free_and_live_unchanged() -> void:
	var base := _hop_peaks(false)
	var p := _hop_peaks(true)
	for hz: float in RATES:
		assert_almost_eq(float(p[hz]["peak"]), float(base[120.0]["peak"]), 0.002, "fixed hop at %d Hz" % int(hz))
		assert_almost_eq(float(p[hz]["air_s"]), float(base[120.0]["air_s"]), 0.001, "fixed air time at %d Hz" % int(hz))
	assert_eq(float(p[120.0]["peak"]), float(base[120.0]["peak"]), "120 Hz bit-identical")
	assert_eq(float(p[120.0]["run_m"]), float(base[120.0]["run_m"]), "120 Hz bit-identical")


func _crate(m: Motor, h: float, hz: float) -> bool:
	for i: int in 9:
		if m.crate_hop(1.0 / hz, 0.4 + 0.15 * i)["on_top"]:
			return true
	return false


## The arrival decision: can a held hop with any of 9 timings get him onto a crate?
func test_crate_reach_decision() -> void:
	var expect := {  # height: [base 15, 30, 60, 120]
		0.65: [true, true, true, true],
		0.75: [false, true, true, true],
		0.80: [false, false, true, true],
		0.85: [false, false, false, false],
	}
	for fixed: bool in [false, true]:
		var m := Motor.new()
		m.open(self, 1840.0, fixed)
		for h: float in expect:
			m.add_crate(h)
			await get_tree().physics_frame
			await get_tree().physics_frame
			for i: int in RATES.size():
				var want: bool = expect[h][i] if not fixed else bool(expect[h][3])
				assert_eq(_crate(m, h, RATES[i]), want, "%s crate %.2f m at %d Hz" % ["fixed" if fixed else "base", h, int(RATES[i])])
		m.close()


## Defect (minor): the boost's hover spring is unstable at 15 Hz (Lumi bobs ~0.3 m).
func test_boost_hover_spring() -> void:
	for fixed: bool in [false, true]:
		var m := Motor.new()
		m.open(self, 1840.0, fixed)
		var r15 := m.reach(300.0, 1.0, 1.0 / 15.0, true)
		var r120 := m.reach(300.0, 1.0, 1.0 / 120.0, true)
		assert_lt(float(r120["ride_err"]), 0.06, "120 Hz boost rides steady")
		if fixed:
			assert_lt(float(r15["ride_err"]), 0.06, "fixed 15 Hz rides steady")
		else:
			assert_gt(float(r15["ride_err"]), 0.2, "base 15 Hz bobs")
		assert_almost_eq(float(r15["t"]), float(r120["t"]), 0.1, "boosted 300 m: same arrival")
		m.close()


## No defect: walking and boosted arrival times agree within a step or two.
func test_walk_arrival_rate_free() -> void:
	var m := Motor.new()
	m.open(self)
	for d: float in [10.0, 60.0, 300.0]:
		for boost: bool in [false, true]:
			var ref := m.reach(d, 1.0, 1.0 / 120.0, boost)
			for hz: float in RATES:
				var r := m.reach(d, 1.0, 1.0 / hz, boost)
				assert_true(r["ok"], "reached %d m at %d Hz" % [int(d), int(hz)])
				assert_almost_eq(float(r["t"]), float(ref["t"]), 2.0 / hz + 0.05, "%d m boost=%s at %d Hz" % [int(d), boost, int(hz)])
				assert_eq(int(r["air_ticks"]), 0, "never airborne")
	m.close()


func _crew(near: bool, secs: float, s: int, hz: float) -> Dictionary:
	var g := Crew.new_grid()
	var c := Crew.new()
	c.build(self, g, s, [["scoopie", 1], ["multibot", 0], ["scoopie", 3]], 1, near)
	var out := c.run(secs, 1.0 / hz)
	c.close()
	return out


## No defect: crew rewards and job arrivals do not depend on the frame rate.
func test_crew_far_rate_free() -> void:
	for s: int in [1, 3]:
		var ref := _crew(false, 600.0, s, 120.0)
		for hz: float in RATES:
			var r := _crew(false, 600.0, s, hz)
			assert_eq(int(r["cleaned"]), int(ref["cleaned"]), "far seed %d %d Hz cleaned" % [s, int(hz)])
			assert_almost_eq(float(r["arrivals"]), float(ref["arrivals"]), 1.0, "far seed %d %d Hz arrivals" % [s, int(hz)])
			assert_almost_eq(float(r["junk"]), float(ref["junk"]), float(ref["junk"]) * 0.005, "far seed %d %d Hz junk" % [s, int(hz)])
			assert_almost_eq(float(r["value"]), float(ref["value"]), float(ref["value"]) * 0.01, "far seed %d %d Hz bale value" % [s, int(hz)])


func test_crew_near_rate_free() -> void:
	var ref := _crew(true, 300.0, 5, 120.0)
	assert_gt(int(ref["near"]), 0, "robots are real SphereBots")
	for hz: float in [15.0, 30.0]:
		var r := _crew(true, 300.0, 5, hz)
		assert_almost_eq(float(r["cleaned"]), float(ref["cleaned"]), 1.0, "near %d Hz cleaned" % int(hz))
		assert_almost_eq(float(r["junk"]), float(ref["junk"]), float(ref["junk"]) * 0.01, "near %d Hz junk" % int(hz))
		assert_eq(float(r["stall_s"]), 0.0, "no stalls")
