extends GutTest
## The event display (banner, marker, streak) leaves the screen with the rest of the HUD when a menu
## stops the game or the rocket's list opens, and comes back when play goes on.

var _mode: int
var _radio: Subtitles
var _mouse: Input.MouseMode


func before_each() -> void:
	_mode = Settings.hud_mode
	_radio = Subtitles.current if is_instance_valid(Subtitles.current) else null
	_mouse = Input.mouse_mode
	Settings.hud_mode = Settings.HudMode.MINIMAL
	Subtitles.current = null


func after_each() -> void:
	get_tree().paused = false
	Settings.hud_mode = _mode
	Subtitles.current = _radio
	Input.mouse_mode = _mouse


## The display during an event, one frame old.
func _during_an_event() -> EventHUD:
	var work: WorldEvents = autofree(WorldEvents.new())
	work.streak = Streak.new(WorldEvents.cfg()["streak"])
	work.active = {"id": "wildlife_visit", "name": "Wildlife Visit", "hint": "Find the visitor", "progress": "30 m", "left": 90.0}
	var ev := EventHUD.new()
	ev.events = work
	add_child_autofree(ev)
	ev._process(0.1)
	return ev


func test_the_event_banner_is_gone_under_a_menu_that_stops_the_game() -> void:
	var ev := _during_an_event()
	assert_true(ev._banner.is_visible_in_tree(), "the event is announced in play")

	# As PauseMenu.open_menu: the game stands still in the same moment, so the display gets no frame
	# of its own to hide in.
	get_tree().paused = true
	EventBus.ui_modal_changed.emit(true)
	assert_false(ev._banner.is_visible_in_tree(), "no banner under the menu")
	assert_false(ev._marker.is_visible_in_tree(), "no marker under the menu")
	assert_false(ev._streak.is_visible_in_tree(), "no streak under the menu")

	get_tree().paused = false
	EventBus.ui_modal_changed.emit(false)
	ev._process(0.1)
	assert_true(ev._banner.is_visible_in_tree(), "back with the game")


## The list leaves the game running, so the display has frames of its own behind it.
func test_the_event_banner_stays_away_behind_the_rockets_list() -> void:
	var ev := _during_an_event()
	var picker: RocketPicker = add_child_autofree(RocketPicker.new())
	picker.entries_fn = func() -> Array: return [{"site": 7, "name": "B", "km": 2.0, "fare": 0.0}]
	picker.open()
	assert_false(get_tree().paused, "the game goes on behind the list")
	ev._process(0.1)
	ev._process(0.1)
	assert_false(ev._banner.is_visible_in_tree(), "no banner behind the list")
	assert_false(ev._marker.is_visible_in_tree(), "no marker behind the list")
	picker.close()
	ev._process(0.1)
	assert_true(ev._banner.is_visible_in_tree(), "back when it closes")
