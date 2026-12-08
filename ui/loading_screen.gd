class_name LoadingScreen
extends CanvasLayer
## [intro2] The loading screen (autoload "Loader"). Covers every scene load: startup, New Game /
## Continue, back to the title, rocket travel between districts and world travel.
## Why: on the owner's Mac build the window showed a flat purple screen and froze before the title.
## The purple was the project's default clear colour (0.55, 0.45, 0.7) showing while the first
## scene loaded and its shaders compiled with nothing drawn yet (the menu's sky and materials
## were still compiling). Now the clear colour and boot splash are near-black, and this screen
## draws from the first frame while:
##   1. the scene loads on a thread (ResourceLoader.load_threaded_request),
##   2. it is instanced; [leftovers] the district builds across frames (a BuildBudget is open:
##      systems/build_budget.gd), the bar shows its real progress and Lumi keeps moving,
##   3. ShaderWarmup draws every material in the new scene once, off-screen behind this cover,
##      for a few frames so the first gameplay frames neither hitch nor flash,
## then it fades out. [opening] The picture (owner, 8 Dec: the old one was "not up to par"; his
## style reference is a warm golden-hour waterfront): Verdance from orbit at golden hour, a huge
## dusty limb with a low sun behind it, green spreading over the lit land as the load goes on and
## a small cyan light (Lumi) at the green's edge; "GREENFALL", a hairline bar and one status line.
## One shader (ui/loading_planet.gdshader) on a full-screen rect; the words on this canvas. The
## 3D LoadingVignette stays dormant; animation steps are capped per frame, so a long build slice
## slows the drift for a frame instead of making it jump.
##   Loader.goto("res://scenes/slice.tscn")      # instead of change_scene_to_file
##   Loader.reload()                              # instead of reload_current_scene
##   await Loader.wait_done()                    # e.g. the intro starts once the cover is gone

signal done

const BG := Color(0.018, 0.022, 0.032)
const RED := Color(0.8, 0.15, 0.14)
const RED_DARK := Color(0.55, 0.1, 0.1)
const WHITE := Color(0.95, 0.93, 0.9)
const GLOW := Color(1.0, 0.33, 0.5)
const CREAM := Color(0.95, 0.92, 0.85)
const BAR_W: float = 560.0
const TITLE_TOP: float = 28.0  # [qafix] px between the screen top and the title's cap line
const MIN_SHOW_S: float = 1.1
const LUMI_SCALE: float = 1.6
const ANIM_DT_MAX: float = 1.0 / 30.0  # [v1menu] most animation per frame: no jumps after a stall
const PLANET_R: float = 64.0
const RING_R: float = 92.0
const ORBIT := Vector2(170.0, 52.0)  # Lumi's orbit radii (an ellipse seen from slightly above)
const SKY_TOP := Color(0.02, 0.03, 0.07)
const SKY_BOTTOM := Color(0.06, 0.05, 0.11)
const SEA := Color(0.1, 0.36, 0.42)
const LAND := Color(0.36, 0.6, 0.3)
const ATMO := Color(0.55, 0.85, 1.0)
const PLANET_SHADER := preload("res://ui/loading_planet.gdshader")
## [opening] Title, status line and hairline bar (warm white on the golden-hour picture).
const INK := Color(0.96, 0.92, 0.85)
const HAIR_W: float = 260.0

var active: bool = false
## Displayed (smoothed) progress 0..1 and the target it eases toward.
var shown: float = 0.0
var target: float = 0.0

var _root: Control
var _canvas: Control
var _status: Label
var _alpha: float = 0.0
var _fading_out: bool = false
var _path: String = ""
var _stage: int = 0  # 0 idle, 1 threaded load, 2 instancing, 3 warm-up, 4 fade out
var _threaded: bool = false  # [v12load] the scene file loads on loader threads (not headless: BuildBudget.threads_ok)
var _t: float = 0.0
var _shown_ms: int = 0
var _warm: ShaderWarmup
var _stars: PackedVector3Array = PackedVector3Array()  # x, y in 0..1 of the screen; z = phase
var _orbit_a: float = 0.0
var _blink: float = 0.0
var _blink_wait: float = 2.0
var _scene_changed: bool = false
var _tip: int = 0
var _vignette: LoadingVignette
var _sky: ColorRect
var _sky_mat: ShaderMaterial
## Longest gap between two loader frames during this load (ms), and when the last frame ran.
var max_stall_ms: float = 0.0
var _stall_stage: int = 0
var _last_frame_us: int = 0
var _build_frames: int = -1
var _build_still: int = 0


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	# [opening] The picture: Verdance from orbit at golden hour (ui/loading_planet.gdshader).
	_sky = ColorRect.new()
	_sky.color = BG
	_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = PLANET_SHADER
	_sky.material = _sky_mat
	_root.add_child(_sky)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_bar)
	_root.add_child(_canvas)
	_status = UITheme.label("", 14, Color(CREAM, 0.6))
	_status.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_status.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.offset_top = -120
	_status.offset_bottom = -96
	_status.visible = false  # [opening] its text is drawn under the title (see _draw_bar)
	_root.add_child(_status)
	visible = false
	get_tree().scene_changed.connect(func() -> void: _scene_changed = true)


func busy() -> bool:
	return active


## Resolves once the cover is gone (immediately if nothing is loading).
func wait_done() -> void:
	while active:
		await done


func reload() -> void:
	var cur: Node = get_tree().current_scene
	goto(cur.scene_file_path if cur and cur.scene_file_path != "" else "res://scenes/slice.tscn")


## Load and switch to a scene behind the loading screen.
func goto(path: String) -> void:
	if active and _stage in [1, 2]:
		return
	_path = path
	if _warm:
		_warm.queue_free()
		_warm = null
	var cur: Node = get_tree().current_scene
	if cur and not _is_boot():
		cur.process_mode = Node.PROCESS_MODE_DISABLED  # the old scene stops while it is covered
	active = true
	_fading_out = false
	_stage = 1
	_t = 0.0
	_shown_ms = Time.get_ticks_msec()
	max_stall_ms = 0.0
	_last_cpu_us = 0  # [v5load]
	_max_cpu_us = 0
	_last_frame_us = 0
	shown = 0.0
	target = 0.03
	_scene_changed = false
	_tip = randi()
	_reset_pieces()
	_ensure_vignette()
	_status.text = _status_text(0)
	visible = true
	if _alpha <= 0.0:
		_alpha = 1.0 if get_tree().current_scene == null or _is_boot() else 0.0
	_apply_alpha()
	_threaded = BuildBudget.threads_ok()
	var err: int = ResourceLoader.load_threaded_request(path, "PackedScene", true) if _threaded else OK
	if err != OK:
		push_warning("[loader] threaded request failed for %s (%d), loading directly" % [path, err])
		_threaded = false
	if not _threaded:
		_stage = 2
	print("[loader] loading %s" % path)


func _is_boot() -> bool:
	var cur: Node = get_tree().current_scene
	return cur != null and cur.scene_file_path == "res://scenes/boot.tscn"


func _status_text(stage: int) -> String:
	match stage:
		0: return tr("Loading")
		1: return tr("Setting the scene")
		2: return tr("Warming up")
	return ""


## [pod2] The 3D street scene above the bar (built on first use; skipped headless).
func _ensure_vignette() -> void:
	if DisplayServer.get_name() == "headless" or DevHooks.has("loader-2d") or not DevHooks.has("loader-3d"):
		return  # [v1menu] dormant: the 2D orbit picture is the loading screen (--loader-3d for the old one)
	if _vignette == null:
		_vignette = LoadingVignette.new()
		_vignette.set_anchors_preset(Control.PRESET_CENTER)
		_vignette.offset_left = -560
		_vignette.offset_right = 560
		_vignette.offset_top = -300
		_vignette.offset_bottom = 60
		_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_vignette)
		_root.move_child(_vignette, 1)  # above the backdrop, under the bar
	else:
		_vignette.reset()


func _apply_alpha() -> void:
	_root.modulate.a = _alpha
	visible = _alpha > 0.001


func _process(delta: float) -> void:
	if not visible and not active:
		return
	if active:
		var now_us: int = Time.get_ticks_usec()
		if _last_frame_us > 0:
			if (now_us - _last_frame_us) / 1000.0 > max_stall_ms:
				max_stall_ms = (now_us - _last_frame_us) / 1000.0
				_stall_stage = _stage
		_last_frame_us = now_us
		if BuildBudget.lap_on:  # [v5load] --load-report: the main thread's own CPU time per frame (a busy box inflates wall time)
			var cpu: int = BuildBudget.cpu_us()
			if _last_cpu_us > 0 and cpu - _last_cpu_us > _max_cpu_us:
				_max_cpu_us = cpu - _last_cpu_us
				_cpu_stage = _stage
				if _max_cpu_us > 100000:
					print("[loader] a %.0f ms (cpu) frame; last build yield: %s" % [_max_cpu_us / 1000.0, BuildBudget.last_at])
			_last_cpu_us = cpu
	var real: float = delta / maxf(Engine.time_scale, 0.0001)  # [intro2] pacing in real seconds
	real = minf(real, 0.1)
	_t += real
	if not _fading_out and _alpha < 1.0:
		_alpha = minf(1.0, _alpha + real / 0.25)
		_apply_alpha()
	match _stage:
		1:
			var prog: Array = []
			var st: int = ResourceLoader.load_threaded_get_status(_path, prog)
			if prog.size() > 0:
				target = maxf(target, 0.04 + 0.14 * float(prog[0]))
			if st == ResourceLoader.THREAD_LOAD_LOADED and _alpha >= 1.0:
				_stage = 2
				target = maxf(target, 0.18)
			elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				push_warning("[loader] threaded load failed for %s, loading directly" % _path)
				_stage = 2
		2:
			# Let the bar reach the "building" mark, draw one frame, then instance (this frame
			# blocks while the new scene's _ready builds everything).
			target = maxf(target, 0.2)
			if shown >= 0.18 or _t > 4.0:
				_status.text = _status_text(1)
				_stage = 5
		5:
			_stage = 6
			var ps: PackedScene = ResourceLoader.load_threaded_get(_path) as PackedScene if _threaded else null
			if ps == null:
				ps = load(_path) as PackedScene
			var tree := get_tree()
			tree.paused = false
			BuildBudget.begin(tree)  # [leftovers] the new scene may build across frames
			_build_frames = -1
			_build_still = 0
			if ps:
				tree.change_scene_to_packed(ps)
			else:
				tree.change_scene_to_file(_path)
		6:
			if _scene_changed and get_tree().current_scene != null and _still_building():
				target = maxf(target, 0.2 + 0.65 * BuildBudget.current.progress())
			elif _scene_changed and get_tree().current_scene != null:
				BuildBudget.end()
				_stage = 3
				target = maxf(target, 0.86)
				_status.text = _status_text(2)
				_warm = ShaderWarmup.new()
				add_child(_warm)
				_warm.start(get_tree().current_scene)
		3:
			var wk: float = _warm.progress() if _warm else 1.0
			target = maxf(target, 0.86 + 0.12 * wk)
			var min_ok: bool = (Time.get_ticks_msec() - _shown_ms) / 1000.0 >= (0.0 if _headless() else MIN_SHOW_S)
			if (_warm == null or _warm.finished()) and min_ok:
				target = 1.0
				if shown >= 0.985 or _headless():
					_stage = 4
					_fading_out = true
					if _warm:
						_warm.queue_free()
						_warm = null
					print("[loader] ready in %d ms, longest frame %.0f ms (ending in stage %s) (%s)" % [Time.get_ticks_msec() - _shown_ms, max_stall_ms, ["idle", "load", "pre-build", "warm-up", "fade", "switch", "build"][_stall_stage], _path])
					if BuildBudget.lap_on:  # [v5load]
						print("[loader] longest frame by main-thread CPU time: %.0f ms (stage %s); longest build slice %.0f ms at %s" % [_max_cpu_us / 1000.0, ["idle", "load", "pre-build", "warm-up", "fade", "switch", "build"][_cpu_stage], BuildBudget.longest_cpu_us / 1000.0, BuildBudget.longest_cpu_at])
		4:
			_alpha = maxf(0.0, _alpha - real / 0.45)
			_apply_alpha()
			if _alpha <= 0.0:
				_stage = 0
				active = false
				_fading_out = false
				done.emit()
	# Smooth, never backwards; a little creep keeps it alive during the blocking steps.
	if shown < target:
		shown = minf(target, shown + maxf((target - shown) * minf(1.0, real * 3.5), real * 0.04))
	_update_lumi(minf(real, ANIM_DT_MAX))
	if _vignette:
		_vignette.progress = shown
		_vignette.set_active(visible)
	_canvas.queue_redraw()
	if active and DevHooks.has("loader-shot") and _path.ends_with("slice.tscn"):
		_dev_shot()


var _last_cpu_us: int = 0  # [v5load]
var _max_cpu_us: int = 0
var _cpu_stage: int = 0


## [v1menu] --loader-shot=PREFIX: saves PREFIX_1.png .. _3.png while the game scene loads (renders).
var _shots: int = 0
func _dev_shot() -> void:
	if _shots >= 3 or _t < 0.6 + _shots * 1.2:
		return
	_shots += 1
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png("%s_%d.png" % [DevHooks.get_s("loader-shot", "screenshots/loader"), _shots])
	print("[loader] shot %d at %.1fs (stage %d)" % [_shots, _t, _stage])


## [leftovers] The new scene is still building across frames (scenes/slice.gd `building`). A
## build coroutine stopped by a script error would never finish: after 60 loader frames with
## no build frame, carry on with what exists.
func _still_building() -> bool:
	var sc: Node = get_tree().current_scene
	if BuildBudget.current == null or sc.get("building") != true:
		return false
	if BuildBudget.current.frames == _build_frames:
		_build_still += 1
		if _build_still > 60:
			push_error("[loader] the scene stopped building; showing it as it is")
			return false
	else:
		_build_frames = BuildBudget.current.frames
		_build_still = 0
	return true


## Headless runs and screenshot tooling skip the minimum show time.
func _headless() -> bool:
	return DisplayServer.get_name() == "headless" or DevHooks.has("shot")


# --- [opening] The picture: Verdance from orbit at golden hour --------------------------------
## The planet, sun, haze, stars and the green spreading with progress are one shader on _sky;
## this canvas draws only the words and the hairline bar. Calm: nothing moves fast.

func _reset_pieces() -> void:
	pass


## Kept for the old callers: the picture's slow clock (the shader drifts the land and twinkles).
func _update_lumi(dt: float) -> void:
	_orbit_a += dt
	if _sky_mat:
		_sky_mat.set_shader_parameter("t", _orbit_a)
		_sky_mat.set_shader_parameter("progress", shown)
		_sky_mat.set_shader_parameter("res", _canvas.size if _canvas.size.x > 1.0 else Vector2(1280, 720))


func _draw_bar() -> void:
	var c: Control = _canvas
	var sz: Vector2 = c.size
	var k: float = clampf(sz.y / 720.0, 0.75, 2.0)  # sizes follow the window height
	var title_font: Font = UITheme.face("semibold", int(round(14.0 * k)))
	var small_font: Font = UITheme.face("cond", int(round(3.0 * k)))
	var title: String = "GREENFALL"
	var ts: int = int(round(34.0 * k))
	var tw: float = title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
	var ty: float = sz.y * 0.36
	# A soft dark bed under the words so they read over the haze.
	c.draw_string(title_font, Vector2((sz.x - tw) * 0.5 + 7.0 * k, ty + 2.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, Color(0, 0, 0, 0.25))
	c.draw_string(title_font, Vector2((sz.x - tw) * 0.5 + 7.0 * k, ty), title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, Color(INK, 0.92))
	# Hairline progress bar.
	var bw: float = HAIR_W * k
	var by: float = ty + 30.0 * k
	var bx: float = (sz.x - bw) * 0.5
	var hh: float = maxf(1.0, 1.5 * k)
	c.draw_rect(Rect2(bx, by, bw, hh), Color(1, 1, 1, 0.1))
	if shown > 0.001:
		c.draw_rect(Rect2(bx, by, bw * clampf(shown, 0.0, 1.0), hh), Color(INK, 0.85))
	# Status, small caps under the bar.
	var st: String = _status.text.to_upper()
	var ss: int = int(round(12.0 * k))
	var sw: float = small_font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x
	c.draw_string(small_font, Vector2((sz.x - sw) * 0.5 + 1.5 * k, by + 24.0 * k), st, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(CREAM, 0.55))
