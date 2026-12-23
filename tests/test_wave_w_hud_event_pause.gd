extends GutTest
## The event display (banner, marker, streak) leaves the screen with the rest of the HUD when a menu
## stops the game, and comes back when play goes on.

var _mode: int
var _radio: Subtitles


func before_each() -> void:
	_mode = Settings.hud_mode
	_radio = Subtitles.current if is_instance_valid(Subtitles.current) else null
	Settings.hud_mode = Settings.HudMode.MINIMAL
	Subtitles.current = null


func after_each() -> void:
	get_tree().paused = false
	Settings.hud_mode = _mode
	Subtitles.current = _radio


func test_the_event_banner_is_gone_under_a_menu_that_stops_the_game() -> void:
	var work: WorldEvents = autofree(WorldEvents.new())
	work.streak = Streak.new(WorldEvents.cfg()["streak"])
	work.active = {"id": "wildlife_visit", "name": "Wildlife Visit", "hint": "Find the visitor", "progress": "30 m", "left": 90.0}
	var ev := EventHUD.new()
	ev.events = work
	add_child_autofree(ev)
	ev._process(0.1)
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
