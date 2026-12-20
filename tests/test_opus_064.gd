extends GutTest
## O064 · Rime arrival with the minimum kit: the cold can never take away the way to shelter.
## Production ThermalControl (systems/thermal_control.gd) configured from data/planets.json "rime"
## climate, no Heater (resistance 0). Exhaustive sweep of sky inputs; plus tripwires on the two facts
## the proof rests on: the thermostat only gates the boost (player/patch.gd) and the arrival kit can buy
## a Heater. Live-globe evidence: tools/opus/o064/rime_probe.gd.

const ControlUnit = preload("res://systems/thermal_control.gd")
const DT := 1.0 / 30.0


func _rime() -> RefCounted:
	var t: RefCounted = ControlUnit.new()
	t.configure("rime", {})
	return t


## Runs `seconds` of exposure; returns [resets, seconds with boost refused, first reset time].
func _expose(t: RefCounted, seconds: float, boosting: bool, working: bool, day: float, rain: float, snow: float,
		shelter := false, clean := false, resistance := 0.0) -> Array:
	var resets := 0
	var refused := 0.0
	var first := -1.0
	var was := false
	for k: int in int(seconds / DT):
		t.advance(DT, boosting, working, day, rain, snow, shelter, clean, resistance)
		if t.reset_left > 0.0:
			refused += DT
			if not was:
				resets += 1
				if first < 0.0:
					first = k * DT
		was = t.reset_left > 0.0
	return [resets, refused, first]


func test_rime_climate_is_the_heater_case() -> void:
	var t := _rime()
	assert_eq(t.module, "heater")
	assert_true(t.cold)
	assert_almost_eq(t._seconds, 50.0, 1e-6, "exposure_s from data/planets.json")


## Boosting always warms on Rime: over every daylight, snow and rain, from any starting load, a held
## boost never triggers the reset. So the only thing the cold can take (the boost) is never lost
## while it is being used, and it is back within RESET_S of letting go.
func test_a_held_boost_never_freezes_in_any_weather() -> void:
	var cases := 0
	for day: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		for snow: float in [0.0, 0.5, 1.0]:
			for rain: float in [0.0, 1.0]:
				for load0: float in [0.0, 0.5, 0.95]:
					var t := _rime()
					t.load_fraction = load0
					var r := _expose(t, 300.0, true, false, day, rain, snow)
					assert_eq(r[0], 0, "boost at day %.2f snow %.1f rain %.0f load %.2f froze" % [day, snow, rain, load0])
					assert_true(t.load_fraction <= load0 + 1e-6, "boost does not add frost")
					cases += 1
	assert_eq(cases, 90)


## Worst case (night, whiteout, standing still or scooping): first reset no sooner than the data's
## exposure, each reset exactly RESET_S, boost refused at most RESET_S / (RESET_S + refill) of the time.
func test_worst_case_only_interrupts_the_boost_for_bounded_spells() -> void:
	var idle := _expose(_rime(), 600.0, false, false, 0.0, 0.0, 1.0)
	gut.p("[o064] idle night whiteout 600 s: resets %d, refused %.1f s, first %.1f s" % idle)
	assert_almost_eq(float(idle[2]), 50.0, 0.1, "first reset at exposure_s")
	var refill := (1.0 - ControlUnit.SAFE) * 50.0  # from SAFE back to full at the worst rate
	assert_true(float(idle[1]) / 600.0 <= ControlUnit.RESET_S / (ControlUnit.RESET_S + refill) + 0.02,
		"boost refused %.1f%% of the time" % (100.0 * float(idle[1]) / 600.0))
	var work := _expose(_rime(), 600.0, false, true, 0.0, 0.0, 1.0)
	gut.p("[o064] working night whiteout 600 s: resets %d, refused %.1f s, first %.1f s" % work)
	assert_gt(float(work[2]), float(idle[2]), "scooping warms a little")
	var t := _rime()
	t.load_fraction = 1.0
	t.advance(DT, false, false, 0.0, 0.0, 1.0, false, false, 0.0)
	assert_eq(t.reset_left, ControlUnit.RESET_S)
	var s := 0.0
	while t.reset_left > 0.0:
		t.advance(DT, false, false, 0.0, 0.0, 1.0, false, false, 0.0)
		s += DT
	assert_almost_eq(s, ControlUnit.RESET_S, 2 * DT)
	assert_almost_eq(t.load_fraction, ControlUnit.SAFE, 1e-6)


func test_shelter_and_clean_ground_always_cool() -> void:
	for snow: float in [0.0, 1.0]:
		for where: String in ["shelter", "clean"]:
			var t := _rime()
			t.load_fraction = 0.9
			_expose(t, 5.0, false, true, 0.0, 0.0, snow, where == "shelter", where == "clean")
			assert_lt(t.load_fraction, 0.9, "%s cools in snow %.1f" % [where, snow])
	var t2 := _rime()
	t2.load_fraction = 1.0
	t2.advance(DT, false, false, 0.0, 0.0, 1.0, false, false, 0.0)
	var s := 0.0
	while t2.reset_left > 0.0:
		t2.advance(DT, false, false, 0.0, 0.0, 1.0, true, false, 0.0)
		s += DT
	assert_almost_eq(s, ControlUnit.RESET_S / 3.0, 2 * DT, "a reset in shelter clears three times faster")


func test_saved_state_cannot_lock_the_boost() -> void:
	var t: RefCounted = ControlUnit.new()
	t.configure("rime", {"planet": "rime", "load": 50.0, "reset": 9999.0})
	assert_eq(t.load_fraction, 1.0)
	assert_eq(t.reset_left, ControlUnit.RESET_S, "a saved reset is clamped")
	t.configure("rime", {"planet": "ochre", "load": 1.0, "reset": 7.0})
	assert_eq(t.reset_left, 0.0, "another planet's state is not carried")


## Tripwire: the only use of the thermostat's answer in the player is to AND the boost. If walking,
## jumping, scooping or hovering ever read it, this proof no longer holds.
func test_patch_only_gates_the_boost() -> void:
	var src := FileAccess.get_file_as_string("res://player/patch.gd")
	assert_eq(src.count("thermal.tick("), 1)
	assert_string_contains(src, "var ready := thermal.tick(")
	assert_string_contains(src, "boost = boost and ready")
	var after := src.substr(src.find("var ready := thermal.tick("))
	after = after.substr(0, after.find("\nfunc "))
	assert_eq(after.count("ready"), 2, "ready is read once, for the boost")
	# The motor refuses steep uphill whatever the boost (no climbing walls).
	var motor := FileAccess.get_file_as_string("res://planet/sphere/sphere_motor.gd")
	assert_string_contains(motor, "if slope > max_slope:\n\t\t\t\ttarget += dd * up_amt  # no climbing walls")


## The minimum kit can fit a first Heater on arrival (owner plan: "Fit a heater").
func test_arrival_kit_affords_a_first_heater() -> void:
	var kit := Homeward.arrival_kit(Homeward.planet_index("rime"))
	var price := Economy.cost_for_n("heater", 1).to_float()
	gut.p("[o064] Rime kit %.0f local money; Heater level 1 costs %.0f" % [float(kit.get("cubes", 0.0)), price])
	assert_gt(price, 0.0)
	assert_true(float(kit.get("cubes", 0.0)) >= price)
