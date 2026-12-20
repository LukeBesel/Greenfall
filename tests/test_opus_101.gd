extends GutTest
## O101: six bales with their own identities through pickup, put-down, Haul Bug reclaim,
## the conveyor, the recycler and two overlapping scales, with the real frame loop stalled
## (pause, Loader.active, launching, reduced motion, time scale 40, 300 ms hitches) and a
## save + Continue inside each window. Every bale is held or paid exactly once.
## Rig: tools/opus/o101/stall_rig.gd (ported from the F041 harness).

const Rig := preload("res://tools/opus/o101/stall_rig.gd")

var _saved: Array


func before_each() -> void:
	_saved = [GameState.stats, GameState.upgrades, GameState.currencies, GameState.flags, GameState._income_log,
		SphereCrew.active, JunkCube.planet_radius, GameState.world, Settings.reduced_motion]
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []
	GameState.upgrades = {"baler": 1}


func after_each() -> void:
	get_tree().paused = false
	Loader.active = false
	Engine.time_scale = 1.0
	GameState.stats = _saved[0]
	GameState.upgrades = _saved[1]
	GameState.currencies = _saved[2]
	GameState.flags = _saved[3]
	GameState._income_log = _saved[4]
	SphereCrew.active = _saved[5]
	JunkCube.planet_radius = _saved[6]
	GameState.world = _saved[7]
	Settings.reduced_motion = _saved[8]


func _report(failures: Array[String], runs: int) -> void:
	failures.sort_custom(func(a: String, b: String) -> bool: return a.length() < b.length())
	assert_eq(failures.size(), 0, "%d of %d traces broke the ledger; shortest first:\n%s" % [
		failures.size(), runs, "\n".join(failures.slice(0, 8))])


## The rig itself: nothing done, then everything drained by the real loop.
func test_rig_drains_every_bale_once() -> void:
	var bad: String = await Rig.run(self, "")
	assert_eq(bad, "")



## Each window a bale can be caught in, held open by each kind of stall, with a save and
## Continue inside it (before and after the stalled frames). The windows:
const WINDOWS: Array[String] = [
	"L",      # Lumi lifted a crew / adopted bale; its record waits for the next sync
	"LP",     # the 0.2 s put-down is in the air (DROP_POSE)
	"LPT",    # it landed; record still there, adoption pending
	"LPTA",   # adopted straight back (the F041 case)
	"D",      # swallowed by two overlapping scales; intake tween running
	"LW",     # fed from Lumi's stack; intake tween running
	"F",      # a Haul Bug is dispatched for a record
	"FH",     # it has the bale on its forks (mid-haul)
	"CZ",     # a bale on the conveyor's turntable or belt
	"CZCZ",   # two on the feeder: the second goes to the recycler (route every 2nd)
	"CZCZZZ", # the recycler is chewing one
]
const STALL_SETS: Array[String] = ["", "p", "l", "n", "m", "k", "q", "kq", "mk", "lk", "pk"]


func test_every_window_under_every_stall_with_a_save_inside() -> void:
	var failures: Array[String] = []
	var runs := 0
	var only := OS.get_environment("O101_WINDOW")
	for w: String in WINDOWS:
		if only != "" and w != only:
			continue
		for k: String in STALL_SETS:
			for trace: String in [w + k + "ZR" + k + "Z", w + k + "RZ" + k, w + k + "Z" + k + "RZ"]:
				runs += 1
				var bad: String = await Rig.run(self, trace)
				if bad != "":
					failures.append("%s: %s" % [trace, bad])
	gut.p("O101 windows: %d traces" % runs)
	_report(failures, runs)


## Seeded long traces over every op and every stall toggle (O101_SEED, O101_RUNS).
func test_seeded_traces_over_every_op_and_stall() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("O101_SEED")) if OS.has_environment("O101_SEED") else 101
	var runs := int(OS.get_environment("O101_RUNS")) if OS.has_environment("O101_RUNS") else 300
	var alphabet: String = Rig.OPS + Rig.STALLS
	var failures: Array[String] = []
	for n: int in runs:
		var trace := ""
		for k: int in rng.randi_range(6, 18):
			var op := alphabet[rng.randi() % alphabet.length()]
			if op == "q" and rng.randf() < 0.7:
				op = "Z"  # keep the 300 ms hitches rarer so the search stays a few minutes
			trace += op
		var bad: String = await Rig.run(self, trace)
		if bad != "":
			failures.append("%s: %s" % [trace, bad])
	gut.p("O101 seeded: %d traces, seed %d" % [runs, rng.seed])
	_report(failures, runs)


## Two scales over one plate: the first claims, the second sees a claimed bale. One receipt.
func test_two_overlapping_scales_pay_once() -> void:
	var w := Rig.new(self)
	w.apply("D")
	await w.frames(3)
	var receipts := 0
	for id: int in w.paid:
		receipts += (w.paid[id] as Array).size()
	assert_eq(receipts, 1, "one receipt for one bale")
	assert_eq(w.audit(), "")
	w.close()


## While Loader.active or launching nothing is paid, and nothing is lost; afterwards
## the held bales sell once.
func test_nothing_is_paid_while_the_world_is_held(hold: String = use_parameters(["l", "n"])) -> void:
	var w := Rig.new(self)
	w.apply(hold)
	w.apply("D")  # a bale on the scale plate
	w.apply("C")  # one on the feeder
	await w.frames(6)
	assert_eq(w.paid.size(), 0, "no receipt while held")
	assert_eq(w.audit(), "")
	w.apply(hold)
	await w.frames(6)
	assert_eq(w.audit(), "")
	assert_eq(await w.drain(), "")
	w.close()


## The windows are really reached (so the searches above are not vacuous), and the belt,
## the recycler, the scale and the Haul Bug each end up paying for some bale.
func test_each_window_is_reached_and_every_route_pays() -> void:
	var w := Rig.new(self)
	w.apply("L")
	assert_eq(w.player.carried.size(), 1, "E with empty hands lifts a bale")
	w.apply("P")
	var dropping := 0
	for c: Node in w.yard._cubes_root.get_children():
		if c.has_meta(Patch.DROP_POSE):
			dropping += 1
	assert_eq(dropping, 1, "a put-down in the air")
	w.apply("T")
	w.apply("D")
	var in_intake := 0
	for c: Node in w.yard._cubes_root.get_children():
		if (c as JunkCube).claimed and not c.is_queued_for_deletion():
			in_intake += 1
	assert_eq(in_intake, 1, "a paid bale still in the intake animation")
	w.apply("F")
	w.apply("H")
	assert_eq((w.driver["carry"] as Array).size(), 1, "a bale on the forks")
	w.apply("C")
	await w.frames(2)
	assert_not_null(w.yard.stations.conveyor._pending, "a bale on the turntable")
	w.apply("k")
	await w.frames(12)
	w.apply("C")
	await w.frames(30)
	var routes := {}
	for id: int in w.paid:
		for p: Array in w.paid[id]:
			routes[p[0]] = true
	gut.p("routes so far %s, paid %s" % [str(routes.keys()), str(w.paid)])
	assert_eq(w.audit(), "")
	assert_eq(await w.drain(), "")
	for id: int in w.paid:
		for p: Array in w.paid[id]:
			routes[p[0]] = true
	assert_true(routes.has("scale") and routes.has("crew") and routes.has("recycler"), "routes %s" % str(routes.keys()))
	w.close()
