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
## Meanwhile the other cores read the models and pictures the title and the first world need
## (data/first_files.json). A model makes its share of the graphics pipelines as it loads, so this is
## most of what a load used to wait for.
## The scripts load on a thread of our own, never through load_threaded_request. On one of
## Godot's workers a file named by a script becomes a job of its own that the compiling worker waits for,
## with the lock on compiled scripts still held. When another worker took that job first and the file needed
## a script, each waited for the other, and the game stayed on this picture for good (one first start on
## 23 Dec 2026, sampled). On a plain thread every file loads where it is asked for.
## Should the loading ever stand still all the same, the game starts itself again without this picture.
## Headless runs (tests, tools) skip all of it: see BuildBudget.threads_ok. --no-first-picture too.

const SHADER: String = "res://ui/loading_planet.gdshader"
const FONT: String = "res://ui/fonts/barlow/Barlow-SemiBold.ttf"
const SETTINGS: String = "user://settings.cfg"
## The scripts of the two scenes that ui/loading_screen.gd loads on a worker: compiled there, they could get
## stuck in the same way.
const SCENE_SCRIPTS: Array[String] = ["res://ui/main_menu.gd", "res://scenes/slice.gd"]
const AUDIO: String = "res://autoload/Audio.gd"
const INK := Color(0.96, 0.92, 0.85)  # LoadingScreen.INK
const DARK := Color(0.018, 0.022, 0.032)  # the window's own colour before any picture (project.godot)
const BAR_W: float = 410.0  # LoadingScreen.BAR_W
const FADE_S: float = 0.5
const FRAME_MS: int = 12
const MAX_SERVE_MS: int = 100
## Frames the picture stays once the game runs: the loading screen has then drawn itself under it.
const KEEP_FRAMES: int = 3
const FILES: String = "res://data/first_files.json"
const FILE_LINE: String = "res://systems/file_line.gd"
## So long without objects coming or going means the loader is stuck, not slow.
const STUCK_MS: int = 180000
## _take_messages() alone makes and drops a few objects all the time: so many more or fewer mean progress.
const STIR: int = 20
const NOTHING: String = "res://data/nothing.tres"  # see _take_messages()
const PIPELINE_FILE: String = "res://systems/pipeline_file.gd"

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
var _through: bool = false  # everything is in: the watch may end
var _held: Array[Resource] = []
## The files read beside the scripts (path -> Resource), until let_go(). Whoever loads one of them finds
## it in memory.
var early: Dictionary = {}
var _line: GDScript


func _init() -> void:
	if DisplayServer.get_name() == "headless" or "--no-first-picture" in OS.get_cmdline_user_args():
		fit_screen()
		return
	_t0 = Time.get_ticks_msec()
	if RenderingServer.get_current_rendering_driver_name() == "vulkan":
		ProjectSettings.set_setting("rendering/rendering_device/pipeline_cache/save_chunk_size_mb", 100000.0)  # systems/pipeline_file.gd writes it
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	# Settings.apply_display() asks again later; by then it is already so.
	if cfg.get_value("display", "fullscreen", false) is bool and cfg.get_value("display", "fullscreen", false):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	fit_screen()
	_open()
	_frame()
	print("[first-picture] drawn %d ms after the engine started" % Time.get_ticks_msec())
	if not "--no-first-files" in OS.get_cmdline_user_args():
		_line = load(FILE_LINE)
		for path: String in _files():
			_line.call("ask", path)
	var watch := Thread.new()
	watch.start(_watch)
	var paths := _autoloads()
	paths.append_array(PackedStringArray(SCENE_SCRIPTS))
	paths.append(_language_file(str(cfg.get_value("ui", "language", ""))))
	var thread := Thread.new()
	if thread.start(_load_all.bind(paths)) == OK:
		while thread.is_alive():
			_wait()
		_held = thread.wait_to_finish()
	var scripts_ms: int = Time.get_ticks_msec()
	if _line:
		_line.call("forget_next")  # the rest loads where it is used
		while not (_line.get("_now") as Dictionary).is_empty():
			_wait()
		early = _line.call("take_all")
	var audio := load(AUDIO) as GDScript
	if audio:
		var task: int = WorkerThreadPool.add_task(func() -> void: audio.call("make_early"), true, "sounds")
		while not WorkerThreadPool.is_task_completed(task):
			_wait()
		WorkerThreadPool.wait_for_task_completion(task)
	_through = true
	if watch.is_started():
		watch.wait_to_finish()
	print("[first-picture] scripts ready at %d ms, sounds and %d files at %d ms, longest gap between two pictures %d ms" % [scripts_ms, early.size(), Time.get_ticks_msec(), _longest])


## On a small laptop screen (1366x768) the window and its title bar are taller than the room above the taskbar:
## the title bar with the X lay above the screen, out of reach. Such a window is maximized. Only the size the
## game starts with: a size asked for on the command line stays. Settings asks again after the full screen.
static func fit_screen() -> void:
	if DisplayServer.get_name() != "Windows" or DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var usual := Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")), int(ProjectSettings.get_setting("display/window/size/viewport_height")))
	if DisplayServer.window_get_size() == usual and too_big(DisplayServer.window_get_size_with_decorations(), DisplayServer.screen_get_usable_rect().size):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)


## An unknown room (0) says nothing.
static func too_big(window: Vector2i, room: Vector2i) -> bool:
	return room.x > 0 and room.y > 0 and (window.x > room.x or window.y > room.y)


## The loader thread's work.
static func _load_all(paths: PackedStringArray) -> Array[Resource]:
	if "--stuck-loader" in OS.get_cmdline_user_args():  # testers: the game must start itself again after STUCK_MS
		OS.delay_msec(3600000)
	var out: Array[Resource] = []
	for path: String in paths:
		if path != "" and not ResourceLoader.has_cached(path):
			var r: Resource = load(path)
			if r:
				out.append(r)
	return out


## Notices that nothing loads any more. On a thread of its own: the main thread may be what waits.
func _watch() -> void:
	var objects: int = -STIR * 2
	var moved_ms: int = Time.get_ticks_msec()
	while not _through:
		OS.delay_msec(20)
		var now: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		if absi(now - objects) > STIR:
			objects = now
			moved_ms = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - moved_ms > STUCK_MS:
			moved_ms = Time.get_ticks_msec()
			_start_again()


## The loader is stuck, and nothing can free it from here. Nothing of a game is loaded yet, so nothing is
## lost: a new process takes over and compiles its scripts the plain way, without this picture.
static func _start_again() -> void:
	printerr("[first-picture] the loader stands still: starting again without the picture")
	if OS.create_process(OS.get_executable_path(), again_args(OS.get_cmdline_args(), OS.get_cmdline_user_args())) > 0:
		OS.kill(OS.get_process_id())


## Never twice: the new process does not come here.
static func again_args(engine: PackedStringArray, user: PackedStringArray) -> PackedStringArray:
	# The engine keeps --path to itself. Only a run from the project's folder needs it.
	if OS.has_feature("editor"):
		engine = PackedStringArray(["--path", ProjectSettings.globalize_path("res://")]) + engine
	return engine + PackedStringArray(["--"]) + user + PackedStringArray(["--no-first-picture"])


## The files worth reading early, those the title needs first. Every one is asked for by the first world.
static func _files() -> PackedStringArray:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILES))
	return PackedStringArray((data as Dictionary).get("files", [])) if data is Dictionary else PackedStringArray()


## The first world stands and holds what it uses.
func let_go() -> void:
	early.clear()


## Another picture while a thread works. Between two of them the renderer takes the loader threads'
## orders: each waits for its answer.
func _wait() -> void:
	var t: int = Time.get_ticks_msec()
	_frame()
	_take_messages()
	# At least as long as the picture took: with a slow one, or a screen that makes each picture wait for its
	# turn, the threads would get one answer a picture, and a file needs many.
	var drawn: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - drawn < maxi(FRAME_MS, mini(drawn - t, MAX_SERVE_MS)):
		if _line:
			_line.call("move")
		RenderingServer.force_sync()
		OS.delay_usec(200)
	_longest = maxi(_longest, Time.get_ticks_msec() - t)


## A thread that loaded a file with parts that listen to each other leaves that to the main thread's
## messages, and waits until they are taken. The engine takes them once a frame, but no frame runs yet, and
## no call does only this. Getting a file that is still on its way does it as well: this one is empty.
static func _take_messages() -> void:
	if ResourceLoader.load_threaded_request(NOTHING, "", false, ResourceLoader.CACHE_MODE_IGNORE) == OK:
		ResourceLoader.load_threaded_get(NOTHING)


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
	if window_gone():  # nothing of a game is loaded yet, so nothing is lost
		print("[first-picture] the window was closed: ending")
		OS.kill(OS.get_process_id())


## While events are dropped, the X and Alt+F4 make Windows destroy the window, and the engine never hears of it.
## The size with the frame is asked of Windows on the spot, and only a destroyed window has none: a minimized
## one still has a frame (window_get_size() is zero there). A window the engine itself holds for minimized has
## window_can_draw() false: its size comes from memory and may be zero, so it says nothing.
static func window_gone() -> bool:
	return DisplayServer.get_name() == "Windows" and DisplayServer.window_can_draw() and DisplayServer.window_get_size_with_decorations() == Vector2i.ZERO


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
	if _held.size() > SCENE_SCRIPTS.size():  # the autoloads exist now and hold their scripts
		_held = _held.filter(func(r: Resource) -> bool: return r.resource_path in SCENE_SCRIPTS)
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
