extends GutTest
## [F094] Far robots stepped in turns (systems/fable/f094/far_turns.gd): every group gets all of
## its time, once per far_every, and no frame steps more than one group. docs/fable/F094.md.

const FarTurns := preload("res://systems/fable/f094/far_turns.gd")


func _run(groups: int, frames: int, delta: Callable) -> Dictionary:
	var t := FarTurns.new(groups, 0.25)
	var got: Array[float] = []
	var steps: Array[int] = []
	var longest: Array[float] = []
	for k: int in groups:
		got.append(0.0)
		steps.append(0)
		longest.append(0.0)
	var total: float = 0.0
	for i: int in frames:
		var d: float = float(delta.call(i))
		total += d
		var due: int = t.advance(d)
		if due >= 0:
			got[due] += t.dt
			steps[due] += 1
			longest[due] = maxf(longest[due], t.dt)
	return {"got": got, "steps": steps, "longest": longest, "total": total}


func test_one_group_is_the_game_as_it_is() -> void:
	var r: Dictionary = _run(1, 6000, func(_i: int) -> float: return 1.0 / 60.0)
	assert_almost_eq(float(r["got"][0]), float(r["total"]), 0.26, "all the time handed on, bar the open remainder")
	assert_almost_eq(float(r["steps"][0]), float(r["total"]) / 0.25, 26.0, "a step every quarter second or one frame more")
	assert_lt(float(r["longest"][0]), 0.25 + 1.0 / 60.0 + 1e-6)


func test_every_group_gets_its_time_once_per_far_every() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 94
	for groups: int in [2, 3, 4, 8]:
		for mode: int in 3:
			var delta := func(i: int) -> float:
				if mode == 0:
					return 1.0 / 60.0
				if mode == 1:
					return 1.0 / 144.0
				return rng.randf_range(0.004, 0.05) if i % 97 != 0 else 0.2  # uneven frames and a hitch
			var r: Dictionary = _run(groups, 8000, delta)
			for k: int in groups:
				assert_almost_eq(float(r["got"][k]), float(r["total"]), 0.6, "group %d of %d keeps its time (mode %d)" % [k, groups, mode])
				assert_gt(int(r["steps"][k]), 0)
			var lo: int = (r["steps"] as Array).min()
			var hi: int = (r["steps"] as Array).max()
			assert_lte(hi - lo, 1, "the groups step equally often")


func test_a_group_never_waits_much_past_far_every() -> void:
	for groups: int in [2, 4, 8]:
		var r: Dictionary = _run(groups, 8000, func(_i: int) -> float: return 1.0 / 60.0)
		for k: int in groups:
			# groups turns of (far_every / groups rounded up to whole frames)
			assert_lt(float(r["longest"][k]), 0.25 + groups / 60.0 + 1e-6, "%d groups at 60 frames a second" % groups)


func test_slow_frames_still_step_one_group_a_frame() -> void:
	var t := FarTurns.new(4, 0.25)
	var seen: Array[int] = []
	for i: int in 12:
		seen.append(t.advance(0.3))  # frames longer than far_every
	assert_eq(seen, [0, 1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3], "one group each frame, in order")
	assert_almost_eq(t.dt, 1.2, 1e-6, "and each is handed the four frames it waited")
