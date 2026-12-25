extends GutTest
## The ten woken landmarks one can play with (planet/planets/anvil/fun/machines_a.gd).

const Part := preload("res://planet/planets/anvil/fun/machines_a.gd")
const Props := preload("res://planet/planets/anvil/fun/machines_a_props.gd")
const SITES: Array[int] = [1, 2, 3, 4, 5, 6, 10, 11, 12, 13]
const MARKS: Array[String] = ["sound", "puff", "on", "off"]


static func _acts(i: int) -> Array:
	return [Part.table(i)["wake"]] + (Part.table(i)["acts"] as Array)


func test_every_site_has_a_wake_show_of_5_to_10_seconds_and_three_acts() -> void:
	for i: int in SITES:
		var t: Dictionary = Part.table(i)
		assert_eq((t["acts"] as Array).size(), 3, "site %d" % i)
		assert_gt((t["first"] as Array).size(), 0, "site %d" % i)
		assert_true(Props.PRESS.has(str(t["kind"])), "site %d" % i)
		assert_between(_length(t["wake"]), 5.0, 10.5, "site %d wakes" % i)
		for act: Array in t["acts"]:
			assert_between(_length(act), 3.0, 14.0, "site %d acts" % i)


static func _length(act: Array) -> float:
	var end: float = 0.0
	for step: Array in act:
		end = maxf(end, float(step[0]) + (0.0 if str(step[1]) in MARKS else float(step[4])))
	return end


func test_every_step_names_a_piece_that_is_there_and_a_sound_the_game_has() -> void:
	for i: int in SITES:
		var rig: Node3D = Props.rig(i)
		for act: Array in _acts(i):
			for step: Array in act:
				var called: String = step[2]
				if not called.begins_with("@"):
					assert_not_null(rig.find_child(called, true, false), "site %d: %s" % [i, called])
				if str(step[1]) == "sound":
					var takes: Array = (AnvilFun.data("machines_a")["sounds"] as Dictionary).get(str(step[3]), [step[3]])
					assert_true(str(takes[0]) == "" or Audio.has_sound(str(takes[0])), str(takes[0]))
		rig.free()


## The game's own list of surprises asks AnvilFun: only a machine that is moving holds the others back.
func test_only_a_moving_machine_is_a_surprise() -> void:
	var fun := AnvilFun.new()
	var part: FunPart = Part.new()
	fun.parts["machines_a"] = part
	assert_false(fun.surprise_on())
	part.set("busy", true)
	assert_true(fun.surprise_on())
	part.free()
	fun.free()


## Any act may follow any other, so each has to bring its pieces home.
func test_every_act_ends_as_it_began() -> void:
	for i: int in SITES:
		for act: Array in _acts(i):
			var last: Dictionary = {}
			for step: Array in act:
				if not str(step[1]) in MARKS + ["glow", "fade"]:
					var key: String = "%s %s" % [step[2], step[1]]
					var end: float = float(step[0]) + float(step[4])
					if not last.has(key) or end >= float(last[key][0]):
						last[key] = [end, float(step[3])]
			for key: String in last:
				var op: String = key.get_slice(" ", 1)
				var at: float = float(last[key][1])
				var home: bool = is_equal_approx(at, 1.0) if op.begins_with("s") else (is_zero_approx(fmod(at, 360.0)) if op.begins_with("r") else is_zero_approx(at))
				assert_true(home or key.begins_with("Ball"), "site %d: %s ends at %s" % [i, key, at])
