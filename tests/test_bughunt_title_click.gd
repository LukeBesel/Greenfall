extends GutTest
## A click on CONTINUE while the loading screen faded off the title did nothing: the fading picture
## still caught the mouse, and the title just stayed. Real mouse events, through the window.

var _args: Dictionary
var _enabled: bool
var _mouse: int
var _title: Node


func before_each() -> void:
	_args = DevHooks.args
	_enabled = SaveManager.enabled
	_mouse = Input.mouse_mode
	DevHooks.args = {"menu": "1", "menu-long-save": "1"}
	_title = (load(LoadingScreen.TITLE_SCENE) as PackedScene).instantiate()
	add_child(_title)
	var t0: int = Time.get_ticks_msec()
	while (_title.get("_ui") == null or bool(_title.get("building"))) and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame


func after_each() -> void:
	Loader.release(self)
	_title.free()  # its fade stops with it: no game is loaded
	Tunes.set_context("none")  # the title's song too, or the tests after this one hear it
	Tunes.stop()
	await Loader.wait_done()
	DevHooks.args = _args
	SaveManager.enabled = _enabled
	Input.mouse_mode = _mouse as Input.MouseMode


## The loading screen as it is once `path` stands under it, held there until release().
func _cover(path: String) -> void:
	Loader.hold(self)
	Loader.set("_path", path)
	Loader.set("_fading_out", false)
	Loader.set("_alpha", 1.0)
	Loader.set("_stage", 3)
	(Loader.get("_root") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	Loader.active = true
	Loader.visible = true


func _click(b: Button) -> void:
	var at: Vector2 = b.get_global_transform_with_canvas() * (b.size * 0.5)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)


## How often a button was pressed from now on. What CONTINUE does next depends on the profile.
func _presses(b: Button) -> Array[int]:
	var n: Array[int] = [0]
	b.pressed.connect(func() -> void: n[0] += 1)
	return n


func _to_the_fade() -> void:
	Loader.release(self)
	while int(Loader.get("_stage")) == 3:
		await get_tree().process_frame
	await get_tree().process_frame


func test_a_click_on_continue_in_the_fade_onto_the_title_counts() -> void:
	_cover(LoadingScreen.TITLE_SCENE)
	await wait_process_frames(2)
	var n: Array[int] = _presses(_title.get("_continue"))
	_click(_title.get("_continue"))
	assert_eq(n[0], 0, "nothing starts under the loading picture")
	await _to_the_fade()
	assert_true(Loader.busy(), "the picture is still fading")
	_click(_title.get("_continue"))
	assert_eq(n[0], 1, "CONTINUE takes the click")


func test_settings_too() -> void:
	_cover(LoadingScreen.TITLE_SCENE)
	await _to_the_fade()
	_click((_title.get("_menu_box") as Node).get_node("Settings") as Button)
	assert_true((_title.get("_settings") as Control).visible, "SETTINGS opens")


func test_the_fade_onto_the_game_still_holds_the_mouse() -> void:
	_cover("res://scenes/slice.tscn")
	await _to_the_fade()
	assert_true(Loader.busy())
	var n: Array[int] = _presses(_title.get("_continue"))
	_click(_title.get("_continue"))
	assert_eq(n[0], 0)
