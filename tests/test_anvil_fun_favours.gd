extends "res://tests/fixtures/anvil_fun_world.gd"
## A real Anvil world, the same interactions as walking up to the bench.
## One save with all six halfway through. Return in reverse order and
## finish them, then quit and Continue again to check the latches.

const Favours := preload("res://planet/planets/anvil/fun/favours.gd")
const Rules := preload("res://planet/planets/anvil/fun/favour_rules.gd")
const Words := preload("res://planet/planets/anvil/fun/favour_words.gd")
const MOVES := {
	4: [[0, 0], [2]],
	6: [[0, 2], [0, 1]],
	8: [[0], [2, 1]],
	9: [[0], [1, 1]],
	11: [[0, 1, 2], [1, 0, 1]],
	14: [[1, 0, 0], [2, 2, 1]]
}


func _init() -> void:
	save_dir = "anvil_fun_favours"


func _arrive(fun: AnvilFun, i: int) -> bool:
	if fun.site != i:
		await _fly(fun, i)
	var part := fun.parts["favours"] as Favours
	if not fun.awake(i):
		HubPlan.state(i)["woken"] = true
		fun.purpose.sm.set_built(i)
		fun.purpose.sm.set_level(i, 3)
	var ready: bool = await _until(func() -> bool: return part._enabled(i, part._visit), 90000)
	assert_true(ready, "a reachable bench at %d" % i)
	return ready


func _press(part: Favours, k: int) -> void:
	var h: Node3D = part.handles[k]
	var lumi: Patch = part.fun.lumi()
	var way: Vector3 = part.bench.global_basis.z * (-1.0 if k == 3 else 1.0)
	var feet: Vector3 = part.fun.field().terrain.ground((h.global_position + way).normalized())
	lumi.global_position = feet + feet.normalized() * 0.9
	lumi.sphere_motor.hv = Vector3.ZERO
	var uses := _world.get("interactables") as Interactables
	var pos: Vector3 = lumi.global_position
	var i: int = part.fun.site
	var job: Dictionary = Favours.record(i)
	var words: String = Words.prompt(i, Rules.read(i, job), -1 if k == 3 else k, bool(job.get("begun", false)))
	assert_eq(uses.nearest(pos).get("node"), h, "handle %d at base %d" % [k, i])
	assert_true(uses.prompt(pos).ends_with(words), words)
	assert_true(uses.try_use(pos), words)


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func test_six_favours_survive_flights_and_two_continues() -> void:
	var fun: AnvilFun = await _open()
	assert_has(fun.parts, "favours")
	var part := fun.parts["favours"] as Favours
	assert_true(await _until(func() -> bool: return fun.site == 0))
	await _fly(fun, Rules.QUARRY)
	var story := _world.get("objectives") as Objectives
	assert_false(story.chain.is_empty())
	assert_false(part.after_story())
	GameState.stats["anvil_light_lit"] = 1
	assert_false(part.after_story(), "the final step has not passed")
	story.step = story.chain.size()
	GameState.flags["objective_step"] = story.step
	GameState.stats["anvil_light_lit"] = 0
	assert_false(part.after_story(), "the light is still off")
	GameState.stats["anvil_light_lit"] = 1
	assert_true(part.after_story())
	part.tick(1.0)
	assert_null(part.bench, "the quarry still sleeps")
	assert_false(AnvilFun.state("favours").has(str(Rules.QUARRY)))
	var half: Dictionary = {}
	var places: Dictionary = {}
	var stale: Callable
	for i: int in Rules.SITES:
		if not await _arrive(fun, i):
			return
		if stale.is_valid():
			stale.call()
		assert_eq(part.handles.size(), 4)
		var job: Dictionary = Favours.record(i)
		assert_false(job.get("begun", false))
		part._use(i, 0, part._visit - 1)
		assert_false(job.get("begun", false), "an old handle cannot start a new visit")
		fun.lumi().cine_hold = true
		part._use(i, 0, part._visit)
		assert_false(job.get("begun", false), "no interaction during a film")
		fun.lumi().cine_hold = false
		var before: float = _parts()
		_press(part, 0)
		assert_true(job.get("begun", false))
		assert_false(job.has("work"), "read the request without moving anything")
		for k: int in MOVES[i][0]:
			_press(part, k)
		var p: Array = Rules.read(i, job)
		assert_ne(p, Rules.start(i))
		assert_false(Rules.solved(i, p))
		_press(part, 3)
		assert_eq(Rules.read(i, job), p, "the note still reads without changing the work")
		assert_eq(_parts(), before)
		half[i] = p
		places[i] = part.bench.global_position
		stale = part._use.bind(i, 0, part._visit)
	await _fly(fun, 0)
	stale.call()
	assert_null(part.bench)
	assert_true(part.handles.is_empty())
	fun = await _quit_and_continue()
	part = fun.parts["favours"] as Favours
	var order: Array = Rules.SITES.duplicate()
	order.reverse()
	for i: int in order:
		if not await _arrive(fun, i):
			return
		var job: Dictionary = Favours.record(i)
		assert_true(job.get("begun", false))
		assert_eq(Rules.read(i, job), half[i])
		assert_lt(part.bench.global_position.distance_to(places[i]), 0.01)
		var before: float = _parts()
		for k: int in MOVES[i][1]:
			_press(part, k)
		assert_true(job.get("done", false))
		assert_true(Rules.solved(i, Rules.read(i, job)))
		assert_false(part._enabled(i, part._visit))
		assert_eq(_parts(), before + Favours.PAY)
		part._use(i, 1, part._visit)
		assert_eq(_parts(), before + Favours.PAY, "paid once")
	fun = await _quit_and_continue()
	part = fun.parts["favours"] as Favours
	assert_true(await _until(func() -> bool: return part.bench != null, 90000))
	for i: int in Rules.SITES:
		var job: Dictionary = Favours.record(i)
		assert_true(job.get("done", false))
		assert_true(Rules.solved(i, Rules.read(i, job)))
	var balance: float = _parts()
	part._use(fun.site, 0, part._visit)
	assert_eq(_parts(), balance, "the finished bench also stays paid after Continue")
