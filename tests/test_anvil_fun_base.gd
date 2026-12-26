extends "res://tests/fixtures/anvil_fun_world.gd"
## All of Anvil's small surprises that Switchback Yard has, one after the other in one game, as a player
## would meet them; then save, quit and Continue there. A script error anywhere on the way fails it.
## Slow (some minutes): run it on its own. The first half at three bases: test_anvil_fun_run.gd.

const SITE: int = 10
const SPEED: float = 3.0  # game time against real time


func _init() -> void:
	save_dir = "anvil_fun_base"


func after_all() -> void:
	Engine.time_scale = 1.0
	await super()


func test_everything_at_switchback_yard_then_save_quit_and_continue() -> void:
	var fun: AnvilFun = await _open()
	assert_eq(fun.parts.keys(), AnvilFun.PARTS, "only the parts that are in the game")
	assert_true(await _until(func() -> bool: return fun.site == 0), "Cinder Gate stands")
	await _fly(fun, SITE)
	Engine.time_scale = SPEED
	assert_null(fun.parts["bowling"].get("lane"), "a base that sleeps has no lane")
	await _play(fun, "machines_a", SITE)
	assert_true(fun.awake(SITE), "woken at its console")
	FunPlay._clean(fun, SITE, 0.45)
	await wait_seconds(1.0)
	for part: String in ["clock", "counter", "bowling"]:
		await _play(fun, part, SITE)

	var lane: Dictionary = (AnvilFun.state("bowling")[str(SITE)] as Dictionary).duplicate(true)
	assert_eq(int(lane["throws"]), 1, "one ball into a new round")
	assert_gt(int(lane["best"]), 0)

	Engine.time_scale = 1.0
	fun = await _quit_and_continue()
	assert_true(await _until(func() -> bool: return fun.site == SITE), "Continue at Switchback Yard")
	assert_true(await _until(func() -> bool: return is_instance_valid(fun.parts["bowling"].get("lane")), 60000), "the lane stands again")
	var back: Dictionary = AnvilFun.state("bowling")[str(SITE)]
	for key: String in ["throws", "score", "best"]:
		assert_eq(int(back[key]), int(lane[key]), "the lane's " + key)
	assert_eq((back.get("paid", []) as Array).size(), (lane.get("paid", []) as Array).size(), "nothing is paid twice")
	assert_eq((back["left"] as Array).size(), (lane["left"] as Array).size(), "the same drums stand")
	assert_eq(fun.parts["bowling"].get("lane").call("balls_left"), 2)
