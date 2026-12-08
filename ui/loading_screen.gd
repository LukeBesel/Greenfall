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
## then it fades out. [menus] The picture (owner: "simple and clean: Lumi flying around, or just a
## loading circle, on a good background, animated continuously"): a quiet dark sky with a few still
## stars over the night edge of Verdance, the GREENFALL wordmark (Barlow, as on the title) with a
## thin amber progress line under it, the stage in small muted text, one tip at the bottom, and
## Lumi (Aurora: white shell, black visor, cyan eyes; cyan is hers alone) drifting in a slow loop
## above the wordmark. Before this the loader drew the retired red "Pixel" colourway with pink eyes
## (hard-coded colours, not the player's design). All 2D on this canvas (the 3D LoadingVignette is
## dormant); animation steps are capped per frame so a long build slice slows Lumi for a frame
## instead of making her jump.
##   Loader.goto("res://scenes/slice.tscn")      # instead of change_scene_to_file
##   Loader.reload()                              # instead of reload_current_scene
##   await Loader.wait_done()                    # e.g. the intro starts once the cover is gone

signal done

## Same as the boot splash and the clear colour (project.godot), so the first frame does not step.
const BG := Color(0.018, 0.022, 0.032)
const CREAM := Color(1.0, 0.95, 0.86)  # the title's wordmark colour (ui/main_menu.gd)
const MIN_SHOW_S: float = 1.1
const ANIM_DT_MAX: float = 1.0 / 30.0  # [v1menu] most animation per frame: no jumps after a stall
const FADE_IN_S: float = 0.25
const FADE_OUT_S: float = 0.3
const SKY_SHARE: float = 0.4  # of a fade, the part where the sky comes or goes (the rest: the picture on it)
const WORD_SIZE: int = 46  # wordmark font size (px, before the interface scale)
const WORD_TRACK: int = 6  # its letter spacing (the title: 10 at 92 px)
const WORD_INK := Vector2(2.0, 4.0)  # px from its advance to the ink: G's left bearing, L's foot past the end
const TIP_EVERY_S: float = 7.0  # a tip stays this long, then the next fades in
const TIP_FADE_S: float = 0.45
## Lumi in the Aurora design (player/patch_model.gd VARIANTS "aurora"; docs ART_DIRECTION "Lumi").
const SHELL := Color(0.87, 0.85, 0.81)
const SHELL_SHADE := Color(0.64, 0.62, 0.6)
const TRIM := Color(0.34, 0.36, 0.39)
const TRIM_DARK := Color(0.2, 0.21, 0.23)
const VISOR := Color(0.03, 0.034, 0.04)
const LUMI_CYAN := Color("3fd6e6")
const LUMI_ORANGE := Color(0.945, 0.42, 0.012)
const LUMI_SCALE: float = 1.1
const LOOP_S: float = 11.0  # one slow figure-of-eight
const LOOP := Vector2(78.0, 9.0)  # its half width and height (px)

var active: bool = false
## Displayed (smoothed) progress 0..1 and the target it eases toward.
var shown: float = 0.0
var target: float = 0.0

var _root: Control
var _canvas: Control
var _front: Control
var _veil: Control
var _status: Label
var _alpha: float = 0.0
var _fading_out: bool = false
var _path: String = ""
var _stage: int = 0  # 0 idle, 1 threaded load, 2 instancing, 3 warm-up, 4 fade out
var _threaded: bool = false  # [v12load] the scene file loads on loader threads (not headless: BuildBudget.threads_ok)
var _t: float = 0.0
var _shown_ms: int = 0
var _warm: ShaderWarmup
var _stars: PackedVector3Array = PackedVector3Array()  # x, y in 0..1 of the screen; z = brightness
var _fly: float = 0.0  # Lumi's own clock (capped per frame)
var _blink: float = 0.0
var _blink_wait: float = 2.0
var _scene_changed: bool = false
var _tip: int = 0
var _tip_t: float = 0.0
var _tip_label: Label
var _word_font: Font
var _vignette: LoadingVignette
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
	# Layers, so a fade never shows one shape through another (see _apply_alpha): the sky
	# (_canvas: regions that do not overlap), everything else (_front), and a copy of the sky
	# over them (_veil) that covers _front while the cover comes and goes.
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_sky.bind(_canvas))
	_root.add_child(_canvas)
	_front = Control.new()
	_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_bar)
	_root.add_child(_front)
	_veil = Control.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.draw.connect(_draw_sky.bind(_veil))
	_root.add_child(_veil)
	_word_font = UITheme.face("semibold", WORD_TRACK)
	# The stage, small and muted, just under the progress line (layout: _centre()).
	_status = UITheme.label("", 14, UITheme.MUTED)
	_status.set_anchors_preset(Control.PRESET_CENTER)
	_status.offset_left = -320
	_status.offset_right = 320
	_status.offset_top = 34
	_status.offset_bottom = 56
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_front.add_child(_status)
	# One tip about play near the bottom; the next one fades in every TIP_EVERY_S.
	_tip_label = UITheme.label("", 16, Color(UITheme.CREAM, 0.72))
	_tip_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tip_label.offset_left = -380
	_tip_label.offset_right = 380
	_tip_label.offset_top = -96
	_tip_label.offset_bottom = -44
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_front.add_child(_tip_label)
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


## Two steps each way, eased. Out: the wordmark, Lumi and text sink into the sky (the veil, an
## opaque copy of the sky, comes up over them), then the sky alone fades to the scene. In: the
## reverse. Plain alpha on the whole picture would show Lumi's parts through each other and the
## scene through all of them (shapes blend one by one, not as a group).
func _apply_alpha() -> void:
	var f: float = smoothstep(SKY_SHARE, 1.0, _alpha)
	_root.modulate.a = smoothstep(0.0, SKY_SHARE, _alpha)
	_front.modulate.a = 1.0 if f > 0.0 else 0.0
	_veil.modulate.a = 1.0 - f
	_veil.visible = f < 1.0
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
		_alpha = minf(1.0, _alpha + real / FADE_IN_S)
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
			_alpha = maxf(0.0, _alpha - real / FADE_OUT_S)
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
	_update_tip(real)
	if _vignette:
		_vignette.progress = shown
		_vignette.set_active(visible)
	_canvas.queue_redraw()
	_front.queue_redraw()
	if _veil.visible:
		_veil.queue_redraw()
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


# --- [menus] The picture: a quiet sky, the wordmark and its amber line, Lumi, one tip ---------

## A few still stars (seeded: the same sky every time) and this load's first tip.
func _reset_pieces() -> void:
	if _stars.size() == 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i: int in 40:
			_stars.append(Vector3(rng.randf(), rng.randf() * 0.8, rng.randf()))
	_tip_t = TIP_FADE_S  # the first tip is there at once
	_tip_label.text = _tip_text()
	_tip_label.modulate.a = 1.0


## Tips about play: real mechanics in plain words. None on the way to the title screen.
func _tips() -> Array[String]:
	return [
		tr("Seeds only grow on clean ground. Clean a hex first, then plant."),
		tr("Too heavy to lift? Upgrade Lift at the workbench."),
		tr("Robots from the Bot Bay keep cleaning while you explore."),
		tr("A repaired outpost pays more for your bales."),
		tr("Blooming plants drop more seeds."),
		tr("The game saves by itself, so you can stop whenever you like."),
	]


func _tip_text() -> String:
	if _path.ends_with("main_menu.tscn"):
		return ""
	var all: Array[String] = _tips()
	return all[posmod(_tip, all.size())]


## The next tip every TIP_EVERY_S: the old one fades out, the new one fades in (no movement).
func _update_tip(real: float) -> void:
	if _tip_label.text == "":
		return
	_tip_t += real
	if _tip_t >= TIP_EVERY_S:
		_tip_t -= TIP_EVERY_S
		_tip += 1
		_tip_label.text = _tip_text()
	_tip_label.modulate.a = smoothstep(0.0, 1.0, minf(_tip_t, TIP_EVERY_S - _tip_t) / TIP_FADE_S)


## The middle of the wordmark's baseline: the middle group hangs off it (the stage label too).
func _centre() -> Vector2:
	return (_canvas.size * Vector2(0.5, 0.5)).round()


func _update_lumi(dt: float) -> void:
	_fly += dt
	_blink_wait -= dt
	if _blink_wait <= 0.0:
		_blink = 0.15
		_blink_wait = randf_range(2.8, 5.5)
	_blink = maxf(0.0, _blink - dt)


func _draw_bar() -> void:
	var c: Control = _front
	var ctr: Vector2 = _centre()
	# The wordmark, as on the title: caps, Barlow SemiBold, tracked, warm cream.
	var word: String = "GREENFALL"
	# Centred on its ink: the G and the L's foot sit a little inside / outside the advance.
	var adv: float = _word_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE).x - WORD_TRACK
	var x0: float = roundf(ctr.x - (adv + WORD_INK.y - WORD_INK.x) * 0.5) - WORD_INK.x
	c.draw_string(_word_font, Vector2(x0, ctr.y), word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE, CREAM)
	# The progress line under it, as wide as the wordmark: a hairline track and the amber fill
	# (shown only ever grows; its leading pixel is drawn partly so it glides, not steps).
	x0 += WORD_INK.x
	var ww: float = adv + WORD_INK.y - WORD_INK.x
	var ly: float = ctr.y + 16.0
	c.draw_rect(Rect2(x0, ly, ww, 2.0), Color(1, 1, 1, 0.08))
	var fw: float = ww * clampf(shown, 0.0, 1.0)
	if fw > 0.0:
		c.draw_rect(Rect2(x0, ly, floorf(fw), 2.0), UITheme.GOLD)
		c.draw_rect(Rect2(x0 + floorf(fw), ly, 1.0, 2.0), Color(UITheme.GOLD, fw - floorf(fw)))
	_draw_lumi(c, ctr + Vector2(0.0, -124.0))


## A flat night sky, a few still stars kept off the text, and the dark edge of Verdance low down
## with a thin pale line of air along it. Sky and planet are two polygons that share the edge.
func _draw_sky(c: Control) -> void:
	var sz: Vector2 = c.size
	var ctr: Vector2 = _centre()
	var horizon: float = roundf(sz.y - 128.0)  # a steady gap above the tip line at every size
	var r: float = sz.x * 1.7
	var pc := Vector2(sz.x * 0.5, horizon + r)
	var arc := PackedVector2Array()
	var n: int = 96
	for i: int in n + 1:
		var x: float = lerpf(-24.0, sz.x + 24.0, float(i) / n)
		arc.append(Vector2(x, pc.y - sqrt(maxf(0.0, r * r - (x - pc.x) * (x - pc.x)))))
	var sky := PackedVector2Array([Vector2(-24.0, -24.0), Vector2(sz.x + 24.0, -24.0)])
	for i: int in range(n, -1, -1):
		sky.append(arc[i])
	c.draw_colored_polygon(sky, BG)
	var body := arc.duplicate()
	body.append(Vector2(sz.x + 24.0, sz.y + 24.0))
	body.append(Vector2(-24.0, sz.y + 24.0))
	c.draw_colored_polygon(body, Color(0.024, 0.029, 0.038))
	for st: Vector3 in _stars:
		var p := Vector2(st.x * sz.x, st.y * sz.y)
		if absf(p.x - ctr.x) < 300.0 and p.y > ctr.y - 190.0 and p.y < ctr.y + 70.0:
			continue
		if p.y > horizon - 8.0:
			continue
		c.draw_circle(p, 0.6 + 0.5 * st.z, Color(0.86, 0.88, 0.92, 0.1 + 0.26 * st.z), true, -1.0, true)
	# The line of air is brightest in the middle (where the sun will come up) and fades to the sides.
	var cols := PackedColorArray()
	for pt: Vector2 in arc:
		var k: float = 1.0 - absf(pt.x - pc.x) / (sz.x * 0.5 + 24.0)
		cols.append(Color(0.7, 0.75, 0.8, 0.03 + 0.24 * k * k))
	c.draw_polyline_colors(arc, cols, 1.2, true)


## Lumi in the Aurora design, front on: round white helmet, black visor, two cyan C-ring eyes,
## side modules with a cyan ring, a small fin, a short body with arms, the hover ring under her.
## She drifts round a slow figure-of-eight above the wordmark, leaning and looking the way she
## goes; with Reduced motion she only hovers in place. Shapes are made once (_lumi_parts).
func _draw_lumi(c: Control, home: Vector2) -> void:
	if _lumi_parts.is_empty():
		_build_lumi()
	var calm: bool = Settings.reduced_motion
	var w: float = TAU * _fly / LOOP_S
	var at: Vector2 = home
	var vx: float = 0.0  # -1..1: which way and how fast she drifts
	if not calm:
		at += Vector2(sin(w) * LOOP.x, sin(2.0 * w) * LOOP.y)
		vx = cos(w)
	at.y += sin(TAU * _fly / 2.6) * (1.2 if calm else 2.6)
	c.draw_set_transform(at, vx * 0.1, Vector2(LUMI_SCALE, LUMI_SCALE))
	for part: Array in _lumi_parts:
		var pts: PackedVector2Array = part[0]
		var col: Color = part[1]
		if bool(part[2]):  # an outline (a ring)
			c.draw_polyline(pts, col, float(part[3]), true)
		else:
			c.draw_colored_polygon(pts, col)
			if col.a >= 1.0:  # a soft edge on solid shapes
				var ring := pts.duplicate()
				ring.append(pts[0])
				c.draw_polyline(ring, col, 1.0, true)
	# Eyes: one C-ring each (the gap to the upper right with a dot in it), looking where she flies.
	var look := Vector2(vx * 2.4, 0.0)
	for ex: float in [-11.0, 11.0]:
		var e: Vector2 = Vector2(ex, -0.5) + look
		if _blink > 0.0:
			c.draw_line(e + Vector2(-6.0, 0.5), e + Vector2(6.0, 0.5), LUMI_CYAN, 2.6, true)
		else:
			c.draw_arc(e, 7.0, deg_to_rad(-16.0), deg_to_rad(282.0), 30, LUMI_CYAN, 2.8, true)
			c.draw_circle(e + Vector2.from_angle(deg_to_rad(-47.0)) * 7.0, 1.5, LUMI_CYAN, true, -1.0, true)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _lumi_parts: Array = []  # [points, colour, is_outline, width], back to front, around the head's centre


func _build_lumi() -> void:
	var p: Array = _lumi_parts
	# Arms (behind the body): short graphite stubs with a claw.
	for sx: float in [-1.0, 1.0]:
		p.append([_capsule(Vector2(15 * sx, 27), Vector2(23 * sx, 36), 3.4), TRIM, false, 0.0])
		p.append([_ellipse(Vector2(24.5 * sx, 38), Vector2(3.6, 3.2)), TRIM_DARK, false, 0.0])
	# Hover base and its ring.
	p.append([_ellipse(Vector2(0, 41.5), Vector2(12, 5)), TRIM_DARK, false, 0.0])
	var hr: PackedVector2Array = _ellipse(Vector2(0, 43), Vector2(9, 2.4))
	hr.append(hr[0])
	p.append([hr, LUMI_CYAN, true, 1.6])
	# Body: shell with a shaded underside, a dark chest plate, two orange latches.
	p.append([_rrect(Rect2(-16, 20, 32, 22), 8), SHELL_SHADE, false, 0.0])
	p.append([_rrect(Rect2(-16, 20, 32, 18), 8), SHELL, false, 0.0])
	p.append([_rrect(Rect2(-8.5, 25, 17, 10), 2.5), TRIM_DARK, false, 0.0])
	for sx: float in [-1.0, 1.0]:
		p.append([_rrect(Rect2(11 * sx - 1.1, 27, 2.2, 5), 1.0), LUMI_ORANGE, false, 0.0])
	# The head's shadow on the body.
	p.append([_ellipse(Vector2(0, 21), Vector2(15, 3)), Color(0, 0, 0, 0.3), false, 0.0])
	# Side modules, each with a thin cyan ring lens.
	for sx: float in [-1.0, 1.0]:
		p.append([_ellipse(Vector2(31 * sx, 3), Vector2(6.5, 10.5)), TRIM, false, 0.0])
		var lens: PackedVector2Array = _ellipse(Vector2(32.5 * sx, 3), Vector2(3.2, 6.2))
		lens.append(lens[0])
		p.append([lens, LUMI_CYAN, true, 1.4])
	# The fin on top, swept back, with an orange edge.
	p.append([PackedVector2Array([Vector2(8, -20), Vector2(12, -29), Vector2(20, -34), Vector2(24, -33.5), Vector2(17, -25), Vector2(16, -20)]), TRIM, false, 0.0])
	p.append([PackedVector2Array([Vector2(12.5, -29.5), Vector2(20, -34.2), Vector2(24, -33.6)]), LUMI_ORANGE, true, 1.4])
	# The helmet: shaded underside, the white shell, a soft highlight top left.
	p.append([_rrect(Rect2(-31, -23, 62, 46), 20), SHELL_SHADE, false, 0.0])
	p.append([_rrect(Rect2(-31, -23, 62, 42), 19), SHELL, false, 0.0])
	p.append([_ellipse(Vector2(-14, -17.5), Vector2(10, 3)), Color(1, 1, 1, 0.4), false, 0.0])
	# The black visor across the front and a faint sheen on it.
	p.append([_rrect(Rect2(-26, -17, 52, 33), 14), VISOR, false, 0.0])
	var sheen := PackedVector2Array()
	for i: int in 9:
		sheen.append(Vector2(-2, 6) + Vector2.from_angle(deg_to_rad(208.0 + i * 6.0)) * 21.0)
	p.append([sheen, Color(1, 1, 1, 0.1), true, 1.4])


static func _ellipse(ctr: Vector2, r: Vector2, n: int = 32) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in n:
		pts.append(ctr + Vector2(cos(TAU * i / n) * r.x, sin(TAU * i / n) * r.y))
	return pts


## A rounded rectangle as a polygon, clockwise (the radius stays under half the short side, so
## no two points meet and the polygon always triangulates).
static func _rrect(r: Rect2, rad: float, seg: int = 6) -> PackedVector2Array:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5 - 0.25)
	var cs: Array[Vector2] = [r.position + Vector2(r.size.x - rad, rad), r.end - Vector2(rad, rad),
		r.position + Vector2(rad, r.size.y - rad), r.position + Vector2(rad, rad)]
	var pts := PackedVector2Array()
	for k: int in 4:
		for i: int in seg + 1:
			pts.append(cs[k] + Vector2.from_angle(-PI * 0.5 + k * PI * 0.5 + PI * 0.5 * i / seg) * rad)
	return pts


## A stroke with round ends from a to b, `hw` half its width.
static func _capsule(a: Vector2, b: Vector2, hw: float, seg: int = 8) -> PackedVector2Array:
	var d: Vector2 = (b - a).normalized()
	var pts := PackedVector2Array()
	for i: int in seg + 1:
		pts.append(b + d.rotated(-PI * 0.5 + PI * i / seg) * hw)
	for i: int in seg + 1:
		pts.append(a + d.rotated(PI * 0.5 + PI * i / seg) * hw)
	return pts
