class_name VisionPlayer
extends CanvasLayer
## Plays one vision from an old TV, full screen (docs/STORY_VERDANCE.md "Visions on old TVs"):
## static rises over the game, the set of that vision is built behind it a few milliseconds a
## frame, the picture comes through for about 20 seconds, the static takes it back. E or Esc ends it
## at once, whenever; Start on a controller opens the pause menu over it. Lumi keeps still and the
## game's own 3D rests meanwhile. No film starts over it, nor it over one (StoryScene). Everything made here
## is freed at the end.
## The Codex plays the same thing again: VisionPlayer.open(world, id).

signal finished

enum Phase { TUNE, PLAY, OUT, OFF }

const SIZE := Vector2i(1280, 720)
const COVER_S: float = 0.35        # static over the game
const PLACE_DB: float = -8.0        # a recorded background (tv_bed_<scene>)
const OFF_S: float = 0.3           # the picture folding away after a skip or at the end
const STEP_BUDGET_US: int = 6000   # building, per frame
const WARM_AT: Array[float] = [0.02, 0.35, 0.7, 0.98]  # moments drawn once under the static

static var current: VisionPlayer

var world: Node
var id: String = ""
var phase: Phase = Phase.TUNE
var skipped: bool = false
## The worst frame (ms) from the first press to the picture: the hitch the player could feel.
var worst_ms: float = 0.0
var picture_t: float = 0.0

var _def: Dictionary = {}
var _stage: VisionScenes.Stage
var _vp: SubViewport
var _rect: ColorRect
var _mat: ShaderMaterial
var _hint: Control
var _steps: Array[Callable] = []
var _warm: int = 0
var _t: float = 0.0
var _beds: Array[AudioStreamPlayer] = []
var _snow_bed: AudioStreamPlayer
var _hid: Array[CanvasLayer] = []
var _held: bool = false
var _was_no_3d: bool = false
var _main: Viewport
var _done: bool = false
var _off_from: float = 1.0
var _last_us: int = 0
var _length: float = 20.0
var _fixed: float = -1.0  # dev: --vision-hold=S keeps second S of the picture


static func playing() -> bool:
	return is_instance_valid(current) and not current._done


## Starts a vision over `w`; null when one is already up, or a film is.
static func open(w: Node, vision_id: String) -> VisionPlayer:
	if w == null or VisionTvs.vision(vision_id).is_empty() or StoryScene.busy(w):
		return null
	var p := VisionPlayer.new()
	p.world = w
	p.id = vision_id
	current = p
	w.add_child(p)
	return p


func _ready() -> void:
	name = "VisionPlayer"
	layer = 22
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_def = VisionTvs.vision(id)
	_length = float(VisionTvs.cfg().get("length_s", 20.0))
	if DevHooks.has("vision-hold"):
		_fixed = DevHooks.get_f("vision-hold", 10.0)
	_main = get_viewport()
	_was_no_3d = _main.disable_3d
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://art/shaders/vision_crt.gdshader") as Shader
	_mat.set_shader_parameter("snow", 1.0)
	_still_picture()
	Settings.changed.connect(_still_picture)
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.own_world_3d = true
	_vp.msaa_3d = _main.msaa_3d  # as the game's own view: another kind of view wants every pipeline made again
	_vp.positional_shadow_atlas_size = 0
	_vp.handle_input_locally = false
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_mat.set_shader_parameter("pic", _vp.get_texture())
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.add_child(_rect)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.modulate.a = 0.0
	add_child(black)
	_cover = black
	var prompt := PromptLabel.new(tr("{interact}  [k]/ Esc  [/k]turn it off"), 14, Color(0.82, 0.82, 0.78))
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 44)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(prompt)
	_hint = prompt
	MouseClose.add(self, tr("Skip"), close)
	StorySfx.ensure()
	StorySfx.prewarm_vision(str(_def.get("scene", "")))
	Audio.hush_music("vision")
	if Audio.has_sound("tv_on"):
		Audio.play("tv_on")
	else:
		Audio.play("click", 0.7, -8.0)
	_lock(true)
	_last_us = Time.get_ticks_usec()


var _cover: Control


func _still_picture() -> void:
	_mat.set_shader_parameter("calm", 1.0 if Settings.calm_light() else 0.0)


func _exit_tree() -> void:
	_done = true
	_let_go()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and current == self:
		current = null


# --- Time -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _done:
		return
	var now: int = Time.get_ticks_usec()
	var ms: float = (now - _last_us) / 1000.0
	_last_us = now
	if _busy_screen():
		return  # a screen came up over it (the pause menu when the window loses focus): wait
	if _held:
		_lock(true)  # closing that screen gave the controls back
	delta = minf(delta, 0.1)
	_t += delta
	match phase:
		Phase.TUNE: _tune(ms)
		Phase.PLAY: _play(delta)
		Phase.OUT: _out()
		Phase.OFF: _switch_off()
	_mix(delta)


## Static over the game while the set is built and drawn once from four moments.
func _tune(ms: float) -> void:
	if _t > 0.05:
		worst_ms = maxf(worst_ms, ms)
		if ms > 50.0:
			print("[visions]   a frame of %.0f ms (%d parts left, %d of its moments drawn)" % [ms, _steps.size(), floori(_warm / 2.0)])
	var c: float = clampf(_t / COVER_S, 0.0, 1.0)
	_cover.modulate.a = c
	if c >= 1.0 and not _main.disable_3d:
		_cover_game(true)
	if _stage == null:
		if c < 0.5:
			return
		_stage = VisionScenes.make(str(_def.get("scene", "")))
		if _stage == null:
			push_warning("[visions] no scene for %s" % id)
			close()
			return
		_wait_for(_ask_shaders)
		_stage.calm = Settings.reduced_motion
		_stage.length_s = _length
		_vp.add_child(_stage)
		_stage.cam.current = true
		_steps = _stage.steps()
		return
	if _waiting:
		return  # the workers compile; the static goes on moving
	if not _steps.is_empty():
		var t0: int = Time.get_ticks_usec()
		while not _steps.is_empty():
			(_steps.pop_front() as Callable).call()
			if Time.get_ticks_usec() - t0 > STEP_BUDGET_US:
				break
		if _steps.is_empty():
			_wait_for(Callable())  # now the pipelines of every mesh it made
		return
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _warm < WARM_AT.size() * 2:
		if _warm % 2 == 0:
			_stage.tick(WARM_AT[floori(_warm / 2.0)] * _length)
		_warm += 1
		return
	_stage.tick(0.0 if _fixed < 0.0 else _fixed)
	if _t >= float(VisionTvs.cfg().get("tune_in_s", 1.6)):
		phase = Phase.PLAY
		_slip()
		_t = 0.0
		_start_beds()
		print("[visions] %s tuned in, longest frame %.1f ms" % [id, worst_ms])


var _waiting: bool = false


## Holds the building back until the worker threads have caught up. A shader or a pipeline that is
## not ready when it is drawn stops the whole game: on a first play that was 3 s.
func _wait_for(ask: Callable) -> void:
	_waiting = true
	if ask.is_valid():
		await ask.call()
	if DisplayServer.get_name() != "headless":
		await StoryScene.frame(self)
		await StoryScene.frame(self)
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED  # the bare set has been drawn; the rest when it is ready
		await _workers_idle()
	_waiting = false


## Resolves when no worker is still at something queued before this call (at most 12 s): the pool
## starts its tasks in order, so a worker that has run one of these is done with what it had.
func _workers_idle() -> void:
	var n: int = OS.get_processor_count()
	var lock := Mutex.new()
	var seen: Dictionary = {}
	var t0: int = Time.get_ticks_msec()
	while seen.size() < n - 1 and Time.get_ticks_msec() - t0 < 12000:
		var job: int = WorkerThreadPool.add_group_task(func(_i: int) -> void:
			OS.delay_msec(2)  # asleep, so the other free workers take the rest
			lock.lock()
			seen[OS.get_thread_caller_id()] = true
			lock.unlock(), n, n, false, "vision shaders")
		while not WorkerThreadPool.is_group_task_completed(job):
			await StoryScene.frame(self)
		WorkerThreadPool.wait_for_group_task_completion(job)


## Everything the set reads, off the main thread (the TV has most of it already; the Codex has not).
func _ask_shaders() -> void:
	if not BuildBudget.threads_ok():
		return
	var left := PackedStringArray()
	for p: String in VisionScenes.files(str(_def.get("scene", ""))):
		if ResourceLoader.exists(p) and ResourceLoader.load_threaded_request(p) == OK:
			left.append(p)
	for p: String in left:
		while ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await StoryScene.frame(self)
		var r: Resource = ResourceLoader.load_threaded_get(p)
		if r:
			_kept.append(r)
			if r is Shader:
				r.get_rid()  # starts its compile on a worker


var _kept: Array[Resource] = []


func _play(delta: float) -> void:
	picture_t += delta
	var at: float = picture_t if _fixed < 0.0 else _fixed
	_stage.tick(at)
	var fade: float = float(VisionTvs.cfg().get("fade_s", 1.4))
	var s: float = maxf(1.0 - picture_t / fade, 0.0)
	if _fixed < 0.0:
		s = maxf(s, clampf((picture_t - (_length - fade)) / fade, 0.0, 1.0))
	_mat.set_shader_parameter("snow", smoothstep(0.0, 1.0, s))
	_hint.modulate.a = 1.0 - smoothstep(4.0, 5.5, picture_t)
	if picture_t >= _length and _fixed < 0.0:
		phase = Phase.OUT
		_t = 0.0
		_slip()
		_mat.set_shader_parameter("snow", 1.0)


## The channel slipping in and out, when it has been recorded.
func _slip() -> void:
	if Audio.has_sound("tv_slip"):
		Audio.play("tv_slip")


func _out() -> void:
	if _t >= float(VisionTvs.cfg().get("static_out_s", 1.3)) - OFF_S:
		_turn_off()


## Ends it now. Anything already shown counts as seen (the TV marks it when it is tuned in).
func close() -> void:
	if _done or phase == Phase.OFF:
		return
	skipped = phase != Phase.OUT
	_turn_off()


func _turn_off() -> void:
	phase = Phase.OFF
	if Audio.has_sound("tv_off"):
		Audio.play("tv_off")
	_t = 0.0
	_off_from = _cover.modulate.a
	_hint.visible = false
	_cover_game(false)


func _switch_off() -> void:
	var u: float = clampf(_t / OFF_S, 0.0, 1.0)
	_mat.set_shader_parameter("power", 1.0 - u)
	_cover.modulate.a = _off_from * (1.0 - smoothstep(0.35, 1.0, u))
	if u >= 1.0:
		_end()


func _end() -> void:
	if _done:
		return
	_done = true
	_let_go()
	finished.emit()
	queue_free()


# --- The game underneath -------------------------------------------------------------------------

func _let_go() -> void:
	_cover_game(false)
	if _held:
		_lock(false)
	Audio.unhush_music("vision")
	Audio.hold_world("vision", false)


## The game's own 3D, HUD and sounds rest while the picture covers them.
func _cover_game(on: bool) -> void:
	if on == _covered:
		return
	_covered = on
	if is_instance_valid(_main):
		_main.disable_3d = true if on else _was_no_3d
	if on:
		_hid = HoloFrame.hide_hud(get_tree(), layer)
		_holds_toasts = not Subtitles.film_holds_toasts
		if _holds_toasts:
			Subtitles.film_hold(true)
		Audio.hold_world("vision", true)
		_snow_bed = _bed("static", 0)
	else:
		HoloFrame.show_hud(_hid)
		_hid = []
		if _holds_toasts:
			Subtitles.film_hold(false)
		_holds_toasts = false
		Audio.hold_world("vision", false)


var _covered: bool = false
var _holds_toasts: bool = false


## Lumi stands still and the camera with him; the world's keys wait (sphere_input.gd reads eggs._tv).
## Never handed back while a film holds them: that film gives them back itself.
func _lock(on: bool) -> void:
	_held = on
	if not is_instance_valid(world):
		return
	var eggs: Variant = world.get("eggs")
	if is_instance_valid(eggs) and (eggs as Object).get("_tv") in [null, self]:
		(eggs as Object).set("_tv", self if on else null)
	if not on and StoryScene.busy(world):
		return
	var patch: Variant = world.get("patch")
	if is_instance_valid(patch) and patch.get("cine_hold") != null:
		patch.set("cine_hold", on)
	StoryScene.set_input(world, not on)


func _busy_screen() -> bool:
	var so: Variant = world.get("orbit") if is_instance_valid(world) else null
	return is_instance_valid(so) and (so as Object).has_method("any_screen_open") and bool((so as Object).call("any_screen_open"))


func _input(event: InputEvent) -> void:
	if _done or _busy_screen():
		return
	if _t < 0.25 and phase == Phase.TUNE:
		return  # the press that tuned it in
	for a: String in ["interact", "ui_cancel"]:
		if Settings.just_pressed(event, a):
			get_viewport().set_input_as_handled()
			close()
			return


func _unhandled_input(event: InputEvent) -> void:
	if not _done and not _busy_screen():
		StoryScene.swallow(get_viewport(), event)


# --- Sound -----------------------------------------------------------------------------------------

func _bed(kind: String, i: int) -> AudioStreamPlayer:
	var b: Array = StorySfx.vision_beds(kind)[i]
	var st: AudioStream = StorySfx.vision_recording("tv_hiss") if kind == "static" else null
	if st == null and StorySfx.vision_ready(kind):
		st = StorySfx.vision_bed(str(b[0]))
	return _bed_of(st, float(b[1])) if st else null


func _bed_of(st: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.bus = "SFX"
	p.volume_db = -60.0
	p.set_meta("db", db)
	add_child(p)
	p.play()
	return p


func _start_beds() -> void:
	var kind: String = str(_def.get("scene", ""))
	var place: AudioStream = StorySfx.vision_recording("tv_bed_" + kind)
	if place:
		_beds.append(_bed_of(place, PLACE_DB))
	for i: int in StorySfx.vision_beds(kind).size():
		if place and bool(StorySfx.vision_beds(kind)[i][2]):
			continue  # the recording is the background; what is timed to the picture still plays
		var p: AudioStreamPlayer = _bed(kind, i)
		if p:
			if picture_t > 0.0:
				p.seek(picture_t)  # made too late for the start: it joins the picture where that is now
			_beds.append(p)


func _mix(delta: float) -> void:
	var snow: float = float(_mat.get_shader_parameter("snow"))
	var off: float = 1.0 - clampf(_t / OFF_S, 0.0, 1.0) if phase == Phase.OFF else 1.0
	if _snow_bed == null and _covered:
		_snow_bed = _bed("static", 0)
	if _snow_bed:
		_fade(_snow_bed, (0.1 + 0.9 * snow) * off, delta)
	if phase == Phase.PLAY and _beds.is_empty():  # another vision's sounds were still being made
		var kind: String = str(_def.get("scene", ""))
		StorySfx.prewarm_vision(kind)
		if StorySfx.vision_ready(kind):
			_start_beds()
	for p: AudioStreamPlayer in _beds:
		_fade(p, (1.0 - snow) * off, delta)


func _fade(p: AudioStreamPlayer, to: float, delta: float) -> void:
	var v: float = move_toward(float(p.get_meta("v", 0.0)), to, delta * 4.0)
	p.set_meta("v", v)
	p.volume_db = float(p.get_meta("db")) + linear_to_db(maxf(v, 0.001))
