extends GutTest
## What a new level paid stands over the tool dock for a few seconds and nowhere else. Those seconds
## wait while the dock is off the screen (map, flight, film, a base's arrival title).

class Yard extends Node:
	var hud: HUD

var _radio: Subtitles
var _mode: int
var _yard: Yard
var _dock: Hotbar


func before_each() -> void:
	_radio = Subtitles.current if is_instance_valid(Subtitles.current) else null
	Subtitles.current = null
	_mode = Settings.hud_mode
	Settings.hud_mode = Settings.HudMode.MINIMAL
	_yard = Yard.new()
	add_child_autofree(_yard)
	_yard.hud = HUD.new()
	_yard.hud.process_mode = Node.PROCESS_MODE_DISABLED
	_yard.add_child(_yard.hud)
	_dock = _yard.hud.hotbar


func after_each() -> void:
	Settings.hud_mode = _mode
	Subtitles.current = _radio


func test_a_level_reached_behind_the_map_is_shown_when_the_map_closes() -> void:
	_yard.hud.visible = false  # as the map, the flight and the films do
	_dock._on_leveled(10, "+50 cubes")
	_dock._process(Hotbar.LVL_S + 1.0)
	assert_true(_dock.celebrating(), "nobody has seen it yet")
	_yard.hud.visible = true
	_dock._process(0.5)
	assert_almost_eq(_dock._lvl_t, Hotbar.LVL_S - 0.5, 0.001, "its whole time on the screen")
	_dock._process(Hotbar.LVL_S)
	assert_false(_dock.celebrating(), "and then it goes")


func test_a_level_reached_on_landing_waits_for_the_arrival_title() -> void:
	_dock._on_leveled(11, "+60 cubes")
	_yard.hud.hold_corner(5.0, true)
	_dock._process(Hotbar.LVL_S + 1.0)
	assert_true(_dock.celebrating(), "the title has the screen")
	_yard.hud.hold_corner(0.0)
	_dock._process(Hotbar.LVL_S + 1.0)
	assert_false(_dock.celebrating())


func test_with_the_hud_switched_off_the_moment_does_not_wait_for_ever() -> void:
	_dock.visible = false  # HUD._apply_mode in the mode Hidden
	_dock._on_leveled(12, "+70 cubes")
	_dock._process(Hotbar.LVL_S + 1.0)
	assert_false(_dock.celebrating())
