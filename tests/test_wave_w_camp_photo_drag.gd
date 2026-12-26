extends GutTest
## Photo mode turns its camera while a mouse button is held. It reads the mouse where nothing sends it a
## release in place of a lost one: let go in another window, or after Esc had closed photo mode, the
## camera turned with every move of a free mouse until the next click.


class StubPatch extends Node3D:
	var model: PatchModel


class StubWorld extends Node3D:
	var patch: StubPatch
	var hud: CanvasLayer
	var sky_director: SkyDirector
	var launching: bool = false


var _stats: Dictionary
var _mouse: Input.MouseMode


func before_each() -> void:
	_stats = GameState.stats
	_mouse = Input.mouse_mode
	GameState.stats = GameState.stats.duplicate(true)


func after_each() -> void:
	GameState.stats = _stats
	Input.mouse_mode = _mouse


## The small world of tests/test_photo_mode.gd.
func _photo_mode() -> PhotoMode:
	var w := StubWorld.new()
	add_child_autofree(w)
	w.patch = StubPatch.new()
	w.add_child(w.patch)
	w.patch.model = PatchModel.new()
	w.patch.add_child(w.patch.model)
	w.hud = CanvasLayer.new()
	w.add_child(w.hud)
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = PhysicalSkyMaterial.new()
	env.sky = sky
	var sun := DirectionalLight3D.new()
	w.add_child(sun)
	w.sky_director = SkyDirector.new()
	w.add_child(w.sky_director)
	w.sky_director.setup(env, sun)
	w.sky_director.time_of_day = 0.4
	w.sky_director._apply()
	var pm := PhotoMode.new()
	pm.world = w
	add_child_autofree(pm)
	return pm


func _button(pm: PhotoMode, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = Vector2(-50, -50)  # clear of the panel, wherever it stands
	pm._unhandled_input(ev)


## How far the camera is asked to turn when the mouse moves.
func _turned(pm: PhotoMode) -> float:
	var before := pm._t_yaw
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(100, 0)
	ev.screen_relative = Vector2(100, 0)
	pm._unhandled_input(ev)
	return absf(pm._t_yaw - before)


func test_a_button_let_go_in_another_window_turns_nothing() -> void:
	var pm := _photo_mode()
	pm.open()
	for away: int in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_button(pm, true)
		assert_gt(_turned(pm), 0.0, "with the button held it turns")
		pm.notification(away)
		assert_eq(_turned(pm), 0.0, "back in the game the mouse is free")
	pm.close()


func test_photo_mode_opens_with_no_button_held() -> void:
	var pm := _photo_mode()
	pm.open()
	_button(pm, true)
	assert_gt(_turned(pm), 0.0, "with the button held it turns")
	pm.close()
	_button(pm, false)  # let go after Esc
	pm.open()
	assert_eq(_turned(pm), 0.0, "opened again, the mouse is free")
	pm.close()
