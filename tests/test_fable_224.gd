extends GutTest


func test_old_receipts_and_unreceipted_looks() -> void:
	var old := GameState.to_dict().duplicate(true)
	var missing := 0
	var checked := 0
	for version in [5, 6, 7]:
		for mask in 8:
			GameState.new_game()
			LockerCabinet.provision_landing_yard("verdance")
			var look := LumiStyle.current()
			LumiStyle.set_value(look, "paint", LumiStyle.swatch_color(LumiStyle.swatch("midnight")))
			if mask & 1:
				GameState.flags.style_bought = ["swatch:midnight"]
			if mask & 2:
				GameState.flags.style_earned = ["swatch:copper"]
			if mask & 4:
				LumiStyle.set_current(look)
				LumiStyle.save_look(0, look, "Old paint")
			var payload := GameState.to_dict()
			payload.version = version
			GameState.from_dict(SaveManager.migrate(JSON.parse_string(JSON.stringify(payload))))
			var profile := CradleMode.default_profile()
			CradleMode.LockerItems.archive(profile, GameState.flags)
			for trip in 2:
				GameState.flags = {}
				CradleMode.LockerItems.restore(JSON.parse_string(JSON.stringify(profile)), GameState.flags, GameState.stats)
				assert_eq(LumiStyle.swatch_unlocked("midnight"), bool(mask & 1))
				assert_eq(LumiStyle.swatch_unlocked("copper"), bool(mask & 2))
				assert_false(LumiStyle.swatch_unlocked("white"))
				if mask & 4:
					assert_eq(LumiStyle.look(0).get("name"), "Old paint")
					if not LumiStyle.allowed(LumiStyle.look(0)):
						missing += 1
				CradleMode.LockerItems.archive(profile, GameState.flags)
				checked += 1
	print("F224 transfers=", checked, " saved looks blocked=", missing)
	GameState.from_dict(old)


func test_thresholds_before_b3b816c8() -> void:
	var saved := GameState.flags
	var gaps := 0
	for level in range(1, 13):
		GameState.flags = {"locker_owned": true, "lumi": {"level": level}}
		var legacy := preload("res://systems/fable/f224/legacy.gd")
		legacy.preserve(GameState.flags, false)
		assert_false(GameState.flags.has("style_earned"))
		for item in [["swatch", "sky", 2], ["eye_shape", "round", 3], ["swatch", "white", 5]]:
			var unlocked := LumiStyle.swatch_unlocked(item[1]) if item[0] == "swatch" else LumiStyle.option_unlocked(item[0], item[1])
			if level >= item[2] and not unlocked:
				gaps += 1
		legacy.preserve(GameState.flags, true)
		legacy.preserve(GameState.flags, true)
		assert_eq(LumiStyle.swatch_unlocked("sky"), level >= 2)
		assert_eq(LumiStyle.option_unlocked("eye_shape", "round"), level >= 3)
		assert_eq(LumiStyle.swatch_unlocked("white"), level >= 5)
		assert_false(LumiStyle.swatch_unlocked("midnight"))
		assert_lte(GameState.flags.style_earned.size(), 3)
	print("F224 historical unlock gaps=", gaps)
	assert_gt(gaps, 0)
	GameState.flags = saved
