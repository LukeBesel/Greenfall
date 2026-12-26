extends GutTest
## The dot over a robot (BotSign). Lucas, 26 Dec 2026: "the dots color represent the type of bot unless issue or
## exclamation", and nothing about it flashes.

const STATES := [CrewTalk.WORK, CrewTalk.MOVE, CrewTalk.CARRY, CrewTalk.IDLE, CrewTalk.HELLO]


func _badge(type_id: String, role: String) -> BotBadge:
	var b := BotBadge.new()
	add_child_autofree(b)
	b.setup(role, 1.2, 0, type_id)
	return b


func test_a_type_keeps_its_colour_whatever_it_does() -> void:
	for t: Dictionary in Economy.robot_cfg["types"]:
		var b := _badge(str(t["id"]), "clean" if t["role"] == "any" else str(t["role"]))
		b.set_state(CrewTalk.WORK)
		var own := b._lamp.tint
		for state: int in STATES:
			b.set_state(state)
			assert_eq(b._lamp.tint, own, "%s in state %d" % [t["id"], state])
		b.set_role("water")
		assert_eq(b._lamp.tint, own, "%s lent to another job" % t["id"])
		b.set_state(CrewTalk.HELP)
		assert_ne(b._lamp.tint, own, "%s calls for help" % t["id"])


func test_types_of_different_jobs_differ_in_colour_and_shape() -> void:
	var jobs := {}
	for t: Dictionary in Economy.robot_cfg["types"]:
		jobs[str(t["role"])] = true
	var shapes := {}
	for a: String in jobs:
		assert_true(BotSign.HEART.has(a), a)
		shapes[BotSign.HEART[a]] = true
		assert_gt(ColorCheck.delta_e(BotBadge.role_color(a), BotSign.PROBLEM), 12.0, "%s is not the colour of a problem" % a)
		for b: String in jobs:
			if a < b:
				assert_gt(ColorCheck.delta_e(BotBadge.role_color(a), BotBadge.role_color(b)), 5.0, "%s and %s" % [a, b])
	assert_eq(shapes.size(), jobs.size(), "one shape each")


func test_nothing_flashes() -> void:
	var b := _badge("scoopie", "clean")
	for state: int in STATES + [CrewTalk.HELP]:
		b.set_state(state)
		b._lamp.step(100.0)
		var was: Dictionary = b._lamp._now.duplicate()
		var tint := b._lamp.tint
		for k: int in 60:
			b._lamp.step(1.0 / 30.0)
			assert_eq(b._lamp._now, was, "it holds still in state %d" % state)
		assert_eq(b._lamp.tint, tint)


func test_the_call_for_help_comes_softly() -> void:
	var b := _badge("scoopie", "clean")
	b.set_state(CrewTalk.WORK)
	b._lamp.step(100.0)
	b.set_state(CrewTalk.HELP)
	b._lamp.step(1.0 / 30.0)
	assert_between(float(b._lamp._now["mark"]), 0.01, 0.4)
	b._lamp.step(100.0)
	assert_eq(float(b._lamp._now["mark"]), 1.0)


## A square once showed around the robots: a flat card that thick air or its own picture gave away. The drawn
## check is tools/bot_signs.gd; this one holds the two lines that keep the dot's card out of sight.
func test_its_card_never_shows() -> void:
	var code: String = BotSign.SHADER.code
	assert_true(code.contains("fog_disabled"), "air does not tint the card")
	assert_false(code.contains("blend_add"))
	assert_true(code.contains("* (1.0 - smoothstep(0.90, 1.0, r));"), "the rim is clear")
