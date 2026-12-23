extends GutTest
## Loading time (docs/PERFORMANCE.md "Scripts before the title"): Godot compiles every script that a
## script names before the first one runs. The autoloads and the title must not name the game itself,
## or a quarter of a million lines compile before the title shows. Use Later (core/later.gd) there.

const FIRST: Array[String] = ["res://systems/pipeline_file.gd", "res://scenes/boot.gd", "res://ui/main_menu.gd"]
## Each of these names most of the game.
const NOT_YET: Array[String] = ["res://scenes/slice.gd", "res://scenes/slice_orbit.gd", "res://player/patch.gd",
	"res://story/objectives.gd", "res://robots/sphere/sphere_crew.gd", "res://ui/hud.gd", "res://story/intro.gd", "res://fauna/fauna.gd"]
const MOST_LINES: int = 55000  # 42,000 on 23 Dec 2026, of 312,000
const MOST_LINES_WITH_THE_CAST: int = 75000  # 60,000: the title shows when these are in

const ONLY_WITH_A_FLAG: Array[String] = ["res://ui/loading_vignette.gd"]  # --loader-3d

var _named: Dictionary = {}  # class or autoload name -> file
var _word := RegEx.create_from_string("(?<![\\w.$%&^])[A-Z]\\w*")
var _file := RegEx.create_from_string("(?:preload\\(|(?m:^)extends )\\s*\"(res://[^\"]+\\.gd)\"")
var _strings := RegEx.create_from_string("\"(?:\\\\.|[^\"\\\\\\n])*\"")
var _notes := RegEx.create_from_string("#[^\\n]*")


var _keep: Array = []  # what test_a_far_save_waits_for_no_script changed: put back also when it stops half way


func after_each() -> void:
	Later.pretend = Later.NO
	if _keep.is_empty():
		return
	SaveManager.delete_profile(1)
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	DevHooks.args = _keep[7]
	GameState.from_dict(_keep[8])
	_keep = []


func before_all() -> void:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		_named[c["class"]] = c["path"]
	for p: Dictionary in ProjectSettings.get_property_list():
		var key: String = p["name"]
		if key.begins_with("autoload/"):
			_named[key.trim_prefix("autoload/")] = str(ProjectSettings.get_setting(key)).trim_prefix("*")


func _names(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	var out: Dictionary = {}
	for m: RegExMatch in _file.search_all(text):
		out[m.get_string(1)] = true
	var code: String = _notes.sub(_strings.sub(text, "\"\"", true), "", true)
	for m: RegExMatch in _word.search_all(code):
		if _named.has(m.get_string()):
			out[_named[m.get_string()]] = true
	return out


func _and(more: Array) -> Array[String]:
	var out: Array[String] = FIRST.duplicate()
	out.append_array(more)
	return out


## Every script that compiles with the autoloads and these: file -> who names it first.
func _with(more: Array[String]) -> Dictionary:
	var from: Dictionary = {}
	var todo: Array[String] = []
	for n: String in _named:
		if ProjectSettings.has_setting("autoload/" + n) and str(_named[n]).ends_with(".gd"):
			todo.append(_named[n])
	todo.append_array(more)
	for p: String in todo:
		from[p] = ""
	while not todo.is_empty():
		var path: String = todo.pop_front()
		for d: String in _names(path):
			if not from.has(d):
				from[d] = path
				todo.append(d)
	return from


func test_the_title_does_not_compile_the_game() -> void:
	_check(FIRST, MOST_LINES)
	_check(_and([Later.TITLE]), MOST_LINES_WITH_THE_CAST)


func _check(first: Array[String], most: int) -> void:
	var from: Dictionary = _with(first)
	var lines: int = 0
	for path: String in from:
		lines += FileAccess.get_file_as_string(path).count("\n")
	for bad: String in NOT_YET:
		var way: String = bad
		var at: String = bad
		while from.get(at, "") != "":
			at = from[at]
			way += " < " + at
		assert_false(from.has(bad), "named on the way to the title: " + way)
	assert_lt(lines, most, "lines compiled before the title")


## The loading screen makes the junk with these while the game compiles behind them: they must not be the game.
func test_what_compiles_before_the_game_is_little() -> void:
	var title: Dictionary = _with(_and([Later.TITLE]))
	var lines: int = 0
	for path: String in _with(_and([Later.TITLE] + Later.GAME_FIRST)):
		if not title.has(path):
			lines += FileAccess.get_file_as_string(path).count("\n")
	assert_between(lines, 1, 6000)


## Every way there is to name something through Later. A class or a function that gets another name would
## only be missed in play, and is_a() would just say no.
func test_what_later_reaches_is_there() -> void:
	var seen: int = 0
	for c: String in _named.values():
		if not c.ends_with(".gd") or c == "res://core/later.gd":
			continue
		var text: String = FileAccess.get_file_as_string(c)
		if not text.contains("Later."):
			continue
		text = _notes_out(text)
		var values: Dictionary = {"Later.TITLE": Later.TITLE, "Later.GAME": Later.GAME}  # constant -> path
		for m: RegExMatch in RegEx.create_from_string("(?m)^const (\\w+)[^=\\n]*= *\"(res://[^\"]+)\"").search_all(text):
			values[m.get_string(1)] = m.get_string(2)
		for m: RegExMatch in RegEx.create_from_string("Later\\.is_a\\([^\\n]*?&\"(\\w+)\"\\)").search_all(text):
			seen += 1
			assert_true(_named.has(m.get_string(1)), "%s: is_a %s" % [c, m.get_string(1)])
		# Later.of(path).member, and what a variable that holds the script is asked for in the same function
		for part: String in text.replace("\nstatic func ", "\nfunc ").split("\nfunc "):
			for m: RegExMatch in RegEx.create_from_string("Later\\.(of|peek|loaded|ready)\\((?:\"([^\"]+)\"|([\\w.]+))(?:, &\"(\\w+)\")?\\)(?:\\.(\\w+))?").search_all(part):
				seen += 1
				var path: String = m.get_string(2) if m.get_string(2) != "" else str(values.get(m.get_string(3), ""))
				var s: GDScript = load(path) as GDScript if ResourceLoader.exists(path) else null
				assert_not_null(s, "%s: %s%s" % [c, path, m.get_string(3)])
				if s == null:
					continue
				var asked_for: Array[String] = [m.get_string(4) + m.get_string(5)]
				var before: String = part.left(m.get_start())
				var holder: RegExMatch = RegEx.create_from_string("var (\\w+): Variant = $").search(before.substr(before.rfind("\n") + 1))
				if holder and m.get_string(5) == "":
					for u: RegExMatch in RegEx.create_from_string("(?<![\\w.])%s\\.(\\w+)" % holder.get_string(1)).search_all(part.substr(m.get_end())):
						asked_for.append(u.get_string(1))
				for what: String in asked_for:
					if what not in ["", "new", "instance"]:
						assert_true(_has(s, what), "%s: %s has %s" % [c, path, what])
	assert_gt(seen, 80)


func _notes_out(text: String) -> String:
	return RegEx.create_from_string("(?m)^\\s*#[^\\n]*").sub(text, "", true)


## A script used for the first time while the player plays would compile there, and the picture stand still.
func test_nothing_compiles_in_the_middle_of_play() -> void:
	var game: Array[String] = [Later.GAME, Later.TITLE]
	game.append_array(Later.GAME_FIRST + Later.GAME_TOO)
	var from: Dictionary = _with(game)
	var use := RegEx.create_from_string("Later\\.of\\((?:\"([^\"]+)\"|([A-Z_]+))\\)")
	for c: String in from:
		var text: String = FileAccess.get_file_as_string(c)
		for m: RegExMatch in use.search_all(text):
			var path: String = m.get_string(1)
			if path == "":  # a constant of the same file
				path = RegEx.create_from_string("(?m)^const %s[^=\\n]*= *\"([^\"]+)\"" % m.get_string(2)).search(text).get_string(1)
			if not path.begins_with("res://tools/") and path not in ONLY_WITH_A_FLAG:
				assert_true(from.has(path), "%s reaches %s, which nothing has compiled before" % [c, path])


func _has(s: Script, what: String) -> bool:
	while s:
		if s.get_script_constant_map().has(what):
			return true
		for list: Array in [s.get_script_method_list(), s.get_property_list(), s.get_script_property_list()]:
			for e: Dictionary in list:
				if e["name"] == what:
					return true
		s = s.get_base_script()
	return false


## The start and the title of someone who has played far. Later.of() makes the window stand still until the
## script it names is in: so before the title is up, and on it, only what has compiled by then.
func test_a_far_save_waits_for_no_script() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override, DevHooks.args.duplicate(), GameState.to_dict()]
	SaveManager.dev_dir = "title_scripts_test"
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	DevHooks.args.erase("fresh")
	DevHooks.args["menu"] = "1"
	var pct: Dictionary = {}
	for i: int in Homeward.planets().size():
		pct[str(Homeward.planet_def(i)["id"])] = 1.0
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	var far: Dictionary = CradleMode.to_dict()
	far.merge({"saved_unix": 9.0, "name": "Far", "unlocked": true, "wren_relay": 4, "starseeds": 3.0, "starseeds_total": 9.0, "locker": {},
		"travel_upgrades": {}, Homeward.PAID_DRIVE: {}, "index_hold": {}, "current": 1, "pending_drive": "0".repeat(32),
		"homeward": {"pct": pct, "beats": ["ochre_arrive"], "relics": [], "techs": [], "seen": pct.keys(), "drive": 7, "rocket_tier": 4, "answered": true, "launched": true, "done": true}}, true)
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), far))
	for w: Dictionary in CradleMode.worlds():
		assert_true(SaveManager.write_dict(SaveManager.slot_path(int(w["slot"])), {"version": GameState.SAVE_VERSION, "saved_unix": 8.0 + int(w["slot"]),
			"stats": {"time_played": 90000.0}, "currencies": {"cubes": BigNum.from_float(5e6).serialize()}, "orbit": {"planet_id": "verdance"},
			"flags": {"signal_tower": 4, "patch_skin": "", "lumi_style": LumiStyle.preset(Designs.DEFAULT), "songs": {"found": Tunes.available()}, "bloom_finale_seen": true}}))
	Later.asked.clear()
	Later.pretend = Later.COMPILING
	CradleMode.boot()
	var save: Dictionary = CradleMode.read_continue_save()
	assert_eq(int((save.get("flags", {}) as Dictionary).get("signal_tower", 0)), 4)
	assert_eq(int(CradleMode.profile["wren_relay"]), 4)
	Tunes.setup_title(save)
	_only(FIRST)
	var menu: Node = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	while menu.get("building"):
		await get_tree().process_frame
	menu.call("_open_profiles")
	ProfileSlots.summary(1)
	CradleMode.reload_for_profile()
	assert_true(CradleMode.select_world(0))
	await get_tree().process_frame
	_only(_and([Later.TITLE]))
	Later.pretend = Later.NO
	menu.queue_free()
	await get_tree().process_frame


func _only(first: Array[String]) -> void:
	var from: Dictionary = _with(first)
	for path: String in Later.asked:
		assert_true(from.has(path), "asked for " + path)
	Later.asked.clear()


class _Steam:
	extends RefCounted
	func getAchievement(_id: String) -> Dictionary:
		return {"achieved": false}
	func storeStats() -> bool:
		return true


## Also on a title that is up: nothing compiles then until its fade is over and the game's scripts are asked for.
func test_steam_and_the_speed_test_wait_for_the_game() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_F9
	key.pressed = true
	Later.asked.clear()
	for as_if: int in [Later.COMPILING, Later.NOT_ASKED_FOR]:
		Later.pretend = as_if
		SteamService.attach(_Steam.new(), false)
		SteamService._resync = true
		SteamService.store_now()
		DevHooks._unhandled_key_input(key)
	Later.pretend = Later.NO
	SteamService._resync = false
	SteamService._store_pending = false
	SteamService.detach()
	assert_eq(Later.asked, PackedStringArray())


func test_a_script_nobody_asked_for_is_not_ready() -> void:
	var path: String = "res://tools/clock_save.gd"
	assert_false(ResourceLoader.has_cached(path), "no test uses this tool")
	var was: int = BuildBudget._threads_ok
	BuildBudget._threads_ok = 1  # as with a window
	assert_true(Later.done(), "nothing compiles")
	assert_false(Later.ready(path))
	var s: Script = load(path)
	assert_true(Later.ready(path))
	BuildBudget._threads_ok = 0
	s = null
	assert_true(Later.ready("res://tools/clock_check.gd"), "headless: compiled where it is used")
	BuildBudget._threads_ok = was


## Not on one of Godot's workers: ShaderPreheat goes on when it has seen each of them idle.
func test_scripts_compile_on_a_thread_of_their_own() -> void:
	var path: String = "res://tools/clock_save.gd"
	Later.start(path, true)
	assert_not_null(Later._thread)
	assert_eq(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "no worker was asked")
	var t0: int = Time.get_ticks_msec()
	while not Later.done() and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	assert_true(Later.done())
	assert_null(Later._thread)
	assert_true(ResourceLoader.has_cached(path), "and it is held")
	Later._held.pop_back()


## A thread left alone when the game quits crashes the exit.
func test_quitting_waits_for_the_script_that_compiles() -> void:
	Later.start("res://tools/clock_save.gd", true)
	Later.leave()
	assert_null(Later._thread)
	assert_true(Later.done(), "and nothing else starts")
	Later.leave()


## With a higher preset's effects no thread may make a shader while the title's first frame is drawn.
func test_the_games_scripts_start_early_on_low_only() -> void:
	var was: int = Settings.quality
	for q: int in 4:
		Settings.quality = q
		assert_eq(Later._early(), q == Settings.Quality.LOW and OS.get_processor_count() > 2, str(q))
	Settings.quality = was


## --quit-after=30 means 30 s of the game, as when all of it was compiled before the clock started.
func test_a_wait_for_scripts_is_not_counted() -> void:
	var was: int = DevHooks._start_ms
	DevHooks.not_counted(700)
	assert_eq(DevHooks._start_ms, was + 700)
	DevHooks._start_ms = was


class _Plain:
	extends Node


class _SubFleet:
	extends SphereFleet


func test_is_a_says_what_is_says() -> void:
	var some: Array[Node] = [PatchModel.new(), Patch.new(), SphereFleet.new(), _SubFleet.new(), _Plain.new(), Node.new()]
	for n: Node in some:
		assert_eq(Later.is_a(n, &"PatchModel"), n is PatchModel, "PatchModel")
		assert_eq(Later.is_a(n, &"Patch"), n is Patch, "Patch")
		assert_eq(Later.is_a(n, &"SphereFleet"), n is SphereFleet, "SphereFleet")
		assert_eq(Later.is_a(n, &"Fleet"), n is Fleet, "Fleet: its parent class")
	assert_true(Later.is_a(some[3], &"Fleet"))
	for n: Node in some:
		n.free()


func test_is_a_without_an_object() -> void:
	assert_false(Later.is_a(null, &"Patch"))
	var alone := Node.new()
	assert_false(Later.is_a(alone.get_parent(), &"Patch"), "no parent")
	alone.free()
	var gone: Variant = PatchModel.new()
	gone.free()
	assert_false(Later.is_a(gone, &"PatchModel"), "freed")


func test_a_script_is_found_once() -> void:
	var s: Variant = Later.of("res://systems/bloom.gd")
	assert_same(s, Bloom)
	assert_same(Later.of("res://systems/bloom.gd"), s)
	assert_true(Later._known.has("res://systems/bloom.gd"))


func test_peek_reads_a_static_variable() -> void:
	PerfBench.active = true
	assert_eq(Later.peek("res://systems/perf_bench.gd", &"active"), true)
	PerfBench.active = false
	assert_eq(Later.peek("res://systems/perf_bench.gd", &"active"), false)
	assert_null(Later.peek("res://no/such.gd", &"active"))
