extends "res://tests/test_event_save.gd"
const Ferry := preload("res://systems/field_relics.gd")
const USB := preload("res://systems/usb_clues.gd")

func orders(left: Array, prefix: Array = []) -> Array:
	if left.is_empty(): return [prefix]
	var result := []
	for item in left:
		var rest := left.duplicate()
		rest.erase(item)
		result.append_array(orders(rest,prefix+[item]))
	return result

func test_replay_unordered_rewards() -> void:
	var old := GameState.currencies
	var cd: String = Treasures.cds("verdance")[0].cd
	for legacy in [true,false]:
		for order in orders(["lenses","fare","echo","usb"]):
			GameState.flags = {"has_signal_finder":true,"has_baler":true} if legacy else {}
			GameState.currencies = {}
			var w := _world()
			var ev := _events(w)
			ev._process(0.1)
			if legacy: assert_true(ev.start("rare_part_signal",true))
			for item in order:
				assert_true(USB.remember(cd,Vector3.UP) if item=="usb" else Ferry.reward(item))
				ev = _reload(w,ev)
				assert_false(USB.remember(cd,Vector3.UP) if item=="usb" else Ferry.reward(item))
			assert_eq(Codex.count("relics"),3)
			assert_eq(GameState.get_currency("parts").to_float(),30.0)
			assert_true(USB.found(cd))
			assert_false(Tunes.is_found(cd))
			ev.active = {}
	GameState.currencies = old
