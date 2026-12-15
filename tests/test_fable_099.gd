extends GutTest
## [F099] The opening film and its hand-over to play under a SYNTHETIC, Mac-like variable frame
## cadence. Nothing here is a Mac measurement: the real game runs headless on whatever machine runs
## the test, and tools/fable/f099/cadence_run.gd feeds it made-up frame times.
## The full set of 30 runs is tools/fable/f099/sweep.sh (results in docs/fable/F099.md); this test
## runs four of them (about 3 minutes) and checks the frame-time generator itself.

const Cadence := preload("res://systems/fable/f099/cadence.gd")
const STEP: float = 1.0 / 120.0


func _frames(profile: String, seed_: int, seconds: float, cuts: Array = []) -> Array:
	var c: RefCounted = Cadence.new(profile, seed_)
	c.call("set_cuts", cuts)
	var out: Array = []
	var t: float = 0.0
	while t < seconds:
		var dt: float = c.call("next", t, true)
		out.append(dt)
		t += dt
	return out


func test_profiles_are_whole_refreshes_and_repeat_by_seed() -> void:
	var range_ms := {"steady60": [16.6, 16.7], "steady30": [33.3, 33.4], "promotion": [8.3, 33.4],
		"missed60": [16.6, 50.1], "hitchy": [16.6, 450.1], "slow20": [41.6, 66.7], "cuts": [16.6, 250.1]}
	for p: String in Cadence.PROFILES:
		var a: Array = _frames(p, 7, 60.0, [10.0, 20.0])
		assert_eq(a, _frames(p, 7, 60.0, [10.0, 20.0]), "%s: the same seed gives the same frames" % p)
		for dt: float in a:
			assert_almost_eq(dt / STEP, roundf(dt / STEP), 0.0001, "%s: a whole number of 120 Hz refreshes" % p)
		assert_between(float(a.min()) * 1000.0, float(range_ms[p][0]) - 0.1, float(range_ms[p][1]), p)
		assert_between(float(a.max()) * 1000.0, float(range_ms[p][0]), float(range_ms[p][1]), p)
	assert_ne(_frames("hitchy", 1, 60.0), _frames("hitchy", 2, 60.0), "another seed, other hitches")
	assert_gt(_frames("promotion", 3, 60.0).filter(func(d: float) -> bool: return d < 0.009).size(), 100, "ProMotion-like: real 120 Hz stretches")


func test_cuts_profile_lays_a_long_frame_across_each_moment() -> void:
	var c: RefCounted = Cadence.new("cuts", 1)
	c.call("set_cuts", [5.0, 5.4, 9.0])
	var t: float = 0.0
	var over: Array = []
	while t < 12.0:
		var dt: float = c.call("next", t, true)
		if dt > 0.2:
			over.append([t, t + dt])
		t += dt
	assert_eq(over.size(), 3)
	for i: int in 3:
		var m: float = [5.0, 5.4, 9.0][i]
		assert_true(float(over[i][0]) < m and m < float(over[i][1]), "the 250 ms frame starts before %.1f s and ends after it" % m)


func test_the_real_film_under_synthetic_cadence() -> void:
	var dir: String = OS.get_cache_dir().path_join("f099_quick_%d" % OS.get_process_id())
	var out: Array = []
	var code: int = OS.execute("env", ["GODOT_WRAPPER=" + OS.get_executable_path(), "bash",
		ProjectSettings.globalize_path("res://tools/fable/f099/quick.sh"), dir], out, true)
	var text: String = str(out[0])
	var at: int = text.find("[{")
	assert_gt(at, -1, "the comparison printed its rows (exit %d): %s" % [code, text.right(600)])
	if at < 0:
		return
	var rows: Array = JSON.parse_string(text.substr(at).get_slice("\n", 0))
	var by: Dictionary = {}
	for r: Dictionary in rows:
		by[r["name"]] = r
	assert_eq(by.size(), 4)
	# The reference and a hitchy run with W held all the way: the same story sounds in the same
	# order, one crash, one hand-over, and Lumi rolls only once control is back.
	for n: String in ["steady60", "hold_hitchy"]:
		assert_eq(by[n]["bad"], [], n)
		assert_eq((by[n]["crash_at"] as Array).size(), 1, "%s: one crash sound" % n)
		assert_eq((by[n]["control_at"] as Array).size(), 1, "%s: one hand-over" % n)
	assert_gt(float(by["hold_hitchy"]["frame_ms"][1]), 300.0, "the hitchy run really had long frames")
	assert_eq(float(by["steady60"]["moved_m"]), 0.0)
	assert_gt(float(by["hold_hitchy"]["moved_m"]), 5.0, "W held through the film moves Lumi after the hand-over")
	# FINDING: one frame from before the hit to after the end of the impact shot: no crash at all.
	assert_eq((by["stall_crash_to_dust"]["crash_at"] as Array).size(), 0, "FINDING: the crash sound is lost")
	assert_eq((by["stall_crash_to_dust"]["control_at"] as Array).size(), 1, "the hand-over still happens once")
	# The candidate (systems/fable/f099/intro_candidate.gd) puts it back, once.
	assert_eq(by["cand_stall_crash_to_dust"]["bad"], [])
	assert_eq((by["cand_stall_crash_to_dust"]["crash_at"] as Array).size(), 1, "candidate: one crash sound")
	DirAccess.remove_absolute(dir)
