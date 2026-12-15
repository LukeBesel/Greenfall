extends GutTest
## F073: clock jumps, sleep and long elapsed intervals.
## The game never reads the wall clock for progress, so the only way a time jump reaches
## the crew is the frame time: one very long frame after a stall or a sleep, and (in
## theory) a negative or broken one. These tests hand such frames to the game's own crew
## code and audit the unit ledger of tools/fable/f071/mode_replay.gd.

const Replay := preload("res://tools/fable/f071/mode_replay.gd")
const FrameTime := preload("res://systems/fable/f073/frame_time.gd")
const WARM_S := 40.0
const AFTER_S := 20.0

var _saved: Array


func before_each() -> void:
	_saved = [GameState.currencies, GameState.stats, JunkCube.planet_radius, SphereCrew.active, GameState._income_log]
	GameState.stats = {}
	GameState._income_log = []


func after_each() -> void:
	GameState.currencies = _saved[0]
	GameState.stats = _saved[1]
	JunkCube.planet_radius = _saved[2]
	SphereCrew.active = _saved[3]
	GameState._income_log = _saved[4]


func _world(near: bool) -> Replay:
	var w := Replay.new(self, 73)
	if near:
		w.beside()
	else:
		w.away()
	w.run(WARM_S)
	return w


func _cleaners(w: Replay) -> int:
	var n := 0
	for u: Dictionary in w.crew.units:
		n += 1 if str(u["role"]) == "clean" else 0
	return n


func _finite(w: Replay) -> bool:
	for u: Dictionary in w.crew.units:
		if not is_finite(float(u["hopper"])) or float(u["hopper"]) < 0.0:
			return false
	for c: int in w.region:
		if not is_finite(w.crew.cells.junk[c]):
			return false
	return is_finite(w.gap())


## One frame as long as a minute, an hour, a day or forever. Each working robot may
## finish the cell it is on (that is real elapsed work, and the cell bounds it); nothing
## is sold in that frame, nothing is created, and play goes on normally afterwards.
func test_one_very_long_frame_is_bounded_by_the_cell_in_hand(p: Array = use_parameters([
		[false, 60.0], [false, 3600.0], [false, 86400.0], [false, INF],
		[true, 60.0], [true, 3600.0], [true, 86400.0], [true, INF]])) -> void:
	var near: bool = p[0]
	var long_frame: float = p[1]
	var w := _world(near)
	var a := w.summary()
	w.crew.tick(long_frame)
	var b := w.summary()
	var gained: float = float(b["taken"]) - float(a["taken"])
	var bound: float = _cleaners(w) * SphereWork.UNITS_PER_CELL
	gut.p("F073 %s frame of %s s: %.1f units in that frame (bound %.1f = one cell each), sold %+.2f, unaccounted %+.3f" % [
		"beside" if near else "distant", long_frame, gained, bound, float(b["sold"]) - float(a["sold"]), float(b["gap"])])
	var biggest := 0.0
	for bale: Dictionary in w.crew.bales:
		biggest = maxf(biggest, float(bale["units"]))
	gut.p("F073   largest bale lying after that frame: %.1f units (hopper size %.1f)" % [biggest, w.crew._capacity(w.crew.units[0])])
	assert_true(_finite(w), "every number is still a real, non-negative number")
	assert_lt(gained, bound + 0.01, "no more than the cell each robot was on")
	assert_almost_eq(float(b["sold"]), float(a["sold"]), 0.001, "nothing is paid in the long frame itself")
	assert_gt(float(b["gap"]), -0.01, "nothing created")
	assert_lt(float(b["gap"]), float(b["written_off"]) + 0.01, "nothing lost beyond the 95% rule")
	assert_eq(w.claims(), "", "claims stay matched")
	w.run(AFTER_S)
	var c := w.summary()
	assert_true(_finite(w), "still sound after 20 s more play")
	assert_gt(float(c["gap"]), -0.01, "nothing created afterwards")
	assert_lt(float(c["gap"]), float(c["written_off"]) + 0.01, "nothing lost afterwards")
	assert_gt(float(c["sold"]), float(a["sold"]), "the crew still works and sells afterwards")
	assert_eq(w.claims(), "", "claims stay matched afterwards")
	w.close()


## A long frame never pays better than the same seconds played frame by frame.
func test_a_long_frame_never_beats_the_same_time_played(p: Array = use_parameters([
		[false, 10.0], [false, 60.0], [true, 10.0], [true, 60.0]])) -> void:
	var near: bool = p[0]
	var seconds: float = p[1]
	var played := _world(near)
	played.run(seconds)
	var jumped := _world(near)
	jumped.crew.tick(seconds)
	var capped := _world(near)
	capped.crew.tick(FrameTime.safe(seconds, 1.0))
	var sp := played.summary()
	var sj := jumped.summary()
	var sc := capped.summary()
	gut.p("F073 %s, %s s: played %.1f units and %.1f sold | one frame %.1f and %.1f | one capped frame %.1f and %.1f" % [
		"beside" if near else "distant", seconds, sp["taken"], sp["sold"], sj["taken"], sj["sold"], sc["taken"], sc["sold"]])
	# A long frame lets a robot finish its cell without the pauses of real play, so it can
	# be a little ahead on units for a short span, but never by more than those cells.
	assert_lt(float(sj["taken"]), float(sp["taken"]) + _cleaners(jumped) * SphereWork.UNITS_PER_CELL, "units")
	assert_lte(float(sj["sold"]), float(sp["sold"]) + 0.001, "money")
	assert_lte(float(sc["taken"]), float(sj["taken"]) + 0.001, "the capped frame credits no more than the raw one")
	played.close()
	jumped.close()
	capped.close()


func _rec() -> Dictionary:
	var a := Vector3(1, 0, 0)
	var b := Vector3(1, 0.02, 0).normalized()
	var c := Vector3(1, 0.02, 0.02).normalized()
	return {"speed": 3.2, "dir": a, "goal": b, "path": [c], "heading": Vector3.FORWARD, "target": 5}


## The far-record stepper (this group's file) with every kind of bad time.
func test_record_stepper_ignores_bad_time_and_finishes_on_huge_time() -> void:
	for bad: float in [0.0, -0.1, -5.0, -86400.0, NAN, -INF]:
		var r := _rec()
		var moved := SphereCrewSim.advance(r, bad, 1000.0)
		assert_eq(moved, 0.0, "no metres for dt %s" % bad)
		assert_eq(r["dir"], Vector3(1, 0, 0), "no move for dt %s" % bad)
		assert_eq((r["path"] as Array).size(), 1, "route kept for dt %s" % bad)
		assert_false(r.has("working"), "not at work for dt %s" % bad)
	var route_m: float = (Vector3(1, 0, 0).angle_to(_rec()["goal"]) + (_rec()["goal"] as Vector3).angle_to(_rec()["path"][0])) * 1000.0
	for huge: float in [3600.0, 86400.0, 1.0e12, INF]:
		var r := _rec()
		var moved := SphereCrewSim.advance(r, huge, 1000.0)
		assert_almost_eq(moved, route_m, 0.001, "exactly the route, no further, for dt %s" % huge)
		assert_almost_eq((r["dir"] as Vector3).length(), 1.0, 0.0001, "still on the globe for dt %s" % huge)
		assert_eq(r["goal"], Vector3.ZERO, "arrived for dt %s" % huge)
		assert_true(bool(r["working"]), "at work on arrival for dt %s" % huge)
	# Long steps and short steps end in the same place.
	var one := _rec()
	var many := _rec()
	SphereCrewSim.advance(one, 4.0, 1000.0)
	for n: int in 400:
		SphereCrewSim.advance(many, 0.01, 1000.0)
	assert_almost_eq((one["dir"] as Vector3).angle_to(many["dir"]) * 1000.0, 0.0, 0.01, "one 4 s step = 400 steps of 0.01 s")


## A negative or broken frame time cannot come from the engine in normal running, but
## SphereCrew.tick has no guard: beside Lumi a negative frame puts junk back on the
## ground and a NaN frame poisons hoppers for good. FrameTime.safe() in front of the
## tick removes both. This test proves the guard and reports the raw fault as pending
## until the guard is wired (group 3's file).
func test_guard_makes_negative_and_broken_frames_harmless() -> void:
	for bad: float in [-5.0, -3600.0, NAN, -INF]:
		for near: bool in [false, true]:
			var w := _world(near)
			var a := w.summary()
			w.crew.tick(FrameTime.safe(bad))
			var b := w.summary()
			assert_almost_eq(float(b["taken"]), float(a["taken"]), 0.0001, "guarded %s: ground untouched" % bad)
			assert_true(_finite(w), "guarded %s: numbers sound" % bad)
			w.run(AFTER_S)
			assert_gt(float(w.summary()["taken"]), float(a["taken"]), "guarded %s: the crew carries on" % bad)
			w.close()
	assert_eq(FrameTime.safe(1.0 / 30.0), 1.0 / 30.0, "a normal frame passes through untouched")
	assert_eq(FrameTime.safe(0.25), 0.25, "a slow frame passes through untouched")
	assert_eq(FrameTime.safe(86400.0), 86400.0, "a long real frame passes through (the cell bounds it)")
	assert_eq(FrameTime.safe(86400.0, 1.0), 1.0, "an explicit ceiling holds")
	var raw: Array[String] = []
	for bad: float in [-3600.0, NAN]:
		var w := _world(true)
		var a := w.summary()
		w.crew.tick(bad)
		if not _finite(w) or float(w.summary()["taken"]) < float(a["taken"]) - 0.01:
			raw.append("a frame of %s s beside Lumi: taken %.1f -> %.1f, sound numbers: %s" % [bad, a["taken"], w.summary()["taken"], _finite(w)])
		w.close()
	if raw.is_empty():
		gut.p("F073: SphereCrew.tick now guards its frame time")
	else:
		gut.p("F073 unguarded SphereCrew.tick: " + " | ".join(raw))
		pending("SphereCrew.tick has no guard yet (docs/fable/F073.md): " + raw[0])
