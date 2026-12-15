extends GutTest
## F005. Fabricator arms (levels 1 to 3) fitted while a robot is on the table,
## across pause, save and restart: the work done is kept, nothing finishes at
## once, and an arm is paid for and counted once.

const HireLedger := preload("res://systems/fable/f001/hire_ledger.gd")

var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary = {}
var _fleet: int = 0
var _fab: BotFabricator
var _ledger: HireLedger


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	for id: String in HireLedger.IDS:
		_cur[id] = GameState.get_currency(id).to_float()
	GameState.flags.erase("fabricator")
	GameState.flags.erase("whole_carry")
	_fleet = 0
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["protected"] = false
	st["mix"] = {"scoopie": 1}
	_give(5e6, 1e5)
	_make()
	_ledger = HireLedger.new()
	_ledger.fleet_fn = func() -> int: return _fleet
	_ledger.watch(_fab)


func after_each() -> void:
	_ledger.unwatch()
	_fab.free()
	GameState.flags = _flags
	GameState.stats = _stats
	for id: String in _cur:
		GameState.currencies[id] = BigNum.from_float(float(_cur[id]))
	assert_false(EventBus.is_blocking_signals())


func _give(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.currencies["parts"] = BigNum.from_float(parts)


func _make() -> void:
	if is_instance_valid(_fab):
		_fab.free()
	_fab = BotFabricator.new()
	_fab.set_process(false)
	_fab.planet_id = "verdance"
	_fab.cap = 100000
	_fab.only_types = ["scoopie", "haulbug"]
	_fab.count_fn = func() -> int: return _fleet
	_fab.spawn_fn = func(_t: String, _tier: int) -> bool:
		_fleet += 1
		return true
	add_child(_fab)


## Save and restart: the JSON round trip into a new node.
func _restart() -> void:
	GameState.flags["fabricator"] = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	_ledger.unwatch()
	_make()
	_ledger.watch(_fab)


func _arm() -> bool:
	var price := _fab.upgrade_cost()
	var ok := _fab.upgrade()
	if ok:
		_ledger.manual(price)
	return ok


func _seconds(level: int) -> float:
	var data := BotFabricator.settings("verdance")
	return float(data.build_s) if level == 1 else float(data.upgrades[level - 2].build_s)


func test_the_levels_are_the_ones_in_the_data_and_each_is_faster() -> void:
	assert_eq(_fab.max_level(), 3)
	assert_gt(_seconds(1), _seconds(2))
	assert_gt(_seconds(2), _seconds(3))
	for level: int in [1, 2, 3]:
		assert_eq(_fab.build_seconds(level), _seconds(level))


## An arm fitted at any point of a build keeps the share done and speeds up only the rest.
func test_an_arm_fitted_mid_build_keeps_the_share_done_and_never_finishes_the_robot(case: Array = use_parameters([
		[1, [2], 0.05], [1, [2], 0.5], [1, [2], 0.76], [1, [2], 0.99],
		[2, [3], 0.05], [2, [3], 0.5], [2, [3], 0.67], [2, [3], 0.99],
		[1, [2, 3], 0.5], [1, [2, 3], 0.9], [1, [2, 3], 0.999]])) -> void:
	var from: int = case[0]
	var share: float = case[2]
	var st := BotFabricator.state("verdance")
	for l: int in range(1, from):
		assert_true(_arm())
	_fab.tick(0.0)
	assert_eq(st.cur, "scoopie")
	var worked := share * _seconds(from)
	_fab.tick(worked)
	assert_almost_eq(float(st.t), share, 1e-9)
	for to: int in case[1]:
		assert_true(_arm())
		assert_eq(_fab.level(), to)
		assert_almost_eq(float(st.t), share, 1e-9, "the share done is neither lost nor raised")
	_fab.tick(0.0)
	assert_eq(_fab.built_count(), 0, "no robot from the purchase alone")
	var last: int = case[1][-1]
	var left := (1.0 - share) * _seconds(last)
	# In seconds of work the same build would need: with an arm bought late, counting seconds
	# instead of the share would finish it on the spot.
	if worked >= _seconds(last):
		gut.p("level %d at %d%%: %.0f s worked is more than a whole level %d build (%.0f s); %.1f s are still left" % [from, int(share * 100.0), worked, last, _seconds(last), left])
	_fab.set_paused(true)
	_fab.tick(_seconds(1))
	assert_almost_eq(float(st.t), share, 1e-9, "a pause is not work")
	_restart()
	st = BotFabricator.state("verdance")
	assert_almost_eq(float(st.t), share, 1e-9, "a restart is not work")
	assert_eq(_fab.level(), last, "the arm is still fitted, once")
	_fab.tick(_seconds(1))
	assert_eq(_fab.built_count(), 0, "still paused after the restart")
	_fab.set_paused(false)
	_fab.set_mix({})
	if left > 0.02:
		_fab.tick(left - 0.01)
		assert_eq(_fab.built_count(), 0, "not before the rest is done at the new speed")
	_fab.tick(0.02)
	assert_eq(_fab.built_count(), 1, "and not later")
	assert_eq(_ledger.check(), [] as Array[String])


func test_each_arm_is_paid_once_and_survives_restarts_without_a_second_step() -> void:
	var st := BotFabricator.state("verdance")
	var start := {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float()}
	var spent := {"cubes": 0.0, "parts": 0.0}
	st["paused"] = true
	for to: int in [2, 3]:
		var price := _fab.upgrade_cost()
		assert_true(_arm())
		for id: String in price:
			spent[id] += float(price[id])
		for again: int in 3:
			_restart()
			assert_eq(_fab.level(), to)
			assert_eq(_fab.build_seconds(), _seconds(to))
	assert_true(_fab.upgrade_cost().is_empty())
	assert_false(_fab.upgrade(), "no fourth level")
	for id: String in start:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(start[id]) - float(spent[id]), 1e-6)
	# A save that names a level the data does not have is read as the highest one, not past it.
	BotFabricator.state("verdance")["level"] = 9
	assert_eq(_fab.level(), 3)
	assert_eq(_fab.build_seconds(), _seconds(3))
	BotFabricator.state("verdance").erase("level")
	assert_eq(_fab.level(), 1, "an older save without arms builds at the first speed")
	assert_eq(_ledger.check(), [] as Array[String])


func test_an_arm_bought_while_a_finished_robot_waits_adds_no_robot() -> void:
	var st := BotFabricator.state("verdance")
	var ready := [false]
	_fab.spawn_fn = func(_t: String, _tier: int) -> bool:
		if ready[0]:
			_fleet += 1
		return ready[0]
	_fab.tick(0.0)
	_fab.tick(_seconds(1))
	assert_eq(float(st.t), 1.0)
	assert_true(_arm())
	assert_true(_arm())
	_restart()
	_fab.spawn_fn = func(_t: String, _tier: int) -> bool:
		_fleet += 1
		return true
	_fab.set_mix({})
	_fab.tick(0.01)
	assert_eq(_fab.built_count(), 1)
	_fab.tick(_seconds(1))
	assert_eq(_fab.built_count(), 1, "one order, one robot, whatever the arm")
	assert_eq(_ledger.check(), [] as Array[String])


func test_a_listener_hears_the_arm_only_once_it_is_fitted() -> void:
	var price := _fab.upgrade_cost()
	var before := {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float()}
	var heard := []
	var listen := func(id: String, _amount: BigNum) -> void:
		heard.append(id)
		assert_eq(_fab.level(), 2)
		for key: String in price:
			assert_almost_eq(GameState.get_currency(key).to_float(), float(before[key]) - float(price[key]), 1e-6)
	EventBus.currency_changed.connect(listen)
	assert_true(_arm())
	EventBus.currency_changed.disconnect(listen)
	assert_eq(heard, ["cubes", "parts"])


## Random play against a second, independent count of the work done.
func test_random_arms_pauses_and_restarts_match_an_independent_clock(run_seed: int = use_parameters([5, 55, 555, 5555])) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	var st := BotFabricator.state("verdance")
	var share := 0.0   # of the robot on the table
	var level := 1
	var built := 0
	var paused := false
	var arms := 0
	var restarts := 0
	_fab.tick(0.0)
	for step: int in 600:
		var op := rng.randi_range(0, 11)
		match op:
			0:
				paused = not paused
				_fab.set_paused(paused)
			1:
				_restart()
				restarts += 1
				st = BotFabricator.state("verdance")
			2:
				if rng.randf() < 0.08 and level < 3:
					assert_true(_arm())
					level += 1
					arms += 1
			_:
				var dt := rng.randf_range(0.0, 20.0)
				_fab.tick(dt)
				if not paused:
					# The line starts the next robot on the tick after a delivery, with that tick's work.
					share += dt / _seconds(level)
					if share >= 1.0:
						built += 1
						share = 0.0
						_fab.tick(0.0)
		var label := "seed %d step %d" % [run_seed, step]
		assert_eq(_fab.built_count(), built, label)
		assert_almost_eq(float(st.t), minf(share, 1.0), 1e-6, label)
		assert_eq(_fab.level(), level, label)
		if _fab.built_count() != built or absf(float(st.t) - share) > 1e-6:
			break
	gut.p("seed %d: %d robots, %d arms, %d restarts" % [run_seed, built, arms, restarts])
	assert_eq(_ledger.check(), [] as Array[String])
	assert_gt(built, 10)
