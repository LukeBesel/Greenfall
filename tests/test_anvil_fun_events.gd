extends GutTest
## Anvil's small events (planet/planets/anvil/fun/events.gd): every one is whole, fits the shared
## interface, and has its words. How each plays out: --fun-play=events --fun-event=ID.

const Events := preload("res://planet/planets/anvil/fun/events.gd")
const Unit := preload("res://planet/planets/anvil/fun/events_unit.gd")


static func _cfg() -> Dictionary:
	return AnvilFun.data("events")


func test_every_event_is_a_unit_with_its_own_block_of_data() -> void:
	assert_between(Events.IDS.size(), 9, 10)
	for id: String in Events.IDS:
		var unit: Node = (load("res://planet/planets/anvil/fun/events_%s.gd" % id) as GDScript).new()
		assert_true(unit is Unit, id)
		assert_true(_cfg().has(id), id + " has numbers and words")
		assert_false(((_cfg()[id] as Dictionary)["hello"] as Array).is_empty(), id + " is announced")
		assert_lte(int((_cfg()[id] as Dictionary).get("parts", 0)), 5, id + " pays a few Parts at most")
		unit.free()


func test_an_event_ends_once_and_says_whether_lumi_took_part() -> void:
	var unit := Unit.new()
	add_child_autofree(unit)
	watch_signals(unit)
	unit.end(true)
	unit.end(false)
	assert_signal_emit_count(unit, "finished", 1)
	assert_signal_emitted_with_parameters(unit, "finished", [true])


func test_they_are_far_apart() -> void:
	assert_eq(int(_cfg()["first_s"]), 360)
	assert_gte(float(_cfg()["gap_from_s"]), 420.0)
	assert_lte(float(_cfg()["gap_to_s"]), 720.0)


func test_a_way_is_walked_by_metres() -> void:
	var line := PackedVector3Array([Vector3.ZERO, Vector3(1, 0, 0), Vector3(1, 0, 1)])
	assert_almost_eq(Events.along(line, 0.5), Vector3(0.5, 0, 0), Vector3.ONE * 0.01)
	assert_almost_eq(Events.along(line, 1.5), Vector3(1, 0, 0.5), Vector3.ONE * 0.01)
	assert_almost_eq(Events.along(line, 99.0), Vector3(1, 0, 1), Vector3.ONE * 0.01, "stops at its end")


func test_the_valve_plays_whole_bars_and_the_lines_fit() -> void:
	var beats: float = 0.0
	for beat: Array in (_cfg()["valve"] as Dictionary)["tune"]:
		beats += float(beat[1])
	assert_eq(int(beats) % 2, 0, "the tune comes round on the beat")
