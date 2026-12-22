extends GutTest
## F208. Precedence between the story goal, the yard marker, the player's waypoint and Juno's clue
## pin, and what stays behind after Continue (tools/fable/f208/pin_search.gd; docs/fable/F208.md).

const Search := preload("res://tools/fable/f208/pin_search.gd")
const Clues := preload("res://systems/usb_clues.gd")

var s: RefCounted


func before_each() -> void:
	s = Search.new()
	s.setup()


func after_each() -> void:
	s.give_back()


func _play(trace: Array) -> void:
	s.start()
	for a: String in trace:
		s.act(a)


func test_pin_ownership_search() -> void:
	for on_centre: bool in [false, true]:
		s.x_on_centre = on_centre
		var r: Dictionary = s.search(7)
		print("[f208] CD %s: %d states, %d moves" % ["on a block's middle" if on_centre else "off the middle", r.states, r.edges])
		var keys: Array = r.first.keys()
		keys.sort()
		for f: String in keys:
			print("[f208]   %s <- %s" % [f, " > ".join(r.first[f])])
		assert_eq(r.first.has("the player's own waypoint was moved or cleared by the game"), on_centre, "a waypoint set by hand is safe unless the CD lies exactly on a block's middle")
		assert_false(r.first.has("Juno's pin still points at a CD that was collected"))
		assert_false(r.first.has("Juno's pin lost its tie to the clue: it will not clear when the CD is collected"))
		assert_true(r.first.has("a clue was read, its CD is not collected, and no pin points at it"))
		assert_eq(r.first.has("the player's own waypoint is still recorded as Juno's clue pin"), on_centre)


## The shortest traces, replayed by hand.
func test_minimal_traces() -> void:
	# 1. Two clues, one pin: the second clue is spent and never gets a pin.
	_play(["read_a", "read_b", "collect_a", "poll"])
	assert_eq(Waypoint.personal_point(), Vector3.ZERO, "A's pin cleared on collection")
	assert_true(Clues.found(s.cd_b), "B's clue is spent")
	assert_false(Clues.remember(s.cd_b, Search.Q), "and cannot be read again")
	# 2. Pressing the waypoint key on the block Juno pinned clears the clue pin.
	_play(["read_a", "key_x", "poll"])
	assert_eq(Waypoint.personal_point(), Vector3.ZERO, "the player asked for a waypoint there and has none")
	assert_false(GameState.flags.has(Clues.PIN))
	# 3. The player's own waypoint is never replaced by a clue, also through Continue.
	_play(["key_q", "continue", "read_a", "poll", "collect_a", "poll", "continue"])
	assert_true(Waypoint.personal_point().is_equal_approx(Search.Q))
	# 4. Juno's pin survives Continue with its tie and clears on collection after it.
	_play(["read_a", "continue", "poll"])
	assert_true(Waypoint.personal_point().is_equal_approx(Search.X))
	assert_true(GameState.flags.get(Clues.PIN) is Dictionary)
	s.act("collect_a")
	s.act("continue")
	s.act("poll")
	assert_eq(Waypoint.personal_point(), Vector3.ZERO)
	# 5. Only when the CD lies exactly on a block's middle: the player re-sets a waypoint on that
	# very spot (clear, then key), it is still taken for Juno's, and collecting the CD clears it.
	s.x_on_centre = true
	_play(["read_a", "key_clear", "key_x", "poll"])
	assert_eq(s.owner, "player")
	assert_true(GameState.flags.get(Clues.PIN) is Dictionary, "stale record")
	s.act("collect_a")
	s.act("poll")
	assert_eq(Waypoint.personal_point(), Vector3.ZERO, "the player's waypoint is cleared by the game")


class World extends Node3D:
	var patch: Node3D


## Story goal against the yard marker at the very same spot, set and cleared in turn, with the
## markers created in either order (a Continue rebuilds them).
func test_story_marker_outranks_the_yard_marker(lead_first: bool = use_parameters([true, false])) -> void:
	var world := World.new()
	add_child_autofree(world)
	var parent_lead := _ObjectivesStub.make()
	world.add_child(parent_lead)
	var lead := Waypoint.new()
	var yard := Waypoint.new()
	if lead_first:
		parent_lead.add_child(lead)
		world.add_child(yard)
	else:
		world.add_child(yard)
		parent_lead.add_child(lead)
	assert_true(lead.is_lead())
	assert_false(yard.is_lead())
	var spot := Vector3(10, 0, 0)
	for round: int in 6:
		lead.set_target(spot if round % 2 == 0 else null)
		yard.set_target(spot)
		assert_eq(yard.yields(), round % 2 == 0, "round %d: the yard marker waits exactly while the story has a place" % round)
		assert_false(lead.yields())
	lead.set_target(spot)
	yard.set_target(null)
	assert_false(lead.yields())


class _ObjectivesStub:
	static func make() -> Node:
		var n: Node = Objectives.new()
		n.set_process(false)
		return n


## The rare signal's diamond landing exactly on the story badge is moved off it, not drawn on top.
func test_signal_diamond_at_the_goals_exact_screen_point_moves_aside() -> void:
	var frame := Rect2(56, 56, 1168, 608)
	for at: Vector2 in [Vector2(640, 360), Vector2(100, 100), Vector2(1200, 640)]:
		var badge := Rect2(at - Vector2(25, 22), Vector2(50, 64))
		var c: Vector2 = Waypoint.Badge.clear_position(at, frame, [badge])
		assert_true(c.is_finite(), "a place exists at %s" % at)
		assert_false(badge.has_point(c), "the diamond is off the badge at %s" % at)
