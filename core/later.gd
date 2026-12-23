class_name Later
## Reaches a script by its file instead of its class name.
## Why: naming a class makes Godot compile that script, and every script it names, before the first
## of them runs. Every autoload named classes that named classes, so the whole game (a quarter of a
## million lines) was compiled before anything else could start. The scripts that run first name the
## rest of the game only through here, and the rest compiles on a thread beside them.
## tests/test_title_scripts.gd keeps it so.
##   Later.of("res://systems/bloom.gd").milestones()      the script itself: static functions, constants, new()
##   Later.peek("res://systems/perf_bench.gd", &"active")  a static variable, null while nothing has loaded the script
##   Later.is_a(node, &"Patch")                            `node is Patch`
## The order: autoload/FirstPicture.gd compiles the autoloads and the menu, then starts TITLE. The game's
## follow when the title is up (ui/loading_screen.gd, start_game()), or at once where that is safe (_early()).
## They compile on a thread of their own, not on one of Godot's workers: ShaderPreheat goes on when it has seen
## every worker idle, and one that compiles for 20 s would hold it up as long.

const TITLE: String = "res://ui/title_cast.gd"
const GAME: String = "res://scenes/slice.gd"
## The game reaches these in the middle of play and names them nowhere else: they would compile there.
const GAME_TOO: Array[String] = ["res://systems/perf_bench.gd", "res://systems/locker_items.gd", "res://ui/design_toast.gd",
	"res://ui/loading_flight.gd"]

## Compiled before GAME, in a moment: the loading screen can use it while GAME compiles (ui/title_ahead.gd).
const GAME_FIRST: Array[String] = ["res://planet/orbit/junk_meshes.gd"]

static var _line: PackedStringArray = []  # asked for; the first one compiles now
static var _held: Array[Resource] = []  # for good: let go, they would have to be compiled again
static var _in: Dictionary[String, bool] = {}  # compiled before what compiles now
static var _busy: bool = false  # for the other threads
static var _known: Dictionary[String, Resource] = {}  # what the main thread has used, held too: some of it is asked for often
static var _t0: int = 0
static var _thread: Thread
## Tests: as on a title whose own scripts are in, and the game's not. of() then notes who was asked for, and
## waits for nothing.
enum {NO, COMPILING, NOT_ASKED_FOR}
static var pretend: int = NO
static var asked: PackedStringArray = []


## The script, now. One that is still compiling is in the cache already but not usable, and Godot
## compiles one at a time: so for one that is not in yet, this waits for all of them. Nothing that runs
## before the title is up, or on it, may ask for one of the game's: the window would stand still.
static func of(path: String) -> Variant:
	if pretend != NO:
		asked.append(path)
		return load(path)
	var main: bool = OS.get_thread_caller_id() == OS.get_main_thread_id()
	if main and _known.has(path):
		return _known[path]
	if not main:
		while _busy:  # the main thread takes them in, one after another
			OS.delay_msec(2)
	elif not ready(path) and not done():
		print("[scripts] waiting for %s" % path)
		while not done():
			RenderingServer.force_sync()  # the loader thread may need this one to make a shader
			OS.delay_msec(2)
	var t: int = Time.get_ticks_msec()
	var s: Resource = load(path)
	t = Time.get_ticks_msec() - t
	if t > 200 and BuildBudget.threads_ok():
		print("[scripts] the game stood still for %d ms: %s was not compiled yet" % [t, path.get_file()])
	if main and s:
		_known[path] = s
	return s


## True when of() neither waits for the script nor compiles it now. done() is not enough to know: it is
## true as well before anybody has asked for the game's. Headless runs compile where they are: always true.
static func ready(path: String) -> bool:
	if pretend != NO:
		return path == TITLE
	return _known.has(path) or _cached(path) or not BuildBudget.threads_ok()


static func _cached(path: String) -> bool:
	return (_line.is_empty() or _in.has(path)) and ResourceLoader.has_cached(path)


## The script if it has been used, null otherwise: for whatever is only worth clearing then.
static func loaded(path: String) -> Variant:
	return load(path) if _cached(path) else null


static func peek(path: String, variable: StringName) -> Variant:
	var s: Variant = loaded(path)
	return s.get(variable) if s else null


## False for null and, unlike `is`, for an object that has been freed.
static func is_a(o: Variant, type: StringName) -> bool:
	var s: Script = (o as Object).get_script() if is_instance_valid(o) else null
	while s:
		if s.get_global_name() == type:
			return true
		s = s.get_base_script()
	return false


## Compiles a script, and all it names, on a thread. Headless runs load it where it is first used.
## `now`: before the autoloads stand (autoload/FirstPicture.gd), which only runs with a window.
static func start(path: String, now: bool = false) -> void:
	if not (now or BuildBudget.threads_ok()) or _line.has(path) or _in.has(path) or (_line.is_empty() and ResourceLoader.has_cached(path)):
		return
	_line.append(path)
	_busy = true
	if _line.size() == 1:
		_ask()


static func start_game() -> void:
	if pretend != NO:
		return
	if not BuildBudget.threads_ok():  # here and now. No flag's clock counts it, as when it all compiled before the start
		var t: int = Time.get_ticks_msec()
		of(GAME)
		DevHooks.not_counted(Time.get_ticks_msec() - t)
	for path: String in GAME_FIRST + [GAME] + GAME_TOO:
		start(path)


static func _ask() -> void:
	var paths: Array[String] = GAME_TOO.duplicate()  # some have no class name
	for c: Dictionary in ProjectSettings.get_global_class_list():
		paths.append(c["path"])
	for path: String in paths:
		if ResourceLoader.has_cached(path):  # nothing compiles at this moment
			_in[path] = true
	_t0 = Time.get_ticks_msec()
	_thread = Thread.new()
	if _thread.start(_compile.bind(_line[0])) != OK:
		_thread = null  # done() compiles it


static func _compile(path: String) -> Resource:
	return load(path)


## True when nothing compiles any more. The loading screen asks every frame.
static func done() -> bool:
	if pretend != NO:
		return pretend == NOT_ASKED_FOR
	if _line.is_empty():
		return true
	if _thread and _thread.is_alive():
		return false
	_held.append(_thread.wait_to_finish() if _thread else load(_line[0]))
	_thread = null
	print("[scripts] %s compiled in %d ms, at %d ms" % [_line[0].get_file(), Time.get_ticks_msec() - _t0, Time.get_ticks_msec()])
	var was: String = _line[0]
	_line.remove_at(0)
	if _line.is_empty() and was == TITLE and _early():
		start_game()
		return _line.is_empty()
	if _line.is_empty():
		_busy = false
		return true
	_ask()
	return false


## May the game's scripts compile while the title is still being built? They open shaders. With a higher preset's
## effects the title's first frame touches every shader there is, and no thread may be making one then
## (ShaderPreheat.run()). And two processor threads have no room for it.
static func _early() -> bool:
	return Settings.quality == Settings.Quality.LOW and OS.get_processor_count() > 2


## The game quits while scripts still compile. A thread that is left alone crashes the exit, and it can't be
## stopped, so the window goes at once and the rest of the script is waited for out of sight.
static func leave() -> void:
	if _thread == null:
		return
	if _thread.is_alive():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	while _thread.is_alive():
		RenderingServer.force_sync()  # it may need this one to make a shader
		OS.delay_msec(2)
	_thread.wait_to_finish()
	_thread = null
	_line.clear()
	_busy = false


## True when all_in() has nothing to wait for.
static func over(only: String = "") -> bool:
	return done() or (only != "" and ready(only))


## Waits for one script, or for all that were asked for, while the picture goes on.
static func all_in(only: String = "") -> void:
	while not over(only):
		if BuildBudget.active():
			await BuildBudget.pause("scripts")
		else:
			await (Engine.get_main_loop() as SceneTree).process_frame
