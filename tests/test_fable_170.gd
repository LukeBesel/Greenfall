extends GutTest


func test_suspend_clock_discontinuities() -> void:
	var old := GameState.to_dict().duplicate(true)
	var was_loading := Loader.active
	var trials := 0
	for jump in [-86400, -60, 0, 60, 86400]:
		for active in [0.0, 0.5, 0.99]:
			GameState.new_game()
			var f: BotFabricator = autofree(BotFabricator.new())
			var built := []
			f.spawn_fn = func(id: String, _tier: int) -> bool:
				built.append(id)
				return true
			f.cap = 5
			f.count_fn = func() -> int: return built.size()
			var st := BotFabricator.state("verdance")
			st.merge({"built": true, "paused": false, "cur": "scoopie", "t": active,
				"paid": BotFabricator.robot_cost("scoopie", "verdance")}, true)
			var save := GameState.to_dict().duplicate(true)
			save.saved_unix = Time.get_unix_time_from_system() - jump
			GameState.from_dict(JSON.parse_string(JSON.stringify(save)))
			st = BotFabricator.state("verdance")
			Loader.active = true
			f._process(absf(float(jump)))
			assert_eq(float(st.t), active)
			assert_true(built.is_empty())
			Loader.active = false
			var remaining: float = f.build_seconds() * (1.0 - active)
			f._process(remaining * 0.5)
			assert_true(built.is_empty())
			f._process(remaining * 0.5 + 0.001)
			assert_eq(built, ["scoopie"])
			assert_eq(st.cur, "")
			trials += 1
	print("F170 clock and progress combinations=", trials)
	Loader.active = was_loading
	GameState.from_dict(old)
