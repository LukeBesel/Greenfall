extends Node
## Autoload "FirstPicture", the first in the list: the window shows the loading picture at once and
## keeps answering the system while the game's scripts compile.
## Why: every other autoload names classes that name classes, so loading the second autoload compiles
## the whole game (a quarter of a million lines) before the engine draws its first frame. On a real
## Windows laptop that was 67 to 78 s of a blank window marked "not responding".
## Here the scripts compile on a loader thread while _init() draws the loading screen's own picture
## straight through the RenderingServer (there is no scene tree yet) and handles window messages.
## The other autoloads then load from the cache. The picture stays up until the loading screen
## (ui/loading_screen.gd), which draws the same one, covers the window.
##
## This script must not name any other class or autoload of the game: that would compile them first.
## Headless runs (tests, tools) skip all of it: see BuildBudget.threads_ok. --no-first-picture too.

const SHADER: String = "res://ui/loading_planet.gdshader"
const FONT: String = "res://ui/fonts/barlow/Barlow-SemiBold.ttf"
const SETTINGS: String = "user://settings.cfg"
const AUDIO: String = "res://autoload/Audio.gd"
const INK := Color(0.96, 0.92, 0.85)  # LoadingScreen.INK
const DARK := Color(0.018, 0.022, 0.032)  # the window's own colour before any picture (project.godot)
const BAR_W: float = 410.0  # LoadingScreen.BAR_W
const FADE_S: float = 0.5
const FRAME_MS: int = 12
## Frames the picture stays once the game runs: the loading screen has then drawn itself under it.
const KEEP_FRAMES: int = 3
const PIPELINE_FILE: String = "res://systems/pipeline_file.gd"
const RENDERER_FILE: String = "user://renderer_override.cfg"  # Settings.RENDERER_OVERRIDE
## AMD's first RDNA chips: Radeon RX and Pro 5300 to 5700, W5500, W5700.
const RDNA1: String = "radeon (rx |pro )?w?5[3567]00|navi ?1[024]"

var _vp := RID()
var _canvas := RID()
var _sky := RID()
var _words := RID()
var _mat: ShaderMaterial
var _font: FontVariation
var _size := Vector2i.ZERO
var _t0: int = 0
var _frames: int = 0
var _longest: int = 0
var _held: Array[Resource] = []


func _init() -> void:
	if DisplayServer.get_name() == "headless" or "--no-first-picture" in OS.get_cmdline_user_args():
		return
	if _light_instead():
		return
	_t0 = Time.get_ticks_msec()
	if RenderingServer.get_current_rendering_driver_name() == "vulkan":
		ProjectSettings.set_setting("rendering/rendering_device/pipeline_cache/save_chunk_size_mb", 100000.0)  # systems/pipeline_file.gd writes it
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	# Settings.apply_display() asks again later; by then it is already so.
	if cfg.get_value("display", "fullscreen", false) is bool and cfg.get_value("display", "fullscreen", false):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_open()
	_frame()
	print("[first-picture] drawn %d ms after the engine started" % Time.get_ticks_msec())
	var paths := _autoloads()
	paths.append(_language_file(str(cfg.get_value("ui", "language", ""))))
	for path: String in paths:
		if path == "" or ResourceLoader.has_cached(path) or ResourceLoader.load_threaded_request(path, "", false) != OK:
			continue
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_wait()
		var r: Resource = ResourceLoader.load_threaded_get(path)
		if r:
			_held.append(r)
	var scripts_ms: int = Time.get_ticks_msec()
	var audio := load(AUDIO) as GDScript
	if audio:
		var task: int = WorkerThreadPool.add_task(func() -> void: audio.call("make_early"), true, "sounds")
		while not WorkerThreadPool.is_task_completed(task):
			_wait()
		WorkerThreadPool.wait_for_task_completion(task)
	print("[first-picture] scripts ready at %d ms, sounds at %d ms, longest gap between two pictures %d ms" % [scripts_ms, Time.get_ticks_msec(), _longest])


## The standard renderer can hang these graphics chips in the engine's own lamp code (Godot issue
## 122671), and the light one has no such code. The renderer is fixed once the engine runs, so the
## choice goes into the file the engine reads first and the game starts again: once, before anything
## is loaded. Any file already there is the player's choice in Settings, or this one: never a loop.
func _light_instead() -> bool:
	var user_args := OS.get_cmdline_user_args()
	var adapter: String = RenderingServer.get_video_adapter_name()
	var pretend: bool = false
	for a: String in user_args:
		if a.begins_with("--pretend-gpu="):  # to try this path on another computer
			adapter = a.get_slice("=", 1)
			pretend = true
	if not (OS.has_feature("template") or pretend) or FileAccess.file_exists(RENDERER_FILE):
		return false
	if not light_needed(adapter, RenderingServer.get_current_rendering_method(), OS.get_cmdline_args()):
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("rendering", "renderer/rendering_method", "mobile")
	if cfg.save(RENDERER_FILE) != OK:
		return false
	var args := OS.get_cmdline_args()
	if not user_args.is_empty():
		args.append("--")
		args.append_array(user_args)
	print("[first-picture] %s: starting again with the light renderer" % adapter)
	if OS.create_instance(args) < 0:
		return false  # it applies from the next start
	OS.kill(OS.get_process_id())
	return true


static func light_needed(adapter: String, method: String, args: PackedStringArray) -> bool:
	if method != "forward_plus" or "--rendering-method" in args or "--rendering-driver" in args:
		return false
	return RegEx.create_from_string(RDNA1).search(adapter.to_lower()) != null


## Another picture while a thread works.
func _wait() -> void:
	var t: int = Time.get_ticks_msec()
	_frame()
	OS.delay_msec(FRAME_MS)
	_longest = maxi(_longest, Time.get_ticks_msec() - t)


## The language file Settings.apply_language() is about to ask for, or "". A wrong guess only means
## that Settings reads the right one itself.
static func _language_file(lang: String) -> String:
	for l: String in [lang] if lang != "" else [OS.get_locale(), OS.get_locale_language()]:
		var path := "res://locale/%s.po" % l
		if ResourceLoader.exists(path):
			return path
	return ""


## The scripts of the other autoloads, in the project's order.
static func _autoloads() -> PackedStringArray:
	var out := PackedStringArray()
	for p: Dictionary in ProjectSettings.get_property_list():
		var key: String = p["name"]
		if key.begins_with("autoload/") and key != "autoload/FirstPicture":
			out.append(str(ProjectSettings.get_setting(key)).trim_prefix("*"))
	return out


func _open() -> void:
	var rs := RenderingServer
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER) as Shader
	_font = FontVariation.new()
	_font.base_font = load(FONT) as Font
	_vp = rs.viewport_create()
	rs.viewport_set_disable_3d(_vp, true)
	rs.viewport_set_update_mode(_vp, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	rs.viewport_set_active(_vp, true)
	_canvas = rs.canvas_create()
	rs.viewport_attach_canvas(_vp, _canvas)
	_sky = rs.canvas_item_create()
	rs.canvas_item_set_parent(_sky, _canvas)
	rs.canvas_item_set_material(_sky, _mat.get_rid())
	_words = rs.canvas_item_create()
	rs.canvas_item_set_parent(_words, _canvas)
	rs.canvas_item_set_draw_index(_words, 1)


## One picture, and the window's messages. The game takes no input yet: input events are dropped.
func _frame() -> void:
	_paint()
	RenderingServer.force_draw(true)
	DisplayServer.force_process_and_drop_events()


## The same places and colours as LoadingScreen._draw_bar, so the hand-over is not seen.
func _paint() -> void:
	var rs := RenderingServer
	var size: Vector2i = DisplayServer.window_get_size()
	if size.x < 1 or size.y < 1:  # minimized
		return
	if size != _size:
		_size = size
		rs.viewport_set_size(_vp, size.x, size.y)
		rs.viewport_attach_to_screen(_vp, Rect2(Vector2.ZERO, size), DisplayServer.MAIN_WINDOW_ID)
		rs.canvas_item_clear(_sky)
		rs.canvas_item_add_rect(_sky, Rect2(Vector2.ZERO, size), Color.WHITE)
		_mat.set_shader_parameter("res", Vector2(size))
	var t: float = (Time.get_ticks_msec() - _t0) / 1000.0
	rs.canvas_item_clear(_words)
	var sz := Vector2(size)
	var k: float = clampf(sz.y / 720.0, 0.75, 2.0)
	_font.spacing_glyph = roundi(14.0 * k)
	var fs: int = roundi(34.0 * k)
	var ty: float = sz.y * 0.32
	var tx: float = (sz.x - _font.get_string_size("GREENFALL", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) * 0.5 + 7.0 * k
	_font.draw_string(_words, Vector2(tx, ty + 2.0), "GREENFALL", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.25))
	_font.draw_string(_words, Vector2(tx, ty), "GREENFALL", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, 0.92))
	var bar := Rect2((sz.x - BAR_W * k) * 0.5, ty + 86.0 * k, BAR_W * k, maxf(2.0, 3.0 * k))
	rs.canvas_item_add_rect(_words, bar, Color(INK, 0.2))
	# No honest percentage exists while scripts compile: a short light runs along the bar.
	var w: float = bar.size.x * 0.18
	var x: float = bar.position.x + fposmod(t * 0.45, 1.0) * (bar.size.x + w) - w
	var lit := Rect2(x, bar.position.y, w, bar.size.y).intersection(bar)
	rs.canvas_item_add_rect(_words, lit, Color(INK, 0.6))
	if t < FADE_S:  # up from the dark window: no flash
		rs.canvas_item_add_rect(_words, Rect2(Vector2.ZERO, sz), Color(DARK, 1.0 - smoothstep(0.0, FADE_S, t)))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	get_tree().root.close_requested.connect(_closed)
	set_process(_vp.is_valid())


func _process(_delta: float) -> void:
	_held.clear()  # the autoloads exist now and hold their scripts
	_frames += 1
	var loader: Node = get_node_or_null(^"/root/Loader")
	# The loading screen draws this same picture: it stands there whole at once, not fading in from dark.
	if loader and bool(loader.get("active")) and float(loader.get("_alpha")) < 1.0:
		loader.set("_alpha", 1.0)
		loader.call("_apply_alpha")
	if _frames > KEEP_FRAMES:
		_close()
		var script: GDScript = load(PIPELINE_FILE)
		if script.needed():
			add_child(script.new(), true)
	else:
		_paint()


func _close() -> void:
	set_process(false)
	for r: RID in [_words, _sky, _canvas, _vp]:
		if r.is_valid():
			RenderingServer.free_rid(r)
	_vp = RID()
	_canvas = RID()
	_sky = RID()
	_words = RID()
	_mat = null
	_font = null


## The window's close button and Cmd+Q. The window says so after every node has heard the close
## request: SaveManager has saved by then, or said no (auto_accept_quit) because the save failed and
## the player has to choose.
func _closed() -> void:
	if get_tree().auto_accept_quit:
		leave()


## Quit on the title.
func quit_game() -> void:
	leave()
	get_tree().quit()


## Ends the process before the engine takes the scene apart. That waited for every pipeline still
## compiling on the worker threads (30 s, a stack sample showed) and then handed hundreds of
## thousands of objects back to a system that takes the memory anyway: 35 to 97 s of a frozen window
## on a full 16 GB laptop. Nothing may be lost, so first: the save that is being written, with its
## profile and cloud copy, Steam's last stats and its shutdown.
func leave() -> void:
	if not quick_exit(DisplayServer.get_name(), OS.get_cmdline_args(), OS.get_cmdline_user_args(), OS.has_feature("template")):
		return
	for last: Array in [[^"/root/SaveManager", &"finish_write"], [^"/root/SteamService", &"close_down"]]:
		var node: Node = get_node_or_null(last[0])
		if node:
			node.call(last[1])
	for own: Node in get_children():
		own.call("finish")
	OS.kill(OS.get_process_id())


## Any other quit() ends here at the latest: first in the list means last out of the tree.
func _exit_tree() -> void:
	if _vp.is_valid():
		_close()
	leave()


## Players, and any exported game with a window: on a Mac the engine's own shutdown can crash at its
## very end, and the system then says that Greenfall quit unexpectedly. In the editor's binary a run
## with a script or dev arguments ends the engine's way: its exit code and the leaks it prints are
## what those runs are for. --quick-exit tries this path in one of them.
static func quick_exit(display: String, args: PackedStringArray, user_args: PackedStringArray, exported: bool) -> bool:
	if display == "headless" or "-s" in args or "--script" in args:
		return false
	return exported or user_args.is_empty() or "--quick-exit" in user_args
