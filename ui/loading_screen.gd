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
## a small cyan light at the green's edge. Lumi cleans along the bar on the loader's
## own canvas, with a clock independent of the real load progress.
## A flight between worlds uses the fitted ship and the destination's
## unaltered terrain. Loading progress never claims to restore a planet.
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
const BAR_W: float = 410.0
const TITLE_TOP: float = 28.0  # [qafix] px between the screen top and the title's cap line
const MIN_SHOW_S: float = 1.1
const TITLE_SCENE := "res://scenes/main_menu.tscn"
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
const Scoop := preload("res://ui/loading_scoop.gd")
const FLIGHT: String = "res://ui/loading_flight.gd"
## [opening] Title, status line and progress bar (warm white on the golden-hour picture).
const INK := Color(0.96, 0.92, 0.85)
## [loader2] Hand-over fades (seconds, eased): in over the title's own 0.45 s fade to black (or
## over the boot splash's colour at start-up), out to what is under the cover: the film's black
## on a new game (its first shot then fades in from black), the world on Continue, the title.
const FADE_IN_S: float = 0.45
const FADE_OUT_S: float = 0.7
## [loader2] The picture's colours per planet (shader uniforms of ui/loading_planet.gdshader): the
## destination of a trip, or of New Game / Continue. A planet's data/planets.json "look": {"loader":
## {...}} block overrides any of these keys ([r, g, b] lists, numbers). The green that spreads with
## the progress and Lumi's light appear only on ordinary loads.
const PLANET_LOOKS: Dictionary = {
	"verdance": {  # ochre dust and slate seas, a warm gold haze
		"land_a": Vector3(0.36, 0.25, 0.16), "land_b": Vector3(0.52, 0.38, 0.24), "land_dark": Vector3(0.20, 0.15, 0.12),
		"sea_shallow": Vector3(0.17, 0.30, 0.29), "sea_deep": Vector3(0.035, 0.085, 0.13), "sea_level": 0.40, "green_sea": 0.0,
		"cloud": Vector3(0.80, 0.70, 0.58), "cloud_amt": 0.26,
		"haze": Vector3(1.00, 0.66, 0.34), "sun_col": Vector3(1.00, 0.84, 0.60), "sky_low": Vector3(0.096, 0.068, 0.056)},
	"ochre": {  # dry amber dunes and terracotta ridges, no sea, a dusty amber sky
		"land_a": Vector3(0.50, 0.28, 0.12), "land_b": Vector3(0.70, 0.47, 0.22), "land_dark": Vector3(0.36, 0.15, 0.08),
		"sea_shallow": Vector3(0.17, 0.30, 0.29), "sea_deep": Vector3(0.035, 0.085, 0.13), "sea_level": 0.0, "green_sea": 0.0,
		"cloud": Vector3(0.86, 0.64, 0.42), "cloud_amt": 0.20,
		"haze": Vector3(1.00, 0.58, 0.26), "sun_col": Vector3(1.00, 0.80, 0.52), "sky_low": Vector3(0.115, 0.070, 0.042)},
	"tidewell": {  # nearly all ocean, a scatter of sandy islands, soft sea-light haze
		"land_a": Vector3(0.42, 0.36, 0.25), "land_b": Vector3(0.66, 0.59, 0.43), "land_dark": Vector3(0.24, 0.20, 0.15),
		"sea_shallow": Vector3(0.13, 0.42, 0.41), "sea_deep": Vector3(0.03, 0.11, 0.18), "sea_level": 0.62, "green_sea": 1.0,
		"cloud": Vector3(0.88, 0.83, 0.76), "cloud_amt": 0.34,
		"haze": Vector3(0.96, 0.72, 0.48), "sun_col": Vector3(1.00, 0.88, 0.70), "sky_low": Vector3(0.080, 0.070, 0.066)},
	"rime": {  # pale ice sheets over blue-grey rock, frozen seas, a cool sky with a pale gold edge
		"land_a": Vector3(0.46, 0.52, 0.58), "land_b": Vector3(0.74, 0.80, 0.86), "land_dark": Vector3(0.24, 0.28, 0.34),
		"sea_shallow": Vector3(0.36, 0.52, 0.62), "sea_deep": Vector3(0.09, 0.17, 0.28), "sea_level": 0.36, "green_sea": 0.0,
		"cloud": Vector3(0.88, 0.89, 0.92), "cloud_amt": 0.30,
		"haze": Vector3(0.92, 0.74, 0.56), "sun_col": Vector3(1.00, 0.90, 0.78), "sky_low": Vector3(0.060, 0.064, 0.084)},
	"anvil": {  # rust plains and dark iron, small soot-black basins, a red-orange haze
		"land_a": Vector3(0.40, 0.15, 0.08), "land_b": Vector3(0.56, 0.24, 0.11), "land_dark": Vector3(0.11, 0.085, 0.075),
		"sea_shallow": Vector3(0.15, 0.12, 0.11), "sea_deep": Vector3(0.045, 0.040, 0.042), "sea_level": 0.33, "green_sea": 0.0,
		"cloud": Vector3(0.66, 0.42, 0.30), "cloud_amt": 0.22,
		"haze": Vector3(1.00, 0.48, 0.24), "sun_col": Vector3(1.00, 0.76, 0.52), "sky_low": Vector3(0.110, 0.055, 0.040)},
}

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
var _ahead: bool = false  # _make_ahead() is not done yet
var _bar_from: float = 0.2  # where the bar stands when the scene starts to build
const AHEAD_BAR: float = 0.4  # _make_ahead()'s share of it
var _threaded: bool = false  # [v12load] the scene file loads on loader threads (not headless: BuildBudget.threads_ok)
var _t: float = 0.0
var _shown_ms: int = 0
var _warm: Node  # ShaderWarmup
var _holders: Dictionary = {}  # instance id -> true
var _stars: PackedVector3Array = PackedVector3Array()  # x, y in 0..1 of the screen; z = phase
var _orbit_a: float = 0.0
var _blink: float = 0.0
var _blink_wait: float = 2.0
var _scene_changed: bool = false
## [O118] Where a scene that will not open sends the player instead (tests point it elsewhere).
var fallback: String = TITLE_SCENE
var _old_mode: int = Node.PROCESS_MODE_INHERIT
var _tip: int = 0
var _vignette: Control  # LoadingVignette
var _sky: ColorRect
var _sky_mat: ShaderMaterial
## Longest gap between two loader frames during this load (ms), and when the last frame ran.
var max_stall_ms: float = 0.0
## [perf] The last finished load in numbers, for the speed test's card (systems/perf_bench.gd):
## ready_ms (cover up to play), build_ms (the scene's build), warmup_ms and warmup_longest_ms (the
## shader warm-up stage and its longest frame), longest_ms and longest_stage.
var last_load: Dictionary = {}
var _build_t0: int = 0
var _warm_t0: int = 0
var _warm_max_ms: float = 0.0
## [loader2] Whose colours the picture shows (a PLANET_LOOKS key).
var planet_id: String = ""
## Capture the route before OrbitSites consumes the one-shot arrival flag.
var flight_destination: String = ""
var first_orbit := false
var _flight: Node
var _stall_stage: int = 0
var _last_frame_us: int = 0
var _build_frames: int = -1
var _build_still: int = 0
const SLOW_FRAME_US := 125000  # below eight frames a second
var _slow_draws := 0
var _covered_view: Viewport


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(false)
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
	_hc_prefix = DevHooks.get_s("handover-frames", "")


func busy() -> bool:
	return active


## The cover stays up until everything that holds it has let go (the film's rehearsal).
func hold(who: Object) -> void:
	_holders[who.get_instance_id()] = true


func release(who: Object) -> void:
	_holders.erase(who.get_instance_id())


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
	if path.ends_with("slice.tscn"):
		Later.start_game()
	_restore_view()
	_slow_draws = 0
	_path = path
	if _warm:
		_warm.queue_free()
		_warm = null
	var cur: Node = get_tree().current_scene
	if cur and not _is_boot():
		if cur.process_mode != Node.PROCESS_MODE_DISABLED:
			_old_mode = cur.process_mode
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
	_bar_from = 0.2
	_scene_changed = false
	_tip = randi()
	_orbit_a = 0.0
	_ensure_vignette()
	set_planet(_planet_for(path))
	flight_destination = flight_name(path, planet_id, bool(GameState.flags.get("arrived_from_rocket", false)))
	first_orbit = opening_flight(planet_id, flight_destination, GameState.flags)
	_clear_flight()
	if not flight_destination.is_empty():
		_sky_mat.set_shader_parameter("in_flight", true)
		if DisplayServer.get_name() != "headless":
			_flight = Later.of(FLIGHT).new()
			add_child(_flight)
	_status.text = _status_text(0)
	set_process_input(true)
	visible = true
	if _alpha <= 0.0:
		# [loader2] Fades in over whatever is under it: the title's fade to black, the game, or at
		# start-up the boot splash's colour (the project's clear colour), never a hard cut.
		_alpha = 0.0
	_apply_alpha()
	_threaded = BuildBudget.threads_ok()
	# The title and game scenes each reference a single script. Load it on
	# the scene worker. A nested request leaks a RefCounted on first load in 4.7.
	# While the game's scripts compile, a worker that opened its scene would only wait for them, and
	# ShaderPreheat for that worker: _make_ahead() asks for it afterwards.
	var ahead: bool = _threaded and path.ends_with("slice.tscn") and not Later.done()
	var err: int = ResourceLoader.load_threaded_request(path, "PackedScene", false) if _threaded and not ahead else OK
	if err != OK:
		push_warning("[loader] threaded request failed for %s (%d), loading directly" % [path, err])
		_threaded = false
	if not _threaded:
		_stage = 2
	elif ahead:
		_make_ahead()
	print("[loader] loading %s" % path)
	BuildBudget.step("before this load")


## Play pressed soon after the title came up: the rest of the game still compiles. Its shaders, files and
## meshes need no script of it, so they are made meanwhile.
func _make_ahead() -> void:
	_ahead = true
	BuildBudget.begin(get_tree())
	await TitleAhead.while_waiting(planet_id)
	BuildBudget.end()
	_bar_from = maxf(0.2, target)
	if ResourceLoader.load_threaded_request(_path, "PackedScene", false) != OK:
		_threaded = false
		_stage = 2
	_ahead = false


## [O118] The scene would not open (a damaged install): the cover used to wait for it for good,
## over a stopped game. Anything but the title falls back to the title (the game's state may
## already be another world's); a title that will not open gives the old scene back.
func _load_failed(err: int) -> void:
	push_error("[loader] could not open %s (error %d)" % [_path, err])
	BuildBudget.end()
	_stage = 0
	if _path != fallback and fallback != "":
		SaveManager.enabled = false  # as on the title: nothing half-loaded is written over a slot
		goto(fallback)
		return
	var cur: Node = get_tree().current_scene
	if cur and not _is_boot():
		cur.process_mode = _old_mode as Node.ProcessMode
		var pm: Variant = cur.get("pause_menu")  # Quit left the game unpaused with Lumi's keys off
		if pm is Object and (pm as Object).has_method("open_menu"):
			(pm as Object).call("open_menu")
	_stage = 4
	_fading_out = true


func _is_boot() -> bool:
	var cur: Node = get_tree().current_scene
	return cur != null and cur.scene_file_path == "res://scenes/boot.tscn"


static func flight_name(path: String, id: String, arriving: bool) -> String:
	if not arriving or not path.ends_with("slice.tscn"):
		return ""
	return TranslationServer.translate(PlanetCfg.name_of(id))


static func opening_flight(id: String, destination: String, flags: Dictionary) -> bool:
	return id == "ochre" and not destination.is_empty() and bool(flags.get("home_first_orbit", false))


# The new world processes hotkeys before the loading curtain releases
# mouse input. Keep its overlays shut until both input paths are usable.
const COVERED_ACTIONS := [&"pause", &"open_juno", &"open_globe", &"lens_view"]


func blocks_shortcut(event: InputEvent) -> bool:
	if not active or not event.is_pressed():
		return false
	for action: StringName in COVERED_ACTIONS:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			return true
	return false


func _input(event: InputEvent) -> void:
	if blocks_shortcut(event):
		get_viewport().set_input_as_handled()


func _status_text(stage: int) -> String:
	if not flight_destination.is_empty():
		match stage:
			0: return tr("Engines steady")
			1: return tr("In transit")
			2: return tr("Approaching the landing pad")
	match stage:
		0: return tr("Loading")
		1: return tr("Setting the scene")
		2: return tr("Warming up")
		3: return tr("Ready")
	return ""


## [pod2] The 3D street scene above the bar (built on first use; skipped headless).
func _ensure_vignette() -> void:
	if DisplayServer.get_name() == "headless" or DevHooks.has("loader-2d") or not DevHooks.has("loader-3d"):
		return  # [v1menu] dormant: the 2D orbit picture is the loading screen (--loader-3d for the old one)
	if _vignette == null:
		_vignette = Later.of("res://ui/loading_vignette.gd").new()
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
	_root.modulate.a = smoothstep(0.0, 1.0, _alpha)  # [loader2] eased, as the title's sine fade
	visible = _alpha > 0.001


## The paused title and the already warmed scene can spend seconds per
## frame drawing behind an opaque picture. The 2D bar can advance on its
## own. Leave a viewport disabled by another system in that system's hands.
func _skip_covered_draw(frame_us: int, can_skip: bool) -> void:
	if _slow_draws < 2:
		_slow_draws = _slow_draws + 1 if frame_us > SLOW_FRAME_US else 0
	if not can_skip or _slow_draws < 2 or _alpha < 1.0 or _covered_view != null:
		return
	var vp := get_viewport()
	if vp and not vp.disable_3d:
		_covered_view = vp
		vp.disable_3d = true


func _restore_view() -> void:
	if is_instance_valid(_covered_view):
		_covered_view.disable_3d = false
	_covered_view = null


func _fade_out(real: float, frame_us: int) -> void:
	_restore_view()
	# On a slow renderer delta is capped well below elapsed time. Keep
	# an intermediate fade frame even when the draw took the entire fade.
	var fade_dt := real
	if _slow_draws >= 2 and frame_us > SLOW_FRAME_US:
		fade_dt = minf(frame_us * 0.000001, FADE_OUT_S * 0.5)
	_alpha = maxf(0.0, _alpha - fade_dt / FADE_OUT_S)
	_apply_alpha()
	if _alpha <= 0.0:
		_stage = 0
		active = false
		_fading_out = false
		_clear_flight()
		flight_destination = ""
		first_orbit = false
		set_process_input(false)
		if _path.ends_with("slice.tscn"):
			TitleAhead.let_go()
		else:
			Later.start_game()  # the title is up: the rest of the game compiles meanwhile
		done.emit()


func _exit_tree() -> void:
	_restore_view()


func _process(delta: float) -> void:
	if _hc_prefix != "":
		_handover_capture(delta)
	Later.done()
	# Only goto starts a transition. A busy flag alone at stage 0 must
	# never raise the input shield, which has no fade-out until stage 4.
	if _stage == 0 or (not visible and not active):
		return
	var frame_us: int = 0
	if active:
		var now_us: int = Time.get_ticks_usec()
		if _last_frame_us > 0:
			frame_us = now_us - _last_frame_us
			if frame_us / 1000.0 > max_stall_ms:
				max_stall_ms = frame_us / 1000.0
				_stall_stage = _stage
			if _stage == 3:
				_warm_max_ms = maxf(_warm_max_ms, frame_us / 1000.0)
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
	if _stage in [1, 2]:
		var old := get_tree().current_scene
		_skip_covered_draw(frame_us, old != null and old.process_mode == Node.PROCESS_MODE_DISABLED)
	match _stage:
		1:
			var prog: Array = []
			var st: int = ResourceLoader.THREAD_LOAD_IN_PROGRESS if _ahead else ResourceLoader.load_threaded_get_status(_path, prog)
			if prog.size() > 0:
				target = maxf(target, 0.04 + 0.14 * float(prog[0]))
			if _ahead:
				if BuildBudget.active():
					target = maxf(target, lerpf(0.04, AHEAD_BAR, BuildBudget.current.progress()))
			elif st == ResourceLoader.THREAD_LOAD_LOADED and _alpha >= 1.0:
				_stage = 2
				target = maxf(target, 0.18)
			elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				push_warning("[loader] threaded load failed for %s, loading directly" % _path)
				_stage = 2
		2:
			# No wait for the bar here: it catches up while the scene builds.
			target = maxf(target, 0.2)
			_status.text = _status_text(1)
			_stage = 5
		5:
			_restore_view()  # the new scene remembers the viewport state in _ready
			_slow_draws = 0
			_stage = 6
			var ps: PackedScene = ResourceLoader.load_threaded_get(_path) as PackedScene if _threaded else null
			if ps == null:
				ps = load(_path) as PackedScene
			var tree := get_tree()
			tree.paused = false
			BuildBudget.begin(tree)  # [leftovers] the new scene may build across frames
			_build_t0 = Time.get_ticks_msec()
			_build_frames = -1
			_build_still = 0
			if ps and _path.ends_with("slice.tscn"):
				TitleAhead.files(planet_id)
			var err: int = tree.change_scene_to_packed(ps) if ps else ERR_CANT_OPEN
			if err != OK:
				_load_failed(err)
		6:
			if _scene_changed and get_tree().current_scene != null and _still_building():
				target = maxf(target, lerpf(_bar_from, 0.85, BuildBudget.current.progress()))
			elif _scene_changed and get_tree().current_scene != null:
				BuildBudget.end()
				_stage = 3
				_warm_t0 = Time.get_ticks_msec()
				_warm_max_ms = 0.0
				target = maxf(target, 0.86)
				_status.text = _status_text(2)
				_warm = Later.of(Later.TITLE).warm_up()
				add_child(_warm)
				_warm.start(get_tree().current_scene)
		3:
			var wk: float = _warm.progress() if _warm else 1.0
			target = maxf(target, 0.86 + 0.12 * wk)
			var min_ok: bool = (Time.get_ticks_msec() - _shown_ms) / 1000.0 >= (0.0 if _headless() else MIN_SHOW_S)
			var warmed: bool = (_warm == null or _warm.finished()) and _holders.is_empty()
			_skip_covered_draw(frame_us, warmed)
			if warmed and min_ok:
				target = 1.0
				# No wait for the bar: it runs to its end during the fade.
				_stage = 4
				_status.text = _status_text(3)
				_fading_out = true
				var stages: Array = ["idle", "load", "pre-build", "warm-up", "fade", "switch", "build"]
				last_load = {"ready_ms": Time.get_ticks_msec() - _shown_ms, "build_ms": _warm_t0 - _build_t0, "warmup_ms": Time.get_ticks_msec() - _warm_t0,
					"warmup_longest_ms": int(_warm_max_ms), "longest_ms": int(max_stall_ms), "longest_stage": stages[_stall_stage]}
				if _warm:
					_warm.queue_free()
					_warm = null
				BuildBudget.step("shader warm-up")
				print("[loader] ready in %d ms, longest frame %.0f ms (ending in stage %s) (%s)" % [Time.get_ticks_msec() - _shown_ms, max_stall_ms, ["idle", "load", "pre-build", "warm-up", "fade", "switch", "build"][_stall_stage], _path])
				if BuildBudget.lap_on:  # [v5load]
					print("[loader] longest frame by main-thread CPU time: %.0f ms (stage %s); longest build slice %.0f ms at %s" % [_max_cpu_us / 1000.0, ["idle", "load", "pre-build", "warm-up", "fade", "switch", "build"][_cpu_stage], BuildBudget.longest_cpu_us / 1000.0, BuildBudget.longest_cpu_at])
		4:
			_fade_out(real, frame_us)
	shown = progress_step(shown, target, real)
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


## [loader2] Dev, rendered: the hand-over from the title into the game as frames. With --menu
## (and a throwaway --save-dir), --handover-frames=PREFIX presses New Game (--handover-continue:
## Continue) after --handover-at=S seconds on the title (default 4), then saves PREFIX_NNNNN_tag.png:
## (S counted from the moment the title is up, after the start-up load) the title, every frame of its fade and the loader's fade-in, one frame every 3 s of the load,
## every frame of the loader's fade-out and the first 5 s after it, then one every 0.5 s, and quits
## 12 s after the cover is gone. Pace it with --fixed-fps 10.
var _hc_prefix: String = ""
var _hc_t: float = 0.0
var _hc_press: float = -1.0
var _hc_title: float = -1.0
var _hc_out: float = -1.0
var _hc_last: float = -100.0
var _hc_n: int = 0
func _handover_capture(delta: float) -> void:
	_hc_t += delta
	var at: float = DevHooks.get_f("handover-at", 4.0)
	var tag: String = ""
	if _hc_press < 0.0:
		var sc: Node = get_tree().current_scene
		if active or sc == null or not sc.has_method("_start_new"):
			_hc_title = -1.0
			return
		if _hc_title < 0.0:
			_hc_title = _hc_t
		if _hc_t - _hc_title >= at - 0.25:
			if _hc_t - _hc_title >= at:
				_hc_press = _hc_t
				print("[handover] press at %.1fs" % _hc_t)
				if DevHooks.has("handover-continue"):
					sc.call("_go", true)
				else:
					sc.call("_start_new")
			tag = "title"
	elif _hc_out < 0.0:
		if _hc_t - _hc_press < 1.5:
			tag = "in"
		elif _stage == 4:
			_hc_out = _hc_t
			tag = "out"
		elif _hc_t - _hc_last >= 3.0:
			tag = "load"
	else:
		var k: float = _hc_t - _hc_out
		if k < FADE_OUT_S + 5.0:
			tag = "out" if active else "film"
		elif k < 12.0:
			tag = "film" if _hc_t - _hc_last >= 0.5 else ""
		else:
			print("[handover] done, %d frames" % _hc_n)
			get_tree().quit()
			_hc_prefix = ""
			return
	if tag == "":
		return
	if tag == "out" or (tag == "film" and _hc_t - _hc_out < FADE_OUT_S + 0.5):
		var vp: Viewport = get_viewport()
		print("[handover] %s t=%.1f alpha=%.2f 3d=%s objects=%d" % [tag, _hc_t, _alpha, str(not vp.disable_3d),
			vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)])
	_hc_last = _hc_t
	_hc_n += 1
	if DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png("%s_%05d_%s.png" % [_hc_prefix, int(round(_hc_t * 10.0)), tag])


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
## this canvas draws the words and Lumi sorting the trash along the bar.

## Never advance past the actual work or retreat when a stage changes.
## Limit the distance covered in one rendered frame after a long build slice.
static func progress_step(previous: float, actual: float, dt: float) -> float:
	var remaining := clampf(actual, previous, 1.0) - previous
	var advance := maxf(remaining * 3.5, 0.04) * maxf(dt, 0.0)
	return previous + minf(remaining, minf(advance, 0.04))


## [loader2] The planet the load is going to: the game's current planet (already the destination
## on a trip: CradleMode switches the world before it calls goto), Verdance for the title, a fresh
## profile, a world beyond the system or an unknown id. Dev: --loader-planet=ID.
func _planet_for(path: String) -> String:
	var dev: String = DevHooks.get_s("loader-planet", "")
	if dev != "":
		return dev
	if not path.ends_with("slice.tscn") or CradleMode.profile.is_empty():
		return "verdance"
	var id: String = str(Homeward.planet_def(Homeward.current_planet()).get("id", ""))
	return id if PLANET_LOOKS.has(id) else "verdance"


## [loader2] Paints the picture in planet `id`'s colours (PLANET_LOOKS, then its data/planets.json
## "look"."loader" keys on top).
func set_planet(id: String) -> void:
	if not PLANET_LOOKS.has(id):
		id = "verdance"
	planet_id = id
	var look: Dictionary = (PLANET_LOOKS[id] as Dictionary).duplicate()
	var over: Dictionary = _data_look(id)
	for k: String in over:
		if look.has(k):
			var v: Variant = over[k]
			if v is Array and (v as Array).size() >= 3:
				look[k] = Vector3(float(v[0]), float(v[1]), float(v[2]))
			elif v is float or v is int:
				look[k] = float(v)
	for k: String in look:
		_sky_mat.set_shader_parameter(k, look[k])


## data/planets.json "<id>"."look"."loader", or {} (the key is optional; any shape is tolerated).
static func _data_look(id: String) -> Dictionary:
	var p: Variant = PlanetFiles.planets().get(id)
	var look: Variant = (p as Dictionary).get("look") if p is Dictionary else null
	var ld: Variant = (look as Dictionary).get("loader") if look is Dictionary else null
	return ld if ld is Dictionary else {}


## This clock advances during a stalled stage, even if progress is unchanged.
func _update_lumi(dt: float) -> void:
	if not Settings.reduced_motion:
		_orbit_a += dt
	if _flight:
		_flight.call("track", shown, Settings.reduced_motion or _slow_draws >= 2)
	if _sky_mat:
		_sky_mat.set_shader_parameter("t", _orbit_a)
		_sky_mat.set_shader_parameter("progress", shown)
		_sky_mat.set_shader_parameter("res", _canvas.size if _canvas.size.x > 1.0 else Vector2(1280, 720))


func _draw_bar() -> void:
	var c: Control = _canvas
	var sz: Vector2 = c.size
	var k: float = clampf(sz.y / 720.0, 0.75, 2.0)  # sizes follow the window height
	if not flight_destination.is_empty():
		_draw_flight(c)
		return
	var title_font: Font = UITheme.face("semibold", int(round(14.0 * k)))
	var small_font: Font = UITheme.face("cond", int(round(3.0 * k)))
	var title := "GREENFALL"
	var ts: int = int(round(34.0 * k))
	var tw: float = title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
	var ty := sz.y * 0.32
	var tx := (sz.x - tw) * 0.5 + 7.0 * k
	# A soft dark bed under the words so they read over the haze.
	c.draw_string(title_font, Vector2(tx, ty + 2.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, Color(0, 0, 0, 0.25))
	c.draw_string(title_font, Vector2(tx, ty), title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, Color(INK, 0.92))
	# Leave room for the antenna and the grabber even at the ends of the bar.
	var bw: float = minf(BAR_W * k, maxf(1.0, sz.x - 110.0 * k))
	var by: float = ty + 86.0 * k
	var bx: float = (sz.x - bw) * 0.5
	var hh: float = maxf(2.0, 3.0 * k)
	c.draw_rect(Rect2(bx, by, bw, hh), Color(INK, 0.2))
	if shown > 0.001:
		c.draw_rect(Rect2(bx, by, bw * clampf(shown, 0.0, 1.0), hh), Color(INK, 0.92))
	Scoop.draw(c, Vector2(bx, by), bw, k, shown, _orbit_a, Settings.reduced_motion)
	# Status, small caps under the bar.
	var st := status_line(_status.text, shown, _stage == 4).to_upper()
	var ss := flight_text_size(small_font, st, 15.0 * k, bw)
	var sw: float = small_font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x
	c.draw_string(small_font, Vector2((sz.x - sw) * 0.5 + 1.5 * k, by + 31.0 * k), st, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(CREAM, 0.8))
	if Later.peek("res://systems/shader_preheat.gd", &"first_time"):
		var first := tr("The first start takes longer. After that it is quick.")
		var fs := flight_text_size(small_font, first, 15.0 * k, sz.x * 0.9)
		var fw: float = small_font.get_string_size(first, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(small_font, Vector2((sz.x - fw) * 0.5, by + 55.0 * k), first, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(CREAM, 0.8))


static func status_line(caption: String, progress: float, complete: bool) -> String:
	var percent := 100 if complete else clampi(floori(progress * 100.0), 0, 99)
	return "%s  ·  %d%%" % [caption, percent]


func _clear_flight() -> void:
	_sky_mat.set_shader_parameter("in_flight", false)
	if _flight:
		_flight.queue_free()
		_flight = null
		_canvas.queue_redraw()


func _draw_flight(c: Control) -> void:
	if _flight:
		_flight.call("draw_ship", c, Later.of(FLIGHT).shuttle_pose(shown, _orbit_a, Settings.reduced_motion), _orbit_a)
	var k := minf(c.size.y / 720.0, c.size.x / 1110.0)
	var anchor := c.size * Vector2(0.09, 0.44)
	var gold := Color("ffca79")
	var face := UITheme.face("semibold", roundi(5 * k))
	var small := UITheme.face("cond", roundi(3 * k))
	var available := c.size.x * float(Later.of(FLIGHT).CAPTION_END) - anchor.x
	if first_orbit:
		_flight_line(c, small, anchor - Vector2(0, 70) * k, tr("First orbit"), 17 * k, gold, available)
	_flight_line(c, face, anchor, flight_destination, 62 * k, INK, available)
	var start := anchor + Vector2(0, 27) * k
	var bar := Vector2(330.0, 2.0) * k
	c.draw_rect(Rect2(start, bar), Color(INK, 0.2))
	c.draw_rect(Rect2(start, Vector2(bar.x * clampf(shown, 0, 1), bar.y)), gold)
	_flight_line(c, small, start + Vector2(0, 32) * k, status_line(_status.text, shown, _stage == 4), 16 * k, Color(CREAM, 0.9), available)


## Longer destination names and localized approach text stay inside the
## caption column, independent of the pose of the wing on the far side.
static func flight_text_size(face: Font, line: String, requested: float, available: float) -> int:
	var fs := maxi(1, roundi(requested))
	while fs > 1:
		var w := face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if w <= available:
			break
		fs = maxi(1, mini(fs - 1, floori(fs * available / w)))
	return fs


func _flight_line(c: Control, face: Font, pos: Vector2, line: String, fs: float, tint: Color, width: float) -> void:
	var caption := line.to_upper()
	c.draw_string(face, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, flight_text_size(face, caption, fs, width), tint)
