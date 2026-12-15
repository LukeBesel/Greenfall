extends GutTest

const Drop := preload("res://systems/fable/f225/placed_paint.gd")


func test_droughts_and_pending_pickups() -> void:
	var original := GameState.flags
	var maximum := 0
	var placed := 0
	for mask in 8:
		var owned := []
		for i in 3:
			if mask & (1 << i):
				owned.append("swatch:" + str(Drop.PAINT[i]))
		GameState.flags = {"locker_owned": true, "style_bought": owned}
		var baseline := []
		for visit in 65:
			var found := LumiStyle.find_paint()
			if found != "":
				baseline.append(found)
		GameState.flags = {"locker_owned": true, "style_bought": owned}
		var collected := []
		var last := 0
		for visit in range(1, 66):
			var id := Drop.place(GameState.flags, visit)
			if id.is_empty():
				continue
			placed += 1
			maximum = maxi(maximum, visit - last)
			last = visit
			GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
			assert_false(LumiStyle.swatch_unlocked(id))
			assert_eq(Drop.take(GameState.flags, visit, false), "")
			assert_eq(Drop.take(GameState.flags, visit + 1, true), "")
			assert_eq(Drop.place(GameState.flags, visit + 1), "")
			collected.append(Drop.take(GameState.flags, visit, true))
			assert_eq(Drop.take(GameState.flags, visit, true), "")
			assert_true(LumiStyle.swatch_unlocked(id))
		assert_eq(collected, baseline)
		assert_eq(collected.size(), 3 - owned.size())
	print("F225 placements=", placed, " max gap=", maximum)
	assert_eq(maximum, 26)
	GameState.flags = {"locker_owned": true, "paint_search": 40}
	assert_eq(LumiStyle.find_paint(), "")
	assert_eq(Drop.place(GameState.flags, 41), "copper")
	GameState.flags.style_bought = ["swatch:copper"]
	assert_eq(Drop.take(GameState.flags, 41, true), "midnight")
	GameState.flags = original
