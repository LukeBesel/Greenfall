extends GutTest
## [v2map] Owner note 40: travel is only at the rocket. The solar-system map opened as a map has no
## Launch button; opened from the rocket (travel mode) it does. The rocket's list (ui/rocket_picker.gd)
## offers the hubs it is given and hands the pick back.

var _profile: Dictionary
var _flags: Dictionary
var _persist: bool


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_flags = GameState.flags.duplicate(true)
	_persist = CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	(Homeward.state()["pct"] as Dictionary)["verdance"] = 1.0
	(Homeward.state()["pct"] as Dictionary)["ochre"] = 0.3


func after_each() -> void:
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	GameState.flags = _flags


func _texts(n: Node) -> Array:
	var out: Array = []
	for b: Node in n.find_children("*", "Button", true, false):
		out.append((b as Button).text)
	return out


func test_map_view_has_no_launch() -> void:
	var m := SystemMap.new()
	add_child_autofree(m)
	m.open_map()
	m._select(1)
	assert_false(_texts(m._cards).has("Launch"), "a map, not a launcher")
	m.close_map()
	m.open_map(false, true)
	m._select(1)
	m._rebuild_cards()
	assert_true(m.travel)
	assert_false(_texts(m._cards).has("Launch from the rocket pad"), "travel mode offers the real launch")
	m.close_map()


func test_picker_lists_hubs_and_hands_back_the_pick() -> void:
	var p := RocketPicker.new()
	add_child_autofree(p)
	p.entries_fn = func() -> Array: return [{"site": 3, "name": "Brindle", "km": 1.2}, {"site": 5, "name": "Moss", "km": 2.5}]
	watch_signals(p)
	p.open()
	assert_eq(p.offered_sites(), [3, 5])
	var fly: Array = p._list.find_children("*", "Button", true, false)
	assert_eq(fly.size(), 2, "one Fly button per hub, no planets before the system opens")
	(fly[1] as Button).pressed.emit()
	assert_signal_emitted_with_parameters(p, "picked", [5])
	assert_false(p.is_open)


func test_travel_prioritizes_the_drive_then_the_only_destination_and_keeps_the_survey_local() -> void:
	var m := SystemMap.new()
	add_child_autofree(m)
	Homeward.state().pct = {}
	m.open_map(false, true)
	assert_eq(m.selected, 0, "no other world known")
	m.close_map()
	Homeward.state().pct.verdance = 0.16
	m.open_map(false, true)
	assert_eq(m.selected, 1, "Ochre's drive is still offered first")
	m.close_map()
	Homeward.state().drive = 5
	m.open_map(false, true)
	assert_eq(m.selected, 1, "already paid, the same route is ready")
	assert_false((m._first as Button).disabled)
	m.close_map()
	m.open_map()
	assert_eq(m.selected, 0, "the ordinary map opens on the local world")
	m.close_map()
	Homeward.state().pct.ochre = 0.30
	Homeward.mark_beat(Homeward.leave_story_beat(1))  # Ochre's story has come to its way onward
	m.open_map(false, true)
	assert_eq(m.selected, 0, "multiple destinations leave the choice to the player")
	m.close_map()


func test_telescope_sighting_keeps_the_only_flight_until_the_next_chart() -> void:
	Homeward.state().pct = {"verdance": 1323.0 / 8726.0, "ochre": 0.0}
	Homeward.state().drive = 5
	Homeward.make_planet_world(1)
	assert_true(Homeward.spot(2))
	assert_eq(Homeward.discovered_count(), 3)
	var m := SystemMap.new()
	add_child_autofree(m)
	m.on_here = func() -> void: pass
	for here: int in [0, 1]:
		CradleMode.profile.current = here
		m.open_map(false, true)
		assert_eq(m.selected, 1 - here, "offer the only flight in either direction")
		assert_eq(m._first.text, tr("Launch"))
		assert_false(m._first.disabled)
		m.close_map()
	Homeward.state().pct.ochre = 1374.0 / 5499.0
	Homeward.mark_beat(Homeward.leave_story_beat(1))  # Ochre's story has come to its way onward
	assert_eq(m._rocket_destination(1), 0)
	m.open_map(false, true)
	m._select(2, true)
	assert_true(m._first.disabled, "a sighting gives no free passage")
	assert_false(m._accept_hint.visible, "no confirm prompt on a blocked launch")
	m.close_map()
	await get_tree().process_frame  # Zoom replaced the hint. Let PromptLabel free its old glyph and text.
	m.open_map(false, true)
	assert_eq(m.selected, 2, "keep an explicit choice, even while reading its requirement")
	assert_true(m._first.disabled)
	assert_true(m._accept_hint.visible, "a blocked world can still be inspected")
	m.close_map()
	Homeward.state().pct.ochre = 1375.0 / 5499.0
	var fresh := SystemMap.new()
	add_child_autofree(fresh)
	fresh.open_map(false, true)
	assert_eq(fresh.selected, 1, "two real routes now, leave the choice open")
	fresh._select(2)
	assert_false(fresh._first.disabled)
	fresh.close_map()
	Homeward.make_planet_world(2)
	Homeward.state().pct.ochre = 0.10
	assert_eq(SystemMap.launch_blocker(null, 2), "", "older visited slots keep their route")
	var loaded := SystemMap.new()
	autofree(loaded)
	assert_eq(loaded._rocket_destination(1), 1, "a previously visited world is still a real choice")



class DepartureWorld extends Node:
	var objectives: Objectives


func test_onward_card_selects_the_unlocked_world_until_the_player_chooses() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile.current = 1
	Homeward.state().drive = 5
	Homeward.mark_beat(Homeward.leave_story_beat(1))  # Ochre's story has come to its way onward
	var w := DepartureWorld.new()
	add_child_autofree(w)
	w.objectives = autofree(Objectives.new())
	w.objectives.revealed = true
	w.objectives._home_route = Objectives._onward_flight()
	var m := SystemMap.new()
	add_child_autofree(m)
	m.world = w
	assert_eq(m._rocket_destination(1), 2, "match Fly to Tidewell")
	m._rocket_choice = 0
	assert_eq(m._rocket_destination(1), 0, "a manual choice wins")
	m._rocket_choice = -1
	Homeward.state().pct.ochre = 0.10
	assert_ne(m._rocket_destination(1), 2, "stale card cannot bypass the chart")


func test_a_long_list_refits_when_the_screen_gets_smaller_under_it() -> void:
	var root := get_tree().root
	var size0 := root.size
	var scale0 := Settings.ui_scale
	root.size = Vector2i(1500, 1000)
	var p := RocketPicker.new()
	add_child_autofree(p)
	p.entries_fn = func() -> Array: return range(9).map(func(i: int) -> Dictionary: return {"site": i, "name": "Base", "km": 1.0, "offer": "Something", "state": "Awake"})
	p.open()
	await wait_process_frames(3)
	root.size = Vector2i(1280, 720)
	Settings.ui_scale = 1.25
	Settings.apply_ui_scale()
	await wait_process_frames(4)
	assert_true(root.get_visible_rect().encloses((p._hint.get_parent() as Control).get_global_rect()), "title to key strip on screen: %s in %s" % [(p._hint.get_parent() as Control).get_global_rect(), root.get_visible_rect()])
	p.close()
	Settings.ui_scale = scale0
	Settings.apply_ui_scale()
	root.size = size0
