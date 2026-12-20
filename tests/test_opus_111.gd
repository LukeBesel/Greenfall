extends GutTest
## [O111] Deterministic action replay on the real SphereCrew far simulation: repeated seeded runs
## agree field for field; an injected extra global draw is located to the first action and the
## first object.field; the action script is reduced (F157 reducer) while that field stays the
## first to break. The real-game replay (fresh processes) is tools/opus/o111/run.sh + diverge.py.

const Replay := preload("res://tools/opus/o111/crew_replay.gd")
const Reducer := preload("res://tools/opus/o111/trace_reducer.gd")

var grid: SphereGrid
var _saved: Array = []


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_saved = [GameState.currencies, GameState.stats, GameState.flags, GameState._income_log, SphereCrew.active]


func after_each() -> void:
	GameState.currencies = _saved[0]
	GameState.stats = _saved[1]
	GameState.flags = _saved[2]
	GameState._income_log = _saved[3]
	SphereCrew.active = _saved[4]


func test_repeated_seeded_runs_agree_on_every_field() -> void:
	var r: Replay = Replay.new(self, grid)
	var fields: int = 0
	for n: int in 12:
		var script: Array = Replay.seeded(n, 14)
		var a: Array[Dictionary] = r.play(script, false)
		var b: Array[Dictionary] = r.play(script, false)
		var d: Dictionary = Replay.first_divergence(a, b)
		assert_eq(d, {}, "seed %d: %s" % [n, d])
		fields += a[-1].size()
	gut.p("[o111] 12 seeded scripts x 15 actions, two fresh worlds each: no divergence; %d fields at the last actions" % fields)
	assert_gt(fields, 12 * 20, "snapshots carry real crew state")


func test_unpinned_global_stream_is_the_difference() -> void:
	# The same script without the shared seed() diverges: the crew draws from the global stream
	# (SphereCrew rescan timers, side steps). This is why a replay must pin it, and why any extra
	# draw elsewhere in the game (sources S1-S4) moves the crew.
	var r: Replay = Replay.new(self, grid)
	var script: Array = Replay.seeded(3, 14)
	var a: Array[Dictionary] = r.play(script, false)
	r.seed_n = 112
	var b: Array[Dictionary] = r.play(script, false)
	var d: Dictionary = Replay.first_divergence(a, b)
	assert_false(d.is_empty(), "a different global seed changes the far simulation")
	gut.p("[o111] seed 111 vs 112: first divergence at action %s, %s (%s | %s), %s paths" % [d.get("action"), d.get("path"), d.get("a"), d.get("b"), d.get("n")])


func test_injected_draw_is_located_and_minimized() -> void:
	var r: Replay = Replay.new(self, grid)
	var found: int = 0
	for n: int in 6:
		var script: Array = Replay.seeded(n, 14)
		script.insert(3, {"op": "noise"})
		var d: Dictionary = r.compare(script)
		if d.is_empty():
			continue  # the extra draw was absorbed (no robot drew afterwards)
		found += 1
		assert_true(int(d.action) >= 3, "nothing differs before the injected draw")
		var red: Reducer = Reducer.new()
		red.oracle = func(t: Array) -> String: return r.signature(t)
		red.merge = Replay.merge_events
		red.smaller = Replay.smaller_events
		red.max_calls = 400
		var small: Array = red.reduce(script)
		assert_eq(r.signature(small), str(d.path), "reduced script breaks the same field first")
		assert_true(small.has({"op": "noise"}), "the reduced script keeps the injected draw")
		for i: int in small.size():  # 1-minimal for removal
			var cut: Array = small.slice(0, i) + small.slice(i + 1)
			assert_ne(r.signature(cut), str(d.path), "removing action %d loses the divergence" % i)
		var d2: Dictionary = r.compare(small)
		gut.p("[o111] seed %d: %d actions -> %d %s; first divergence action %d field %s (%s | %s); %d oracle runs" % [
			n, script.size(), small.size(), JSON.stringify(small), d2.action, d2.path, d2.a, d2.b, red.calls])
	assert_gt(found, 0, "at least one seeded script shows the injected draw")
