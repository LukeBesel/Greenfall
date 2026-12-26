extends "res://tests/fixtures/anvil_fun_world.gd"
## Anvil's small surprises (planet/planets/anvil/fun/) in the real world: a new game on Anvil, three bases
## one after the other with every part played as a player would, then save, quit and Continue at the
## third. A script error anywhere on the way fails it. Everything is in a scratch save folder.
## Slow (some minutes): run it on its own.

const HOME: int = 0
const CRANE: int = 1  # Coilworks: machines_a, asleep until Lumi wakes it
const TURNTABLE: int = 17  # Roundhouse End: machines_b


func test_three_bases_then_save_quit_and_continue() -> void:
	var fun: AnvilFun = await _open()
	assert_eq(fun.parts.keys(), AnvilFun.PARTS, "only the parts that are in the game")
	assert_true(await _until(func() -> bool: return fun.site == HOME), "Cinder Gate stands")
	# The gate goes up at once, the three fittings on successive frames.
	var furnished := func() -> bool:
		var things: Dictionary = fun.parts["clock"].get("_things")
		return is_instance_valid(fun.parts["clock"].get("_clock")) and things.has_all(["tannoy", "locker", "menu"])
	assert_true(await _until(furnished, 30000), "Cinder Gate has its clock and all three fittings")

	await _play(fun, "clock", HOME)
	FunPlay._clean(fun, HOME, 0.4)
	var caught_up := func() -> bool:
		return fun.site == HOME and is_equal_approx(fun._share, fun.share(HOME))
	assert_true(await _until(caught_up, 30000), "the director has seen the new clean share")
	await _play(fun, "counter", HOME)
	await _play(fun, "awards", HOME)

	await _fly(fun, CRANE)
	FunPlay._clean(fun, CRANE, 0.2)
	assert_false(is_instance_valid(fun.parts["clock"].get("_clock")), "a base that sleeps has no clock yet")
	assert_false(is_instance_valid(fun.parts["machines_a"].get("_stand")), "and nothing to play with")
	await _play(fun, "machines_a", CRANE)
	assert_true(fun.awake(CRANE), "woken at its console")
	await _play(fun, "clock", CRANE)
	await _play(fun, "counter", CRANE)

	await _fly(fun, TURNTABLE)
	FunPlay._clean(fun, TURNTABLE, 0.5)
	await _play(fun, "machines_b", TURNTABLE)
	await _play(fun, "clock", TURNTABLE)
	await _play(fun, "counter", TURNTABLE)

	var before: Dictionary = AnvilFun.state("clock").duplicate(true)
	assert_eq((before["stamps"] as Array).size(), 3, "three stamps on the card")
	assert_eq((AnvilFun.state("counter")["read"] as Dictionary).size(), 3, "three sheets read")
	var winner: String = str(AnvilFun.state("awards")["now"]["name"])
	var pulls: int = int(AnvilFun.state("machines_a")[str(CRANE)])
	var turns: int = int((AnvilFun.state("machines_b")[str(TURNTABLE)] as Dictionary)["n"])
	var spots: int = AnvilFun.state("spots").size()
	assert_gt(pulls, 0)
	assert_gt(turns, 0)

	fun = await _quit_and_continue()
	assert_true(await _until(func() -> bool: return fun.site == TURNTABLE), "Continue at Roundhouse End")
	# Compare the saved state once the things that use it have come back.
	assert_true(await _until(func() -> bool: return is_instance_valid(fun.parts["machines_b"].get("rig")), 30000), "the turntable's lever stands again")
	assert_true(await _until(func() -> bool: return is_instance_valid(fun.parts["clock"].get("_clock")), 30000), "the clock stands again")
	assert_true(await _until(func() -> bool: return is_instance_valid(fun.parts["counter"].get("_post")), 30000), "the sheet's post stands again")
	assert_eq((AnvilFun.state("clock")["stamps"] as Array).size(), 3, "the card came back")
	assert_eq((AnvilFun.state("counter")["read"] as Dictionary).size(), 3, "and the sheets")
	assert_eq(str(AnvilFun.state("awards")["now"]["name"]), winner, "and the robot of the shift")
	assert_eq(int(AnvilFun.state("machines_a")[str(CRANE)]), pulls)
	assert_eq(int((AnvilFun.state("machines_b")[str(TURNTABLE)] as Dictionary)["n"]), turns)
	assert_eq(AnvilFun.state("spots").size(), spots, "everything keeps its place")
	await _play(fun, "clock", TURNTABLE)
