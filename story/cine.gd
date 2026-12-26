class_name Cine
extends Node
## A short letterboxed story beat in the game world (used by the Bloom Core memories).
## begin() takes the camera, HUD and controls; end() always hands them back (also if the node is
## freed early). Space / A pauses, Esc / B skips. On skip `skipped` turns true and hold() returns true, so a
## beat written as `if await c.hold(2.0): return` stops at once; the owner then calls end().
## open_stage() puts a SpaceStage (the off-world sets) full screen under the letterbox; prepare_stage()
## builds it beforehand, so the game doesn't stop for it.

signal ended
## Every drawn frame while the beat lives. Wait on this, not on the tree's process_frame: when the
## world is left in the middle of a beat, a wait on the tree wakes a script that is already gone.
signal frame

var world: Node
var cam: Camera3D
var stage: SpaceStage
var skipped: bool = false
var running: bool = false

var _prev_cam: Camera3D
var _layer: CanvasLayer
var _stage_layer: CanvasLayer
var _fade: ColorRect
var _cap: Label
var _bars: Array[ColorRect] = []
var _vignette: TextureRect
var _restored: bool = false
var _holding_rewards := false
var _pauser: StoryPause


## Hold one frame of a camera move when motion is reduced. The film's
## own clock still drives its actors, captions, pauses and skip points.
static func camera_move(lens: Camera3D, pose: Callable, seconds: float) -> Tween:
	if Settings.reduced_motion:
		pose.call(1.0)
		return null
	pose.call(0.0)
	var move := lens.create_tween()
	move.tween_method(pose, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return move


static func _bring_in(bar: ColorRect, top: bool) -> void:
	var edge := "offset_bottom" if top else "offset_top"
	var height := 70.0 if top else -70.0
	if Settings.reduced_motion:
		bar.set(edge, height)
		bar.modulate.a = 0.0
		bar.create_tween().tween_property(bar, "modulate:a", 1.0, 0.6)
	else:
		bar.create_tween().tween_property(bar, edge, height, 0.6)


func begin() -> void:
	running = true
	add_to_group(StoryScene.FILMS)
	get_tree().process_frame.connect(frame.emit)
	# The crew keeps working under a live film. Reserve the subtitle
	# space for the dialogue, then deliver any queued rewards on return.
	_holding_rewards = not Subtitles.film_holds_toasts
	if _holding_rewards:
		Subtitles.film_hold(true)
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	_layer.add_child(root)
	_vignette = TextureRect.new()
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 1.0)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.15, 0.1, 0.02, 0.0))
	grad.set_color(1, Color(0.15, 0.1, 0.02, 0.6))
	grad.add_point(0.5, Color(0.15, 0.1, 0.02, 0.0))  # the corners only: from the middle on it lay over all as a brown haze
	g.gradient = grad
	_vignette.texture = g
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.visible = false
	root.add_child(_vignette)
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bar)
		_bars.append(bar)
		_bring_in(bar, top)
	_cap = UITheme.label("", 18, Color(0.92, 0.94, 0.96))
	_cap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_cap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cap.offset_top = -64
	_cap.offset_bottom = -30
	_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_cap)
	var skip := UITheme.label("", 12, Color(1, 1, 1, 0.45))
	Settings.bind_text(skip, func() -> String: return StoryPause.hint())
	_pauser = StoryPause.new()
	_layer.add_child(_pauser)
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -260
	skip.offset_top = 24
	StoryPause.dress(skip, 0.45)
	root.add_child(skip)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)
	_set_player_enabled(false)
	if world.get("hud") != null:
		world.hud.visible = false
	if world.get("music") != null:
		world.music.set_cinematic(true)
	_prev_cam = get_viewport().get_camera_3d()
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.far = 900.0
	world.add_child(cam)
	if _prev_cam:
		cam.global_transform = _prev_cam.global_transform
	cam.current = true


## Warm memory look: a soft sepia vignette over everything.
func memory_tint(on: bool) -> void:
	_vignette.visible = on


## Starts building the stage out of sight, a piece a frame, while the beat goes on. `only`: the one set the beat
## shows ("" = all). Then `await stage_built(set)` once the screen is black, and open_stage().
func prepare_stage(only: String = "", orbit_only: bool = false) -> void:
	_add_stage(only, orbit_only, true)
	_stage_layer.visible = false
	stage.set_live(false)
	stage.raise()  # goes on by itself


## Waits until this set stands. True if the beat was skipped.
func stage_built(id: String) -> bool:
	while not skipped and not stage.has_set(id):
		await StoryScene.frame(self)
	return skipped


## Shows the prepared stage, or builds one here and now.
func open_stage(orbit_only: bool = false) -> SpaceStage:
	if stage == null:
		_add_stage("", orbit_only, false)
	_stage_layer.visible = true
	stage.set_live(true)
	get_viewport().disable_3d = true
	return stage


## Lets the stage draw a few frames under the black: its first ones are slow, and a fade running over them
## would jump.
func settle() -> void:
	for i: int in 3:
		if not skipped:
			await StoryScene.frame(self)


func _add_stage(only: String, orbit_only: bool, in_pieces: bool) -> void:
	_stage_layer = CanvasLayer.new()
	_stage_layer.layer = 2
	add_child(_stage_layer)
	stage = SpaceStage.new()
	stage.only = only
	stage.orbit_only = orbit_only
	stage.in_pieces = in_pieces
	_stage_layer.add_child(stage)


func close_stage() -> void:
	get_viewport().disable_3d = false
	if _stage_layer and is_instance_valid(_stage_layer):
		_stage_layer.queue_free()
	_stage_layer = null
	stage = null


## [intro2] Narration goes to the game's one subtitle line (one line at a time, at the bottom).
func caption(t: String) -> void:
	_cap.text = ""
	if t != "":
		Subtitles.say(t, "")


func wren(t: String, stage_n: int = 2) -> void:
	if world.get("wren") != null:
		world.wren.line_started.emit(t, stage_n)
	else:
		Subtitles.say(t, "wren")


func fade_to(a: float, dur: float) -> void:
	_fade.create_tween().tween_property(_fade, "color:a", a, dur)


## Waits s seconds; true if the beat was skipped.
func hold(s: float) -> bool:
	if skipped:
		return true
	# Frame by frame, not one timer: Esc ends the wait at once (a 4.6 s hold used to run out first,
	# so "skip" seemed to do nothing and was pressed again). The clock is the timer's: it runs behind
	# the pause menu and stands still while the film is paused (StoryPause: Engine.time_scale 0).
	var t: float = 0.0
	while (t < s or _line_late(t - s)) and not skipped:
		await frame
		t += get_process_delta_time()
	return skipped


## With "Subtitles stay" longer, the picture waits for the line that is up (20 s at most).
func _line_late(over: float) -> bool:
	return over < 20.0 and Subtitles.hold_now() > 1.0 and is_instance_valid(Subtitles.current) and Subtitles.current.is_busy()


## Fade out, hand everything back, fade in, free. With reveal off the screen stays black and the beat is not
## freed: the owner puts the next picture over it, then frees it.
func end(reveal: bool = true) -> void:
	if not running:
		return
	# The last shot can finish well before WREN's final caption. Keep the
	# advertised pause and skip controls live until the fade actually starts.
	var subs: Subtitles = Subtitles.current
	if subs and is_instance_valid(subs):
		var waited: float = 0.0
		while subs.is_busy() and waited < 25.0 * Subtitles.hold_now() and not skipped:
			await frame
			waited += get_process_delta_time()
		if skipped:
			subs.clear()
	_pauser.set_paused(false)
	running = false
	fade_to(1.0, 0.35)
	await StoryScene.wait(self, 0.4)
	_restore()
	if not reveal:
		ended.emit()
		return
	fade_to(0.0, 0.6)
	for b: ColorRect in _bars:
		b.visible = false
	_cap.visible = false
	_vignette.visible = false
	await StoryScene.wait(self, 0.65)
	_release_rewards()
	ended.emit()
	queue_free()


func _restore() -> void:
	if _restored:
		return
	_restored = true
	close_stage()
	var modal: bool = world.has_method("any_modal_open") and world.any_modal_open()
	if _prev_cam and is_instance_valid(_prev_cam) and not modal:
		_prev_cam.current = true
	if cam and is_instance_valid(cam):
		cam.queue_free()
	cam = null
	if world.get("hud") != null:  # also under an open menu: the HUD hides its own content until that closes (HUD._on_modal)
		world.hud.visible = true
	if world.get("music") != null:
		world.music.set_cinematic(false)
	if not modal:
		_set_player_enabled(true)


func _release_rewards() -> void:
	if _holding_rewards:
		_holding_rewards = false
		Subtitles.film_hold(false)


func _exit_tree() -> void:
	# The scene is out of the tree for a frame before it is freed: a beat woken then has no tree to ask.
	if get_tree().process_frame.is_connected(frame.emit):
		get_tree().process_frame.disconnect(frame.emit)
	_release_rewards()
	if running and not _restored:
		_restore()


## Keys and buttons come here before any screen's _unhandled_input. A film made by a node that is older
## than the world's screens heard them last: the map opened over it. A screen that is up keeps its own.
func _shortcut_input(event: InputEvent) -> void:
	if not StoryScene.screen_over(world):
		_unhandled_input(event)


func _unhandled_input(event: InputEvent) -> void:
	if not running or skipped:
		# Skipped or fading out, the film still owns the screen until _restore: a second Esc opened
		# the pause menu behind the fade, _restore then saw a menu and left the HUD hidden for good.
		if _layer != null and not _restored:
			_swallow(event)
		return
	# [intro2] Space / A pauses and resumes; Esc / B skips.
	if StoryPause.is_pause_event(event):
		get_viewport().set_input_as_handled()
		_pauser.toggle()
	elif StoryPause.is_skip_event(event):
		get_viewport().set_input_as_handled()
		_pauser.set_paused(false)
		skipped = true
		Audio.stop_film_cues()
	else:
		_swallow(event)


## The world's keys (Codex, map, workbench, Command view, goals) do nothing behind the film: they
## opened their screens over it, and the film then ended under a menu (tests/test_cine_keys.gd).
func _swallow(event: InputEvent) -> void:
	if StoryScene.is_press(event):
		get_viewport().set_input_as_handled()


func _set_player_enabled(on: bool) -> void:
	StoryScene.set_input(world, on)
